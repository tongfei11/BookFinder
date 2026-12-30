import 'dart:io';
import 'package:flutter/services.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/services/library_history_manifest.dart';
import 'transfer_server.dart';

const _platform = MethodChannel('bookfinder/platform');

class WifiTransfer {
  static bool _running = false;
  static Future<void> show() async {
    if (_running) return;
    _running = true;
    try {
      final ip = await _platform.invokeMethod<String>('transferAddress');
      if (ip == null) return;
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
        await _platform.invokeMethod<void>(
            'showTransfer', {'address': server.address, 'pin': server.pin});
      } finally {
        await server.stop();
      }
    } finally {
      _running = false;
    }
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
      final file = File('$directory/${book.name}');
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
        File('${saf ? Directory.systemTemp.path : directory}/.$id.part');
    await temp.create(exclusive: true);
    try {
      final sink = temp.openWrite();
      try {
        await sink.addStream(bytes);
      } finally {
        await sink.close();
      }
      String saved = name;
      final dest = File('$directory/$name');
      if (saf) {
        final uri = await AndroidPlatformBridge.copyFileToSaf(
            treeUri: directory,
            fileName: name,
            mimeType: 'application/octet-stream',
            sourcePath: temp.path);
        if (uri == null || uri.isEmpty) throw const FileSystemException();
        saved = uri;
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
