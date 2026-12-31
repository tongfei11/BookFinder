import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/bookfinder/transfer/transfer_server.dart';
import 'package:openlib/bookfinder/transfer/transfer_conversion.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/ui/components/book_card_widget.dart';

void main() {
  test('Search uses the supplied extension and preserves unfamiliar values',
      () {
    for (final ext in ['mobi', 'azw3', 'ABCD', '', '.pdf']) {
      final book = ZlibraryProvider()
          .parseResults(
              '<z-bookcard href="/book/1/test" extension="$ext" language="Chinese"><div slot="title">Test</div></z-bookcard>',
              'https://example.org')
          .single;
      expect(searchFormatLabel(book.copyWith(source: 'Z-Library').format),
          ext.isEmpty ? null : ext.replaceFirst('.', '').toUpperCase());
    }
    expect(searchFormatLabel(null), isNull);
  });
  test(
      'Converts on demand, keeps both renditions for the session and cleans up',
      () async {
    final epub = ChapterBookBuilder.buildEpub(
        const ChapterBookMetadata(title: '测试'),
        [ChapterEntry(title: '章节', content: '中文测试' * 2400)]);
    var reads = 0;
    final server = TransferServer(
        html: '',
        scan: () async => [TransferBook('原书.epub', 'ref', 1, epub.length)],
        read: (_) {
          reads++;
          return Stream.value(epub);
        },
        save: (_, __) async {});
    await server.start(InternetAddress.loopbackIPv4, port: 0);
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    final dirs = Directory.systemTemp.listSync().map((e) => e.path).toSet();
    Future<HttpClientResponse> request(String path, {bool post = false}) async {
      final r = await client.openUrl(
          post ? 'POST' : 'GET', Uri.parse(server.address + path));
      r.followRedirects = false;
      if (post) {
        r.headers.set('Origin', server.address);
        r.contentLength = 0;
      }
      return r.close();
    }

    Future<String> page(String path) async =>
        utf8.decoder.bind(await request(path)).join();
    String? created;
    try {
      final books = jsonDecode(await page('/books'));
      final id = books['books'][0]['id'];
      final path = '/convert/$id';
      final start = await request(path, post: true);
      expect(start.statusCode, 303);
      await start.drain<void>();
      String html = '';
      for (int i = 0; i < 200; i++) {
        html = await page(path);
        if (!html.contains('正在转换')) break;
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(html, contains('下载 MOBI'));
      created = Directory.systemTemp
          .listSync()
          .firstWhere((d) =>
              d.path.contains('bookfinder-mobi-') && !dirs.contains(d.path))
          .path;
      expect(Directory(created).listSync(), hasLength(1));
      final link = RegExp(r'href="(/mobi/[^"]+)"').firstMatch(html)!.group(1)!;
      final response = await request(link);
      expect(response.headers.contentType!.mimeType,
          'application/x-mobipocket-ebook');
      final raw = await response.fold<BytesBuilder>(
          BytesBuilder(), (b, c) => b..add(c));
      final bytes = raw.takeBytes();
      final data = ByteData.sublistView(bytes);
      int offset(int i) => data.getUint32(78 + 8 * i);
      expect(ascii.decode(bytes.sublist(60, 68)), 'BOOKMOBI');
      expect(data.getUint32(offset(0) + 36), 6);
      final boundary = List.generate(data.getUint16(76), offset).firstWhere(
          (n) =>
              n + 8 <= bytes.length &&
              latin1.decode(bytes.sublist(n, n + 8)) == 'BOUNDARY');
      expect(data.getUint32(boundary + 8 + 36), 8);
      for (final header in [offset(0), boundary + 8]) {
        final i = List.generate(data.getUint16(76), offset).indexOf(header);
        final text = utf8.decode(bytes.sublist(
            offset(i + 1), offset(i + 1 + data.getUint16(header + 8))));
        expect('中文测试'.allMatches(text), hasLength(2400));
      }
      await (await request(path, post: true)).drain<void>();
      expect(reads, 1);
    } finally {
      client.close(force: true);
      await server.stop();
    }
    expect(Directory(created).existsSync(), isFalse);
  });
  test('Invalid input and cancellation leave no downloadable result', () async {
    for (final cancel in [false, true]) {
      final job = TransferConversion('test.mobi')
        ..start(Stream.value([1, 2]), 2, 'test');
      if (!cancel) {
        for (int i = 0; i < 100 && job.progress >= 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(job.progress, -1);
      }
      await job.dispose();
      expect(job.result, isNull);
    }
  });
}
