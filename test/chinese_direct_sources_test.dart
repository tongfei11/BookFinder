import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/core/book_language.dart';
import 'package:openlib/services/book_detail_routing.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_target.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/slum_catalogue.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakePathProvider extends PathProviderPlatform {
  Future<String> _dir(String name) async {
    final dir = Directory('/tmp/openlib_cn_sources_test/$name');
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
  setUpAll(() {
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      PathProviderPlatform.instance = _FakePathProvider();
    }
  });

  setUp(() {
    HaodooProvider.clearCache();
  });

  group('HaodooProvider', () {
    const catalog100Html = '''
<html><body>
  <div class="booklist a03">
    <font color="CC0000">魯迅</font><a href="?M=book&P=435">【吶喊】</a><br>
    <hr class="s">
    <font color="CC0000">沈從文</font><br>
    <a href="?M=book&P=394">【邊城】</a><br>
    <a href="?M=Share&P=1010490145">【邊城（版本二）】</a><br>
    <font color="CC0000">老舍</font><a href="?M=book&P=401">《駱駝祥子》</a><br>
    <font color="CC0000">錄音讀友</font><a href="?M=book&P=audioAB001">【有聲書樣本】</a><br>
  </div>
</body></html>
''';

    const catalogMartialHtml = '''
<html><body>
  <div class="booklist">
    <font color="CC0000">金庸</font>
    <a href="?M=book&P=55">【射鵰英雄傳】</a>
    <a href="?M=book&P=56">【神鵰俠侶】</a>
  </div>
</body></html>
''';

    test('parseCatalogHtml extracts authors, modes, titles and skips audio',
        () {
      final provider = HaodooProvider();
      final entries = provider.parseCatalogHtml(catalog100Html);

      expect(entries, hasLength(4));
      expect(entries[0].author, '魯迅');
      expect(entries[0].title, '吶喊');
      expect(entries[0].mode, 'book');
      expect(entries[0].bookId, '435');

      expect(entries[2].author, '沈從文');
      expect(entries[2].title, '邊城（版本二）');
      expect(entries[2].mode, 'Share');
      expect(entries[2].bookId, '1010490145');

      expect(entries[3].author, '老舍');
      expect(entries[3].title, '駱駝祥子');
      expect(entries.any((e) => e.bookId.contains('audio')), isFalse);
    });

    test('search matches Simplified queries across cached Traditional catalogs',
        () async {
      var hits = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        hits++;
        final p = req.uri.queryParameters['P'];
        final body = switch (p) {
          '100' => catalog100Html,
          'martial' => catalogMartialHtml,
          _ => '<html><body></body></html>',
        };
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(body);
        await req.response.close();
      });

      final provider = HaodooProvider(
        baseUrl: 'http://127.0.0.1:${server.port}',
        catalogSlugs: const ['100', 'martial'],
      );

      final shediao = await provider.search(const SearchQuery(text: '射雕英雄传'));
      expect(hits, 2);
      expect(shediao, hasLength(1));
      expect(shediao.single.title, '射鵰英雄傳');
      expect(shediao.single.author, '金庸');
      expect(shediao.single.md5, 'haodoo_book_55');
      expect(shediao.single.link,
          'http://127.0.0.1:${server.port}/?M=book&P=55');
      expect(shediao.single.info, 'Chinese, EPUB');
      expect(bookLanguageName(shediao.single.info), 'Chinese');

      // Second search must hit in-memory cache with 0 extra HTTP requests.
      final nahan = await provider.search(const SearchQuery(text: '呐喊'));
      expect(hits, 2);
      expect(nahan.single.title, '吶喊');

      final biancheng = await provider.search(const SearchQuery(text: '边城'));
      expect(biancheng.length, 2);

      final page2 =
          await provider.search(const SearchQuery(text: '边城', page: 2));
      expect(page2, isEmpty);
    });

    test('bookInfo parses SetTitle, cover, volume note and direct EPUB URL',
        () async {
      const bookHtml = '''
<html><head><title>好讀</title></head><body>
<script>SetTitle("金庸【射鵰英雄傳】");</script>
<table><tr><td>
<font color="CC0000">金庸</font>《射鵰英雄傳一》<br>
<input type="button" value="下載 updb 檔" onClick = "DownloadUpdb('D55a')"><font size=2> (473K)</font><br>
<input type="button" value="下載 prc 檔" onClick = "DownloadPrc('D55a')"><font size=2> (503K)</font><br>
<input type="button" value="下載直式 mobi 檔" onClick = "DownloadMobi('DV55a')"><font size=2> (1371K)</font><br>
<input type="button" value="下載 epub 檔" onClick = "DownloadEpub('D55a')"><font size=2> (323K)</font><br>
<input type="button" value="下載直式 epub 檔" onClick = "DownloadVEpub('DV55a')"><font size=2> (324K)</font><br>
<input type="button" value="下載第二冊 epub" onClick = "DownloadEpub('D55b')"><font size=2> (310K)</font><br>
<img src="covers/55.jpg" />
<strong>本書簡介：</strong><br>
郭靖與黃蓉的江湖故事。<br>
</td></tr></table>
</body></html>
''';

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(bookHtml);
        await req.response.close();
      });

      final base = 'http://127.0.0.1:${server.port}';
      final provider = HaodooProvider(baseUrl: base);
      final info = await provider.bookInfo('$base/?M=book&P=55');

      expect(info, isNotNull);
      expect(info!.title, '射鵰英雄傳');
      expect(info.author, '金庸');
      expect(info.thumbnail, '$base/covers/55.jpg');
      expect(info.format, 'epub');
      expect(info.mirror, '$base/PDB/D/55a.epub');
      expect(info.isFastDownload, isTrue);
      expect(info.info, 'Chinese, EPUB, 323K');
      expect(info.description, contains('共 2 冊'));
      expect(info.description, contains('郭靖與黃蓉'));
    });
  });

  group('KgbookProvider', () {
    const searchResultHtml = '''
<html><body>
  <div id="slist">
    <li>
      <h1><a href="https://kgbook.example/xiandaiwenxue/386.html">活着</a></h1>
      <span class="text">余华代表作。</span>
      <span class="class">栏目：[<a href="/xiandaiwenxue/">现代文学</a>]</span>
      <span class="t">发布时间：2010-12-31</span>
    </li>
    <li>
      <h1><a href="/page/about.html">关于我们</a></h1>
    </li>
  </div>
</body></html>
''';

    const page2Html = '''
<html><body>
  <div id="slist">
    <li>
      <h1><a href="/xiandaiwenxue/681.html">许三观卖血记</a></h1>
      <span class="class">栏目：[<a href="/xiandaiwenxue/">现代文学</a>]</span>
      <span class="t">发布时间：2011-03-06</span>
    </li>
  </div>
</body></html>
''';

    test('search converts Traditional -> Simplified, follows POST 302 redirect and paginates',
        () async {
      String? postedKeyboard;
      final seenRequests = <String>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) async {
        seenRequests.add('${req.method} ${req.uri}');
        if (req.uri.path == '/e/search/index.php' && req.method == 'POST') {
          final body = await utf8.decoder.bind(req).join();
          postedKeyboard = Uri.splitQueryString(body)['keyboard'];
          req.response
            ..statusCode = 302
            ..headers.set('location', 'result/?searchid=21');
          await req.response.close();
          return;
        }
        if (req.uri.path == '/e/search/result/' &&
            req.uri.queryParameters['searchid'] == '21') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write(searchResultHtml.replaceAll(
                'https://kgbook.example', 'http://127.0.0.1:${server.port}'));
          await req.response.close();
          return;
        }
        if (req.uri.path == '/e/search/result/index.php' &&
            req.uri.queryParameters['page'] == '1' &&
            req.uri.queryParameters['searchid'] == '21') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write(page2Html);
          await req.response.close();
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });

      final base = 'http://127.0.0.1:${server.port}';
      final provider = KgbookProvider(baseUrl: base);

      final page1 = await provider.search(const SearchQuery(text: '餘華'));
      expect(postedKeyboard, '余华');
      expect(page1, hasLength(1));
      expect(page1.single.title, '活着');
      expect(page1.single.md5, 'kgbook_386');
      expect(page1.single.publisher, '现代文学');
      expect(page1.single.info, 'Chinese, 2010');

      final page2 = await provider.search(const SearchQuery(text: '餘華', page: 2));
      expect(page2, hasLength(1));
      expect(page2.single.title, '许三观卖血记');
      expect(page2.single.link, '$base/xiandaiwenxue/681.html');
    });

    test('bookInfo parses metadata, prefers EPUB over AZW3/PDF and skips purchase button',
        () async {
      const bookHtml = '''
<html><body>
  <div id="main">
    <nav id="location"><a href="/">首页</a> &gt; <a href="/jiaoyuxuexi/">教育学习</a></nav>
    <h1 class="news_title">提问的艺术</h1>
    <div id="news_picture">
      <img src="/d/file/202602/cover.jpg" />
    </div>
    <div id="news_details">
      <ul>
        <li>作者：尼尔·布朗</li>
        <li>格式：azw3 / mobi / epub</li>
        <li>语言：简体中文</li>
        <li>大小：618 KB</li>
        <li>整理时间：2026-02-01</li>
      </ul>
    </div>
    <div id="introduction">
      <h3>简介：</h3>
      <p>批判性思维经典指南。</p>
      <a class="button" href="https://kgbook.com/e/DownSys/GetDown?classid=15&amp;id=9952&amp;pathid=0">azw3格式</a>
      <a class="button" href="/e/DownSys/GetDown?classid=15&amp;id=9952&amp;pathid=2">epub格式</a>
      <a href="https://search.jd.com/Search?keyword=x" class="button alert">购买正版</a>
    </div>
  </div>
</body></html>
''';

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(bookHtml);
        await req.response.close();
      });

      final base = 'http://127.0.0.1:${server.port}';
      final provider = KgbookProvider(baseUrl: base);
      final info =
          await provider.bookInfo('$base/jiaoyuxuexi/9952.html');

      expect(info, isNotNull);
      expect(info!.title, '提问的艺术');
      expect(info.author, '尼尔·布朗');
      expect(info.thumbnail, '$base/d/file/202602/cover.jpg');
      expect(info.format, 'epub');
      expect(info.mirror, '$base/e/DownSys/GetDown?classid=15&id=9952&pathid=2');
      expect(info.isFastDownload, isTrue);
      expect(info.info, 'Chinese, EPUB, 618 KB, 2026');
      expect(info.description, '批判性思维经典指南。');
      expect(info.md5, 'kgbook_9952');
    });
  });

  group('Routing, SearchManager integration & direct URL classification', () {
    test('routeBookDetail routes Haodoo and KGbook without catalogue lookup',
        () async {
      final emptySlum = InstanceManager.forTest(
        catalogue: SlumCatalogue(
          store: MemoryPreferenceStore(),
          baseUrl: 'http://127.0.0.1:1',
        ),
        store: MemoryPreferenceStore(),
      );

      expect(
        await routeBookDetail('https://www.haodoo.net/?M=book&P=55',
            manager: emptySlum),
        BookDetailRoute.haodoo,
      );
      expect(
        await routeBookDetail('https://kgbook.com/xiandaiwenxue/386.html',
            manager: emptySlum),
        BookDetailRoute.kgbook,
      );
    });

    test('isDirectFileUrl recognizes Haodoo PDB files and KGbook GetDown endpoints',
        () {
      expect(isDirectFileUrl('https://www.haodoo.net/PDB/D/55a.epub'), isTrue);
      expect(isDirectFileUrl('https://www.haodoo.net/PDB/A/435.mobi'), isTrue);
      expect(
        isDirectFileUrl(
            'https://kgbook.com/e/DownSys/GetDown?classid=15&id=9952&pathid=2'),
        isTrue,
      );
      expect(
        isDirectFileUrl('https://www.haodoo.net/?M=book&P=55'),
        isFalse,
      );
      expect(
        isDirectFileUrl('https://kgbook.com/xiandaiwenxue/386.html'),
        isFalse,
      );
    });

    test('SearchManager skips duplicate S2T queries for Haodoo & KGbook',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'haodoo,kgbook');

      var haodooHttpCount = 0;
      final haodooServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(haodooServer.close);
      haodooServer.listen((req) async {
        haodooHttpCount++;
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(
              '<div class="booklist"><font color="CC0000">劉慈欣</font><a href="?M=book&P=99">【三體】</a></div>');
        await req.response.close();
      });

      var kgPostCount = 0;
      final kgServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(kgServer.close);
      kgServer.listen((req) async {
        if (req.method == 'POST') {
          kgPostCount++;
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write(
                '<div id="slist"><li><h1><a href="/kehuan/1.html">三体</a></h1></li></div>');
          await req.response.close();
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });

      final manager = SearchManager(
        database: db,
        providers: [
          HaodooProvider(
            baseUrl: 'http://127.0.0.1:${haodooServer.port}',
            catalogSlugs: const ['scifi'],
          ),
          KgbookProvider(baseUrl: 'http://127.0.0.1:${kgServer.port}'),
        ],
      );

      final updates = await manager
          .searchStream(const SearchQuery(
            text: '三体',
            syncTraditionalSimplified: true,
          ))
          .toList();

      expect(haodooHttpCount, 1);
      expect(kgPostCount, 1);
      expect(updates.last.books.map((b) => b.source).toSet(),
          {'好读网', '苦瓜书盘'});
      expect(updates.last.books.map((b) => b.title), containsAll(['三體', '三体']));
    });
  });
}
