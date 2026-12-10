import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart'
    show
        generateBookFileName,
        inferFormatFromContentDisposition,
        inferFormatFromFilenameOrUrl,
        inferFormatFromMimeType,
        normalizeBookFormat,
        sniffFormatFromBytes;
import 'package:openlib/services/search_manager.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestPaths extends PathProviderPlatform {
  static final String base =
      '/tmp/openlib_fmt_test_${DateTime.now().millisecondsSinceEpoch}_$pid';

  Future<String> _dir(String name) async {
    final dir = Directory('$base/$name');
    await dir.create(recursive: true);
    return dir.path;
  }

  @override
  Future<String?> getApplicationSupportPath() => _dir('support');

  @override
  Future<String?> getApplicationDocumentsPath() => _dir('documents');

  @override
  Future<String?> getTemporaryPath() => _dir('temp');

  @override
  Future<String?> getLibraryPath() => _dir('library');
}

void main() {
  late Directory saveDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final paths = _TestPaths();
    PathProviderPlatform.instance = paths;
    saveDir = Directory(await paths.getTemporaryPath() ?? '/tmp')
      ..createSync(recursive: true);
    await MyLibraryDb.instance
        .savePreference('bookStorageDirectory', saveDir.path);
  });

  group('Format detection, sniffing, and filename generation', () {
    test('ZlibraryProvider.parseBookPage handles Chinese labels and fallbacks',
        () {
      const chineseHtml = '''
<html><body>
  <h1 itemprop="name">三体</h1>
  <i class="authors"><a href="/author/cixin">刘慈欣</a></i>
  <div class="bookDetailsBox">
    <div class="bookProperty property_year">
      <div class="property_label">年份:</div>
      <div class="property_value">2008</div>
    </div>
    <div class="bookProperty property_publisher">
      <div class="property_label">出版社:</div>
      <div class="property_value">重庆出版社</div>
    </div>
    <div class="bookProperty property_language">
      <div class="property_label">语言:</div>
      <div class="property_value">Chinese</div>
    </div>
    <div class="bookProperty property_file">
      <div class="property_label">文件:</div>
      <div class="property_value">EPUB，2.45 MB</div>
    </div>
  </div>
  <a class="btn dlButton addDownloadedBook" href="/dl/abc123">Download</a>
</body></html>
''';
      final parsed = ZlibraryProvider().parseBookPage(
        chineseHtml,
        'https://z-lib.example',
        'https://z-lib.example/book/12345/santi.html',
      );
      expect(parsed, isNotNull);
      expect(parsed!.format, 'EPUB');
      expect(parsed.publisher, '重庆出版社');
      expect(parsed.info, contains('2.45 MB'));
      expect(parsed.info, contains('2008'));

      const fallbackButtonHtml = '''
<html><body>
  <h1 itemprop="name">Dune</h1>
  <a class="btn dlButton addDownloadedBook" href="/dl/xyz789">
    <span class="book-property__extension">mobi</span>, 3.1 MB
  </a>
</body></html>
''';
      final fallbackParsed = ZlibraryProvider().parseBookPage(
        fallbackButtonHtml,
        'https://z-lib.example',
        'https://z-lib.example/book/999/dune.html',
      );
      expect(fallbackParsed, isNotNull);
      expect(fallbackParsed!.format, 'mobi');

      const queryExtHtml = '''
<html><body>
  <h1 itemprop="name">Neuromancer</h1>
  <a class="btn dlButton" href="https://reader.example/read/file?extension=azw3">Read</a>
  <a class="btn dlButton" href="/dl/n1">DL</a>
</body></html>
''';
      final queryParsed = ZlibraryProvider().parseBookPage(
        queryExtHtml,
        'https://z-lib.example',
        'https://z-lib.example/book/777/neuromancer.html',
      );
      expect(queryParsed, isNotNull);
      expect(queryParsed!.format, 'azw3');
    });

    test('format helpers normalize, infer, and sniff without trailing dots', () {
      expect(normalizeBookFormat(' .EPUB, 1.2 MB '), 'epub');
      expect(normalizeBookFormat('2024'), '');
      expect(normalizeBookFormat(''), '');

      expect(
        generateBookFileName(title: '三体', format: '', md5: 'deadbeef12345678'),
        '三体',
      );
      expect(
        generateBookFileName(
            title: 'Dune', format: 'EPUB', md5: 'deadbeef12345678'),
        'Dune.epub',
      );

      expect(
        inferFormatFromContentDisposition(
            "attachment; filename*=UTF-8''%E4%B8%89%E4%BD%93.epub"),
        'epub',
      );
      expect(
        inferFormatFromContentDisposition('attachment; filename="Clean Code.PDF"'),
        'pdf',
      );
      expect(
        inferFormatFromFilenameOrUrl(
            'https://cdn.example/dl.php?token=1&filename=Book%20File.azw3'),
        'azw3',
      );
      expect(
        inferFormatFromFilenameOrUrl('https://cdn.example/get?ext=fb2'),
        'fb2',
      );
      expect(inferFormatFromMimeType('application/epub+zip; charset=binary'),
          'epub');
      expect(inferFormatFromMimeType('application/pdf'), 'pdf');

      expect(sniffFormatFromBytes(ascii.encode('%PDF-1.7\n')), 'pdf');
      expect(sniffFormatFromBytes(ascii.encode('Rar!\x1a\x07\x00')), 'cbr');
      expect(
        sniffFormatFromBytes(ascii.encode('AT&TFORM\x00\x00\x00\x00DJVM')),
        'djvu',
      );
      final mobiHeader = List<int>.filled(72, 0);
      final marker = ascii.encode('BOOKMOBI');
      for (var i = 0; i < marker.length; i++) {
        mobiHeader[60 + i] = marker[i];
      }
      expect(sniffFormatFromBytes(mobiHeader), 'mobi');
      expect(
        sniffFormatFromBytes([
          0x50,
          0x4B,
          0x03,
          0x04,
          ...ascii.encode('mimetypeapplication/epub+zip'),
        ]),
        'epub',
      );
      expect(
        sniffFormatFromBytes(
            utf8.encode('<FictionBook><body></body></FictionBook>')),
        'fb2',
      );
    });
  });

  group('DownloadManager end-to-end format recovery & deduplication', () {
    test(
        'recovers format from Content-Disposition or magic bytes when task.format is empty and rejects duplicate md5',
        () async {
      final epubBytes = Uint8List.fromList([
        0x50,
        0x4B,
        0x03,
        0x04,
        ...ascii.encode('mimetypeapplication/epub+zip'),
        ...List.filled(64, 42),
      ]);
      final epubMd5 = md5.convert(epubBytes).toString();
      final epubServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => epubServer.close(force: true));
      epubServer.listen((req) async {
        req.response.headers.set(
          'content-disposition',
          "attachment; filename*=UTF-8''%E4%B8%89%E4%BD%93.epub",
        );
        req.response.headers
            .set(HttpHeaders.contentLengthHeader, epubBytes.length);
        req.response.add(epubBytes);
        await req.response.close();
      });

      final manager = DownloadManager();
      await manager.initialize();

      final completed1 = Completer<void>();
      final sub = manager.downloadsStream.listen((downloads) {
        final t = downloads['t_$epubMd5'];
        if (t?.status == DownloadStatus.completed && !completed1.isCompleted) {
          completed1.complete();
        }
      });
      addTearDown(sub.cancel);

      final task1 = DownloadTask(
        id: 't_$epubMd5',
        md5: epubMd5,
        title: '三体（测试）',
        mirrors: ['http://127.0.0.1:${epubServer.port}/dl/stream'],
        format: '',
        link: 'https://example.org/book/1',
      );
      final acceptedFirst = await manager.addDownload(task1);
      final acceptedDup = await manager.addDownload(DownloadTask(
        id: 'dup_$epubMd5',
        md5: epubMd5,
        title: '三体（测试）',
        mirrors: ['http://127.0.0.1:${epubServer.port}/dl/stream'],
        format: '',
        link: 'https://example.org/book/1',
      ));
      expect(acceptedFirst, isTrue);
      expect(acceptedDup, isFalse);

      await completed1.future.timeout(const Duration(seconds: 15));
      final savedEpub = File('${saveDir.path}/三体_测试.epub');
      expect(savedEpub.existsSync(), isTrue);
      final dbBook1 = await MyLibraryDb.instance.getId(epubMd5);
      expect(dbBook1?.format, 'epub');
      expect(dbBook1?.fileName, '三体_测试.epub');
      manager.removeDownload('t_$epubMd5');

      // Second case: opaque URL, no Content-Disposition, octet-stream -> sniff PDF
      final pdfBytes = Uint8List.fromList([
        ...ascii.encode('%PDF-1.7\n'),
        ...List.filled(128, 7),
      ]);
      final pdfMd5 = md5.convert(pdfBytes).toString();
      final pdfServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => pdfServer.close(force: true));
      pdfServer.listen((req) async {
        req.response.headers
            .set(HttpHeaders.contentTypeHeader, 'application/octet-stream');
        req.response.headers
            .set(HttpHeaders.contentLengthHeader, pdfBytes.length);
        req.response.add(pdfBytes);
        await req.response.close();
      });

      final completed2 = Completer<void>();
      final sub2 = manager.downloadsStream.listen((downloads) {
        final t = downloads['t_$pdfMd5'];
        if (t?.status == DownloadStatus.completed && !completed2.isCompleted) {
          completed2.complete();
        }
      });
      addTearDown(sub2.cancel);

      final acceptedPdf = await manager.addDownload(DownloadTask(
        id: 't_$pdfMd5',
        md5: pdfMd5,
        title: 'Sniffed Manual',
        mirrors: ['http://127.0.0.1:${pdfServer.port}/opaque'],
        format: '',
        link: 'https://example.org/book/2',
      ));
      expect(acceptedPdf, isTrue);
      await completed2.future.timeout(const Duration(seconds: 15));
      final savedPdf = File('${saveDir.path}/SniffedManual.pdf');
      expect(savedPdf.existsSync(), isTrue);
      final dbBook2 = await MyLibraryDb.instance.getId(pdfMd5);
      expect(dbBook2?.format, 'pdf');
      expect(dbBook2?.fileName, 'SniffedManual.pdf');
      manager.removeDownload('t_$pdfMd5');
    });
  });
}
