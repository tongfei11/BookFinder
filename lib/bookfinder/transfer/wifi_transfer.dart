import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/services/library_history_manifest.dart';
import 'transfer_server.dart';

const _platform = MethodChannel('bookfinder/platform');

class WifiTransfer {
  static bool _running = false;

  static Future<String?> _resolveLocalIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallback;
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('192.168.') || ip.startsWith('10.')) {
            return ip;
          }
          if (ip.startsWith('172.')) {
            final parts = ip.split('.');
            final second = parts.length > 1 ? int.tryParse(parts[1]) ?? -1 : -1;
            if (second >= 16 && second <= 31) return ip;
          }
          fallback ??= ip;
        }
      }
      return fallback;
    } catch (_) {
      return null;
    }
  }

  static Future<void> show({BuildContext? context}) async {
    if (_running) return;
    _running = true;
    try {
      final isAndroid = Platform.isAndroid;
      final ip = isAndroid
          ? await _platform.invokeMethod<String>('transferAddress')
          : await _resolveLocalIpv4();
      if (ip == null) {
        throw const SocketException('No local network IPv4 address available');
      }
      final db = MyLibraryDb.instance;
      var dir =
          (await db.getPreference('bookStorageDirectory'))?.toString() ?? '';
      if (dir.isEmpty) {
        dir = await getBookStorageDefaultDirectory;
        await db.savePreference('bookStorageDirectory', dir);
      }
      final storage = TransferStorage(dir, db);
      final server = TransferServer(
          html: await rootBundle.loadString('assets/transfer/index.html'),
          scan: storage.scan,
          read: storage.read,
          save: storage.save);
      await server.start(InternetAddress(ip));
      try {
        if (isAndroid) {
          await _platform.invokeMethod<void>(
              'showTransfer', {'address': server.address, 'pin': server.pin});
        } else if (context != null && context.mounted) {
          await _showDesktopDialog(context, server.address, server.pin);
        }
      } finally {
        await server.stop();
      }
    } finally {
      _running = false;
    }
  }

  static Future<void> _showDesktopDialog(
    BuildContext context,
    String address,
    String pin,
  ) async {
    final l10n = AppLocalizations.of(context);
    var copied = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.wifi),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.wifiTransfer)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                address,
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('PIN: '),
                  SelectableText(
                    pin,
                    style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 4,
                        ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: address));
                setState(() => copied = true);
              },
              child: Text(copied ? '✓' : l10n.copyLink),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.close),
            ),
          ],
        ),
      ),
    );
  }
}

class TransferStorage {
  TransferStorage(this.directory, this.db);
  final String directory;
  final MyLibraryDb db;
  bool get saf => directory.startsWith('content://');

  Future<List<TransferBook>> scan() async {
    final records = {for (final b in await db.getAll()) b.getFileName(): b};
    final books = <TransferBook>[];
    if (saf) {
      final rows = await _platform
          .invokeListMethod<dynamic>('transferBooks', {'treeUri': directory});
      for (final row in rows!) {
        final name = row['name'] as String;
        if (validBookName(name)) {
          books.add(TransferBook(name, row['uri'],
              records[row['uri']]?.downloadedAt ?? row['time'], row['size'],
              title: records[row['uri']]?.title));
        }
      }
    } else {
      await for (final file in Directory(directory).list(followLinks: false)) {
        if (file is! File) continue;
        final name = file.uri.pathSegments.last;
        if (!validBookName(name)) continue;
        final stat = await file.stat();
        if (stat.type == FileSystemEntityType.file) {
          books.add(TransferBook(
              name,
              name,
              records[name]?.downloadedAt ??
                  stat.modified.millisecondsSinceEpoch,
              stat.size,
              title: records[name]?.title));
        }
      }
    }
    return books;
  }

  Stream<List<int>> read(TransferBook book) async* {
    if (!saf) {
      final file = File(p.join(directory, book.name));
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const FileSystemException();
      }
      yield* file.openRead();
      return;
    }
    await _platform.invokeMethod<void>('transferOpen', {'uri': book.ref});
    try {
      while (true) {
        final chunk = await _platform.invokeMethod<Uint8List>('transferRead');
        if (chunk == null) break;
        yield chunk;
      }
    } finally {
      await _platform.invokeMethod<void>('transferClose');
    }
  }

  Future<void> save(String name, Stream<List<int>> bytes) async {
    final id = 'wifi_${DateTime.now().microsecondsSinceEpoch}';
    final temp =
        File(p.join(saf ? Directory.systemTemp.path : directory, '.$id.part'));
    await temp.create(exclusive: true);
    try {
      final sink = temp.openWrite();
      try {
        await sink.addStream(bytes);
      } finally {
        await sink.close();
      }
      String saved = name;
      final dest = File(p.join(directory, name));
      if (saf) {
        final uri = await AndroidPlatformBridge.copyFileToSaf(
            treeUri: directory,
            fileName: name,
            mimeType: 'application/octet-stream',
            sourcePath: temp.path);
        if (uri == null || uri.isEmpty) throw const FileSystemException();
        saved = uri;
      } else if (Platform.isWindows) {
        if (await dest.exists()) {
          throw const FileSystemException('File already exists');
        }
      } else {
        await dest.create(exclusive: true);
      }
      try {
        if (!saf) await temp.rename(dest.path);
        final dot = name.lastIndexOf('.');
        await db.insert(MyBook(
            id: id,
            downloadedAt: DateTime.now().millisecondsSinceEpoch,
            title: name.substring(0, dot),
            author: '',
            thumbnail: '',
            link: '',
            publisher: '',
            info: '',
            description: '',
            format: name.substring(dot + 1).toLowerCase(),
            fileName: saved));
      } catch (_) {
        if (saf) {
          await AndroidPlatformBridge.deleteSafDocument(saved);
        } else {
          await dest.delete();
        }
        rethrow;
      }
      await exportLibraryHistoryManifest(db: db, storageDir: directory);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}
