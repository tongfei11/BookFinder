import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/transfer/transfer_server.dart';
import 'package:openlib/bookfinder/transfer/wifi_transfer.dart';
import 'package:openlib/services/database.dart';

class _Db extends MyLibraryDb {
  _Db() : super.internalForTest();
  final rows = <MyBook>[];
  @override
  Future<List<MyBook>> getAll() async => rows;
  @override
  Future<void> insert(MyBook book) async {
    rows.add(book);
  }

  @override
  Future<dynamic> getPreference(String name) async => null;
}

void main() {
  test('Android transfer waits for a LAN and prefers hotspot over VPN', () {
    const mobile = ('rmnet_data0', '10.1.2.3');
    const vpn = ('tun0', '100.64.1.2');
    expect(androidTransferIps(null, []), isEmpty);
    expect(androidTransferIps(null, [mobile, vpn]), isEmpty);
    expect(androidTransferIps(null, [('wlan0', '169.254.1.1')]), isEmpty);
    for (final name in [
      'wlan0',
      'ap0',
      'swlan0',
      'softap0',
      'br-lan',
      'ap_br_wlan0'
    ]) {
      expect(androidTransferIps(null, [mobile, vpn, (name, '192.168.43.1')]),
          ['192.168.43.1', '100.64.1.2']);
    }
    expect(androidTransferIps('192.168.1.2', [('wlan0', '192.168.1.2')]),
        ['192.168.1.2']);
  });

  test('reader HTTP pages, direct downloads and rejected visits', () async {
    final seen = <TransferClient>[];
    final server = TransferServer(
      html: 'modern',
      onClientSeen: seen.add,
      scan: () async => [
        for (var n = 0; n < 21; n++)
          TransferBook('书$n.epub', '$n', n, 3, title: '<b>书$n</b>'),
      ],
      read: (_) => Stream.value([1, 2, 3]),
      save: (_, __) async {},
    );
    await server.start(InternetAddress.loopbackIPv4, port: 0);
    addTearDown(server.stop);
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    addTearDown(() => client.close(force: true));
    Future<String> get(String path, String ua,
        {bool head = false, bool reject = false}) async {
      final req = await client.openUrl(
          head ? 'HEAD' : 'GET', Uri.parse(server.address + path));
      req.headers.set('User-Agent', ua);
      if (reject) req.headers.set('Origin', 'http://other');
      final res = await req.close();
      expect(res.statusCode, reject ? 403 : 200);
      final bytes = await res.fold<List<int>>([], (a, b) => a..addAll(b));
      if (!reject) {
        expect(res.contentLength, head ? greaterThan(0) : equals(bytes.length));
      }
      return utf8.decode(bytes);
    }

    await get('/', 'Kobo', reject: true);
    expect(seen.last.rejected, isTrue);
    final page = await get('/', 'Kobo eReader');
    expect(seen.last.rejected, isFalse);
    expect(page, isNot(contains('<script')));
    expect(page, contains('&lt;b&gt;书20'));
    expect(page, isNot(contains('书0')));
    expect(page, contains('/lite?page=2'));
    expect(await get('/lite?page=2', 'Unknown'), contains('书0'));
    expect(page, contains('font:18px'));
    final kindle = await get('/', 'Kindle/3.0');
    expect(kindle, contains('font:34px'));
    expect(kindle, contains('EPUB 转 MOBI'));
    expect(kindle, isNot(contains('href="/book/')));
    expect(await get('/lite?page=2', 'Kindle'), contains('font:34px'));
    expect(await get('/full', 'Kindle'), 'modern');
    expect(await get('/', 'Chrome'), 'modern');
    expect(await get('/', 'Kobo', head: true), isEmpty);
    final link = RegExp(r'href="(/book/[^"]+)"').firstMatch(page)!.group(1)!;
    expect(await get(link, 'Kobo', head: true), isEmpty);
    expect((await get(link, 'Kobo')).codeUnits, [1, 2, 3]);
  });

  test('browser and download manager share one IP record', () {
    var clients = <TransferClient>[];
    for (final label in ['Chrome (Android)', 'Browser', 'Browser (Android)']) {
      clients = mergeTransferClient(
          clients,
          TransferClient(
              deviceLabel: label,
              remoteIp: '10.180.85.88',
              lastSeen: DateTime.now()));
    }
    expect(clients.single.deviceLabel, 'Chrome (Android)');
  });

  test('transfer only permits local and shared IPv4 ranges', () {
    for (final ip in [
      '10.0.0.1',
      '172.16.0.1',
      '172.31.255.255',
      '192.168.0.1',
      '100.64.0.1',
      '100.127.255.255'
    ]) {
      expect(isTransferAddress(InternetAddress(ip)), isTrue, reason: ip);
    }
    for (final ip in [
      '172.15.255.255',
      '172.32.0.1',
      '100.63.255.255',
      '100.128.0.1',
      '203.0.113.1',
      '::1'
    ]) {
      expect(isTransferAddress(InternetAddress(ip)), isFalse, reason: ip);
    }
    expect(isTransferAddress(null), isFalse);
  });

  test('Pair, list disk books newest first, transfer and reject unsafe writes',
      () async {
    final dir = await Directory.systemTemp.createTemp('bf_transfer');
    addTearDown(() => dir.delete(recursive: true));
    final db = _Db();
    final storage = TransferStorage(dir.path, db);
    for (final name in ['新书.epub', 'old.PDF', 'ignore.zip', '.secret.txt']) {
      final f = await File('${dir.path}/$name').writeAsString(name);
      await f.setLastModified(DateTime.utc(name == '新书.epub' ? 2025 : 2024));
    }
    final server = TransferServer(
        html: 'html',
        scan: storage.scan,
        read: storage.read,
        save: storage.save);
    await server.start(InternetAddress.loopbackIPv4, port: 0);
    addTearDown(server.stop);
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    addTearDown(() => client.close(force: true));
    Cookie? cookie;
    Future<List<int>> request(String path, int expected,
        {List<int>? data, String? origin}) async {
      final req = await client.openUrl(
          data == null ? 'GET' : 'POST', Uri.parse(server.address + path));
      if (cookie != null) req.cookies.add(cookie!);
      if (data != null) {
        req.headers.set('Origin', origin ?? server.address);
        req.contentLength = data.length;
        req.add(data);
      }
      final res = await req.close();
      expect(res.statusCode, expected, reason: path);
      if (expected == 200 && path.endsWith('.epub')) {
        expect(res.headers.contentType?.mimeType, 'application/epub+zip');
        expect(res.headers.value('content-disposition'),
            contains(Uri.encodeComponent('新书.epub')));
      }
      if (res.cookies.isNotEmpty) cookie = res.cookies.first;
      return res.fold<List<int>>([], (all, chunk) => all..addAll(chunk));
    }

    Future<List> books() async =>
        jsonDecode(utf8.decode(await request('/books', 200)))['books'];
    await request('/ping', 204);
    await request('/upload?name=cross.epub', 403,
        data: [1], origin: 'http://elsewhere');
    final list = await books();
    expect(list.map((b) => b['name']), ['新书.epub', 'old.PDF']);
    final url = '/book/${list.first['id']}';
    expect(utf8.decode(await request('$url/新书.epub', 200)), '新书.epub');
    await request('$url/wrong.pdf', 404);
    expect(utf8.decode(await request('/book/${list.first['id']}', 200)),
        '新书.epub');
    final bytes = List.generate(300000, (i) => i % 256);
    await request('/upload?name=..%2Fbad.txt', 415, data: [1]);
    await request('/upload?name=old.pdf', 409, data: [1]);
    await request('/upload?name=test.cbz', 201, data: bytes);
    expect(db.rows.single.getFileName(), 'test.cbz');
    await File('${dir.path}/test.cbz').setLastModified(DateTime.utc(2010));
    final latest = (await books()).first;
    expect(latest['name'], 'test.cbz');
    expect(await request('/book/${latest['id']}', 200), bytes);
    await expectLater(
        storage.save('fail.txt', Stream.error(Exception('cancelled'))),
        throwsException);
    expect(
        dir.listSync().where(
            (f) => f.path.endsWith('.part') || f.path.endsWith('fail.txt')),
        isEmpty);
  });
}
