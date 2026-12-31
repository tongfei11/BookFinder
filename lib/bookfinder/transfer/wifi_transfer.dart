import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/services/library_history_manifest.dart';
import 'package:openlib/ui/wifi_transfer_page.dart';
import 'transfer_server.dart';

const _platform = MethodChannel('bookfinder/platform');

// Android's browser and download manager can use different user agents.
List<TransferClient> mergeTransferClient(
    List<TransferClient> clients, TransferClient current) {
  var label = current.deviceLabel;
  for (final old in clients) {
    if (old.remoteIp == current.remoteIp &&
        label.startsWith('Browser') &&
        (label == 'Browser' || !old.deviceLabel.startsWith('Browser'))) {
      label = old.deviceLabel;
    }
  }
  return [
    TransferClient(
        deviceLabel: label,
        rejected: current.rejected,
        remoteIp: current.remoteIp,
        lastSeen: current.lastSeen),
    ...clients.where((c) => c.remoteIp != current.remoteIp).take(29),
  ];
}

// Android hotspots often have no corresponding ConnectivityManager network.
// Keep local interfaces ahead of VPNs and avoid advertising cellular addresses.
List<String> androidTransferIps(
    String? wifiIp, Iterable<(String, String)> interfaces) {
  final local = <String>{};
  final vpn = <String>{};
  bool usable(String ip) {
    final address = InternetAddress.tryParse(ip);
    return isTransferAddress(address) && !address!.isLoopback;
  }

  if (wifiIp != null && usable(wifiIp)) local.add(wifiIp);
  for (final (name, ip) in interfaces) {
    if (!usable(ip)) continue;
    if (RegExp(
            r'^(wlan|swlan|ap[\d_-]|softap|wifi|br[\d_-]|eth|en\d|rndis|usb|wlp|wl\d|sap)',
            caseSensitive: false)
        .hasMatch(name)) {
      local.add(ip);
    } else if (RegExp(r'^(tun|tap|wg|tailscale|zt)', caseSensitive: false)
        .hasMatch(name)) {
      vpn.add(ip);
    }
  }
  return local.isEmpty ? [] : [...local, ...vpn.difference(local)];
}

class WifiTransfer {
  static TransferServer? _activeServer;
  static bool _starting = false;
  static bool _channelListening = false;

  static void _ensureChannelListener() {
    if (_channelListening) return;
    _channelListening = true;
    _platform.setMethodCallHandler((call) async {
      if (call.method == 'transferStopped') {
        await stop(notifyNative: false);
      }
    });
  }

  /// Primary local HTTP address when Wi-Fi transfer is running, or `null`.
  static final ValueNotifier<String?> activeAddress =
      ValueNotifier<String?>(null);

  /// All reachable local HTTP addresses (Wi-Fi, hotspot, Tailscale, etc.).
  static final ValueNotifier<List<String>> activeAddresses =
      ValueNotifier<List<String>>(const []);

  /// Connected clients observed during the active session (deduplicated).
  static final ValueNotifier<List<TransferClient>> connectedClients =
      ValueNotifier<List<TransferClient>>(const []);

  static bool get isRunning => _activeServer != null;

  static int _ipPriority(String ip) {
    if (ip.startsWith('192.168.')) return 0;
    if (ip.startsWith('10.')) return 1;
    if (ip.startsWith('172.')) {
      final parts = ip.split('.');
      final second = parts.length > 1 ? int.tryParse(parts[1]) ?? -1 : -1;
      if (second >= 16 && second <= 31) return 2;
    }
    if (ip.startsWith('100.')) return 3;
    return 4;
  }

  static Future<List<String>> _resolveLocalIpv4s() async {
    final ips = <String>{};
    final androidInterfaces = <(String, String)>[];
    String? wifiIp;
    if (Platform.isAndroid) {
      try {
        wifiIp = await _platform.invokeMethod<String>('transferAddress');
      } catch (_) {}
    }
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.isNotEmpty && !ip.startsWith('169.254.')) {
            if (Platform.isAndroid) {
              androidInterfaces.add((iface.name, ip));
            } else {
              ips.add(ip);
            }
          }
        }
      }
    } catch (_) {}
    if (Platform.isAndroid) {
      return androidTransferIps(wifiIp, androidInterfaces);
    }
    ips.removeWhere((ip) => !isTransferAddress(InternetAddress.tryParse(ip)));
    final sorted = ips.toList()
      ..sort((a, b) {
        final cmp = _ipPriority(a).compareTo(_ipPriority(b));
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    return sorted;
  }

  /// Starts the local Wi-Fi transfer server if not already running and keeps it
  /// alive in the background until [stop] is called explicitly.
  static Future<String?> start() async {
    _ensureChannelListener();
    if (_activeServer != null) return _activeServer!.address;
    if (_starting) return activeAddress.value;
    _starting = true;
    try {
      final ips = await _resolveLocalIpv4s();
      if (ips.isEmpty) {
        if (!Platform.isAndroid) {
          throw const SocketException(
              'No local network IPv4 address available');
        }
        await _platform.invokeMethod<void>('transferNoNetwork');
        return null;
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
        save: storage.save,
        onClientSeen: (client) {
          connectedClients.value =
              mergeTransferClient(connectedClients.value, client);
        },
      );
      await server.start(InternetAddress.anyIPv4, advertisedIps: ips);
      _activeServer = server;
      connectedClients.value = const [];
      activeAddresses.value = server.addresses;
      activeAddress.value = server.address;
      if (Platform.isAndroid) {
        try {
          await _platform.invokeMethod<void>(
              'transferStartForeground', {'address': server.address});
        } catch (_) {}
      }
      return server.address;
    } finally {
      _starting = false;
    }
  }

  /// Explicitly stops the background Wi-Fi transfer server.
  static Future<void> stop({bool notifyNative = true}) async {
    final server = _activeServer;
    _activeServer = null;
    activeAddress.value = null;
    activeAddresses.value = const [];
    connectedClients.value = const [];
    if (notifyNative && Platform.isAndroid) {
      try {
        await _platform.invokeMethod<void>('transferStopForeground');
      } catch (_) {}
    }
    if (server != null) {
      await server.stop();
    }
  }

  /// Starts the transfer server and opens [WifiTransferPage].
  ///
  /// The server stays alive while this page remains open (including when the
  /// app is backgrounded on Android via the foreground service), and stops
  /// automatically as soon as the user navigates back from the page.
  static Future<void> show({BuildContext? context}) async {
    final address = await start();
    if (address == null) return;
    try {
      if (context != null) {
        if (!context.mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => const WifiTransferPage()),
        );
      } else if (Platform.isAndroid) {
        await _platform
            .invokeMethod<void>('showTransfer', {'address': address});
      }
    } finally {
      await stop();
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
