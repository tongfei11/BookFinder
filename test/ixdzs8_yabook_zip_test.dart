import 'dart:convert' show utf8;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/downloads/zip_txt_extractor.dart';
import 'package:openlib/services/book_detail_routing.dart';
import 'package:openlib/services/download_target.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/webview_challenge_solver.dart';

/// Builds a minimal valid ZIP archive with raw Deflate (method 8) entries.
Uint8List _buildDeflateZip(
  Map<String, List<int>> files, {
  Map<String, String> localNameOverrides = const {},
  Map<String, int> crcOverrides = const {},
  Map<String, int> uncompressedSizeOverrides = const {},
}) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  var entryCount = 0;

  void writeU16(BytesBuilder b, int v) {
    final bd = ByteData(2)..setUint16(0, v, Endian.little);
    b.add(bd.buffer.asUint8List());
  }

  void writeU32(BytesBuilder b, int v) {
    final bd = ByteData(4)..setUint32(0, v, Endian.little);
    b.add(bd.buffer.asUint8List());
  }

  for (final entry in files.entries) {
    final cdNameBytes = utf8.encode(entry.key);
    final localNameBytes = utf8.encode(localNameOverrides[entry.key] ?? entry.key);
    final raw = Uint8List.fromList(entry.value);
    final compressed = ZLibEncoder(raw: true).convert(raw);
    final crc = crcOverrides[entry.key] ?? ZipTxtExtractor.computeCrc32(raw);
    final declaredSize = uncompressedSizeOverrides[entry.key] ?? raw.length;
    final localOffset = out.length;

    // Local file header
    writeU32(out, 0x04034b50);
    writeU16(out, 20); // version
    writeU16(out, 0x0800); // UTF-8 flag
    writeU16(out, 8); // deflate
    writeU16(out, 0); // mod time
    writeU16(out, 0); // mod date
    writeU32(out, crc);
    writeU32(out, compressed.length);
    writeU32(out, declaredSize);
    writeU16(out, localNameBytes.length);
    writeU16(out, 0); // extra len
    out.add(localNameBytes);
    out.add(compressed);

    // Central directory header
    writeU32(central, 0x02014b50);
    writeU16(central, 20);
    writeU16(central, 20);
    writeU16(central, 0x0800);
    writeU16(central, 8);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU32(central, crc);
    writeU32(central, compressed.length);
    writeU32(central, declaredSize);
    writeU16(central, cdNameBytes.length);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU32(central, 0);
    writeU32(central, localOffset);
    central.add(cdNameBytes);
    entryCount++;
  }

  final cdOffset = out.length;
  final cdBytes = central.toBytes();
  out.add(cdBytes);

  // End of Central Directory
  writeU32(out, 0x06054b50);
  writeU16(out, 0);
  writeU16(out, 0);
  writeU16(out, entryCount);
  writeU16(out, entryCount);
  writeU32(out, cdBytes.length);
  writeU32(out, cdOffset);
  writeU16(out, 0);

  return out.toBytes();
}

void main() {
  group('ZipTxtExtractor', () {
    test('extracts largest UTF-8 .txt entry from deflate zip and removes archive',
        () async {
      final dir = await Directory.systemTemp.createTemp('zip_txt_test_');
      addTearDown(() => dir.delete(recursive: true));

      const novelContent = '第一章 陨落的天才\n萧炎站在山顶，望着远方。\n';
      final zipBytes = _buildDeflateZip({
        'readme.nfo': utf8.encode('small'),
        'intro.txt': utf8.encode('短简介'),
        '斗破苍穹.txt': utf8.encode(novelContent),
      });
      final zipFile = File('${dir.path}/38804.zip');
      await zipFile.writeAsBytes(zipBytes, flush: true);

      expect(await ZipTxtExtractor.isZipFile(zipFile.path), isTrue);
      final extractedPath = await ZipTxtExtractor.extractPrimaryTxt(zipFile.path);
      expect(extractedPath, '${dir.path}/38804.txt');
      expect(await zipFile.exists(), isFalse);
      expect(await File(extractedPath!).readAsString(), novelContent);
    });

    test('rejects zip bomb exceeding uncompressed limit or ratio', () {
      // Highly compressible 2 MiB payload (~2 KiB compressed -> ~1000x ratio).
      final bombPayload = Uint8List(2 * 1024 * 1024);
      final zipBytes = _buildDeflateZip({'bomb.txt': bombPayload});

      // Rejected by ratio cap even when uncompressed limit is high.
      expect(
        ZipTxtExtractor.extractPrimaryTxtBytes(
          zipBytes,
          maxUncompressedBytes: 10 * 1024 * 1024,
          maxCompressionRatio: 100,
        ),
        isNull,
      );

      // Rejected by explicit uncompressed byte limit (even if header lied).
      final lyingZip = _buildDeflateZip(
        {'bomb.txt': bombPayload},
        uncompressedSizeOverrides: {'bomb.txt': 1024},
      );
      expect(
        ZipTxtExtractor.extractPrimaryTxtBytes(
          lyingZip,
          maxUncompressedBytes: 64 * 1024,
          maxCompressionRatio: 10000,
        ),
        isNull,
      );
    });

    test('rejects CRC-32 mismatch, declared size mismatch, and header filename mismatch',
        () {
      final payload = utf8.encode('正文内容验证测试');

      final badCrc = _buildDeflateZip(
        {'book.txt': payload},
        crcOverrides: {'book.txt': 0xDEADBEEF},
      );
      expect(ZipTxtExtractor.extractPrimaryTxtBytes(badCrc), isNull);

      final badSize = _buildDeflateZip(
        {'book.txt': payload},
        uncompressedSizeOverrides: {'book.txt': payload.length + 10},
      );
      expect(ZipTxtExtractor.extractPrimaryTxtBytes(badSize), isNull);

      final mismatchedName = _buildDeflateZip(
        {'book.txt': payload},
        localNameOverrides: {'book.txt': 'evil.exe'},
      );
      expect(ZipTxtExtractor.extractPrimaryTxtBytes(mismatchedName), isNull);
    });
  });

  group('Ixdzs8Provider', () {
    test('parses search cards, detail page, direct zip link and routing',
        () async {
      final provider = Ixdzs8Provider();
      const searchHtml = '''
<ul>
  <li class="burl" data-url="/read/38804/">
    <img src="https://img.ixdzs8.com/38804.jpg" />
    <h3 class="bname"><a href="/read/38804/">斗破苍穹</a></h3>
    <span class="bauthor"><a href="/author/1">天蚕土豆</a></span>
    <p class="l-p2">这里是属于斗气的世界。</p>
  </li>
</ul>
''';
      final books = provider.parseSearchResults(searchHtml);
      expect(books, hasLength(1));
      expect(books.single.title, '斗破苍穹');
      expect(books.single.author, '天蚕土豆');
      expect(books.single.link, 'https://ixdzs8.com/read/38804/');
      expect(books.single.info, 'Chinese, TXT');

      const detailHtml = '''
<html><head>
  <meta property="og:novel:book_name" content="斗破苍穹" />
  <meta property="og:novel:author" content="天蚕土豆" />
  <meta property="og:image" content="https://img.ixdzs8.com/38804.jpg" />
  <meta property="og:description" content="三十年河东，三十年河西。" />
</head><body>
  <a href="https://down7.ixdzs8.com/38804.zip">TXT下载</a>
</body></html>
''';
      final detail = provider.parseBookPage(
        detailHtml,
        'https://ixdzs8.com/read/38804/',
        '38804',
      );
      expect(detail, isNotNull);
      expect(detail!.title, '斗破苍穹');
      expect(detail.format, 'txt');
      expect(detail.mirror, 'https://down7.ixdzs8.com/38804.zip');
      expect(detail.isFastDownload, isTrue);
      expect(isDirectFileUrl(detail.mirror), isTrue);
      expect(
        await routeBookDetail('https://ixdzs8.com/read/38804/'),
        BookDetailRoute.ixdzs8,
      );
    });

    test('solves challenge token redirect and marks 403 as blocked', () async {
      final prevOverride = WebviewChallengeSolver.overrideIsMobile;
      addTearDown(() => WebviewChallengeSolver.overrideIsMobile = prevOverride);
      WebviewChallengeSolver.overrideIsMobile = false;

      var solved = false;
      String? firstRequestCookie;
      String? postChallengeCookie;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        if (req.uri.queryParameters['challenge'] == 'abc123') {
          solved = true;
          req.response
            ..statusCode = 200
            ..headers.set('set-cookie', '__verified=dyn_tok; Path=/')
            ..write('ok');
        } else if (!solved) {
          firstRequestCookie = req.headers.value('cookie');
          req.response
            ..statusCode = 200
            ..write(
              '<html><script>let token = "abc123"; location.href="?challenge="+token;</script>正在进行安全验证</html>',
            );
        } else {
          postChallengeCookie = req.headers.value('cookie');
          req.response
            ..statusCode = 200
            ..write('''
<li class="burl">
  <h3 class="bname"><a href="/read/38804/">斗破苍穹</a></h3>
  <span class="bauthor">天蚕土豆</span>
</li>
''');
        }
        await req.response.close();
      });

      final provider = Ixdzs8Provider(baseUrl: 'http://127.0.0.1:${server.port}');
      final results = await provider.search(const SearchQuery(text: '斗破苍穹'));
      expect(results, hasLength(1));
      expect(results.single.title, '斗破苍穹');
      // Must NOT send any hardcoded static visitor cookie on initial request.
      expect(firstRequestCookie, isNull);
      expect(postChallengeCookie, contains('__verified=dyn_tok'));

      final blockedServer =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(blockedServer.close);
      blockedServer.listen((req) async {
        req.response.statusCode = 403;
        await req.response.close();
      });
      final blockedProvider =
          Ixdzs8Provider(baseUrl: 'http://127.0.0.1:${blockedServer.port}');
      final empty =
          await blockedProvider.search(const SearchQuery(text: '斗破苍穹'));
      expect(empty, isEmpty);
      expect(blockedProvider.lastSearchBlocked, isTrue);
    });
  });

  group('YabookProvider', () {
    test('POSTs EmpireCMS search, parses cloud-drive badge, detail and routing',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) async {
        if (req.uri.path == '/e/search/index.php') {
          req.response.statusCode = 302;
          req.response.headers.set('location', 'result/?searchid=77');
        } else if (req.uri.path == '/e/search/result/') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write('''
<article class="post">
  <h2 class="posttitle"><a href="/post/19945.html" title="《许三观卖血记》（2024新版）余华【文字版_PDF电子书_雅书】">《许三观卖血记》（2024新版）余华【文字版_PDF电子书_雅书】</a></h2>
  <figure><img src="/images/grey.gif" data-original="/images/cover.jpg.webp" /></figure>
</article>
''');
        } else if (req.uri.path == '/post/19945.html') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write('''
<h2 class="posttitle">《许三观卖血记》（2024新版）余华【文字版_PDF电子书_雅书】</h2>
<div class="postintro">
  <img id="postimg" src="/images/cover.jpg.webp" />
  <p>许三观靠卖血度过人生难关的故事。</p>
</div>
''');
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });

      final base = 'http://127.0.0.1:${server.port}';
      final provider = YabookProvider(baseUrl: base);
      final books = await provider.search(const SearchQuery(text: '余华'));
      expect(books, hasLength(1));
      expect(books.single.title, '许三观卖血记');
      expect(books.single.author, '余华');
      expect(books.single.info, contains('PDF'));
      expect(books.single.info, contains('网盘'));
      expect(books.single.thumbnail, '$base/images/cover.jpg.webp');

      final detail = await provider.bookInfo('$base/post/19945.html');
      expect(detail, isNotNull);
      expect(detail!.title, '许三观卖血记');
      expect(detail.author, '余华');
      expect(detail.format, 'pdf');
      expect(detail.description, contains('卖血'));

      expect(
        await routeBookDetail('https://yabook.blog/post/19945.html'),
        BookDetailRoute.yabook,
      );
      expect(isYabookUrl('https://yabook.blog/post/19945.html'), isTrue);
      expect(
        SearchManager.defaultEnabledProviders.contains(SearchProviderId.ixdzs8),
        isTrue,
      );
      expect(
        SearchManager.defaultEnabledProviders.contains(SearchProviderId.yabook),
        isFalse,
      );
    });
  });
}
