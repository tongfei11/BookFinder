// Tests for Z-Library mirror probing (redirect path preservation, 503 PoW /
// 403 CF challengeSolvable status, 517 fallback ordering, WebView search
// fallback) and locale-aware home recommendations / GoodReads parser fixes.

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/recommendations/locale_recommendations.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/goodreads.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/slum_catalogue.dart';
import 'package:openlib/services/webview_challenge_solver.dart';
import 'package:openlib/ui/components/error_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  group('MirrorProber Z-Library challenge & redirect fixes', () {
    test(
        '301 redirect dropping /eapi/info/domains re-targets domains endpoint on destination host',
        () async {
      final destServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final redirServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(destServer.close);
      addTearDown(redirServer.close);

      destServer.listen((req) async {
        if (req.uri.path == '/eapi/info/domains') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'success': 1,
              'domains': ['dest.zlib.example'],
            }));
        } else {
          req.response.statusCode = 503;
          req.response.write('should have targeted /eapi/info/domains');
        }
        await req.response.close();
      });

      redirServer.listen((req) async {
        req.response.statusCode = 301;
        req.response.headers.set('location', 'http://127.0.0.1:${destServer.port}/');
        await req.response.close();
      });

      final prober = MirrorProber();
      final result =
          await prober.probeZlibrary('http://127.0.0.1:${redirServer.port}');
      expect(result.reachable, isTrue);
      expect(result.status, ProbeStatus.reachable);
      expect(result.finalOrigin, 'http://127.0.0.1:${destServer.port}');
      expect(result.discoveredDomains, ['dest.zlib.example']);
    });

    test('503 DiamWall PoW and 403 Cloudflare classify as challengeSolvable (not unreachable)',
        () async {
      final powServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final cfServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(powServer.close);
      addTearDown(cfServer.close);

      powServer.listen((req) async {
        req.response
          ..statusCode = 503
          ..headers.contentType = ContentType.html
          ..write(
            "<html><title>Checking your browser ...</title><script>'FBEE0EB6D4BE4A49439FD08D04A15A0230FD7365','c_token='</script></html>",
          );
        await req.response.close();
      });

      cfServer.listen((req) async {
        req.response
          ..statusCode = 403
          ..headers.set('cf-mitigated', 'challenge')
          ..write('<html><title>Just a moment...</title></html>');
        await req.response.close();
      });

      final prober = MirrorProber();
      final powRes =
          await prober.probeZlibrary('http://127.0.0.1:${powServer.port}');
      expect(powRes.status, ProbeStatus.challengeSolvable);
      expect(powRes.needsChallenge, isTrue);
      expect(powRes.isUnreachableLocally, isFalse);

      final cfRes =
          await prober.probeZlibrary('http://127.0.0.1:${cfServer.port}');
      expect(cfRes.status, ProbeStatus.challengeSolvable);
      expect(cfRes.needsChallenge, isTrue);
      expect(cfRes.isUnreachableLocally, isFalse);
    });
  });

  group('InstanceManager challenge & 517 ordering', () {
    test(
        'ranks reachable ahead of challengeSolvable and uses 517 only as last-resort WebView fallback',
        () async {
      final slum = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final fastProtected = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final cfGate = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final firewall517 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(slum.close);
      addTearDown(fastProtected.close);
      addTearDown(cfGate.close);
      addTearDown(firewall517.close);

      fastProtected.listen((req) async {
        if (req.uri.path == '/eapi/info/domains') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'success': 1, 'domains': ['fast.example']}));
        } else {
          req.response.statusCode = 200;
        }
        await req.response.close();
      });

      cfGate.listen((req) async {
        req.response
          ..statusCode = 403
          ..headers.set('cf-mitigated', 'challenge')
          ..write('Just a moment');
        await req.response.close();
      });

      firewall517.listen((req) async {
        req.response
          ..statusCode = 517
          ..write('Access Denied | DiamWall');
        await req.response.close();
      });

      slum.listen((req) async {
        if (req.uri.path == '/zlibrary.html') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write('''
<div class="card" id="z.cf">
  <a class="card-title" href="http://127.0.0.1:${cfGate.port}">http://127.0.0.1:${cfGate.port}</a>
  <span class="status-badge protected">protected</span>
  <div><strong>Protected Site</strong><span>Cloudflare</span></div>
</div>
<div class="card" id="z.fast">
  <a class="card-title" href="http://127.0.0.1:${fastProtected.port}">http://127.0.0.1:${fastProtected.port}</a>
  <span class="status-badge protected">protected</span>
  <div><strong>Protected Site</strong><span>Cloudflare</span></div>
</div>
<div class="card" id="z.fw">
  <a class="card-title" href="http://127.0.0.1:${firewall517.port}">http://127.0.0.1:${firewall517.port}</a>
  <span class="status-badge protected">protected</span>
</div>
''');
        } else {
          req.response.statusCode = 200;
        }
        await req.response.close();
      });

      final manager = InstanceManager.forTest(
        catalogue: SlumCatalogue(baseUrl: 'http://127.0.0.1:${slum.port}'),
        store: MemoryPreferenceStore(),
      );

      await manager.probeService(MirrorService.zlibrary);
      final urls = await manager.enabledUrls(MirrorService.zlibrary);

      expect(urls, [
        'http://127.0.0.1:${fastProtected.port}',
        'http://127.0.0.1:${cfGate.port}',
      ]);

      // Verify sole 517 fallback behavior when no healthier mirror exists.
      final fwSlum = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(fwSlum.close);
      fwSlum.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(req.uri.path == '/zlibrary.html'
              ? '<div class="card" id="z.fw"><a class="card-title" href="http://127.0.0.1:${firewall517.port}">http://127.0.0.1:${firewall517.port}</a><span class="status-badge protected">protected</span></div>'
              : '');
        await req.response.close();
      });
      final fwOnlyManager = InstanceManager.forTest(
        catalogue: SlumCatalogue(baseUrl: 'http://127.0.0.1:${fwSlum.port}'),
        store: MemoryPreferenceStore(),
      );
      await fwOnlyManager.probeService(MirrorService.zlibrary);
      expect(
        await fwOnlyManager.enabledUrls(MirrorService.zlibrary, headlessOnly: false),
        ['http://127.0.0.1:${firewall517.port}'],
      );
      expect(
        await fwOnlyManager.enabledUrls(MirrorService.zlibrary, headlessOnly: true),
        isEmpty,
      );
    });
  });

  test('ZlibraryProvider.search falls back to WebviewChallengeSolver on 403/517',
      () async {
    final prevOverride = WebviewChallengeSolver.overrideIsMobile;
    final prevGui = WebviewChallengeSolver.guiEnabled;
    final prevFallback = WebviewChallengeSolver.visibleSolverFallback;
    addTearDown(() {
      WebviewChallengeSolver.overrideIsMobile = prevOverride;
      WebviewChallengeSolver.guiEnabled = prevGui;
      WebviewChallengeSolver.visibleSolverFallback = prevFallback;
      ChallengeHtmlCache.clear();
    });

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((req) async {
      req.response
        ..statusCode = 403
        ..headers.set('cf-mitigated', 'challenge')
        ..write('<html><title>Just a moment...</title></html>');
      await req.response.close();
    });

    WebviewChallengeSolver.overrideIsMobile = true;
    WebviewChallengeSolver.guiEnabled = false;
    final requestedUrls = <String>[];
    WebviewChallengeSolver.visibleSolverFallback = (url) async {
      requestedUrls.add(url);
      final padding = '<!-- ${'x' * 1100} -->';
      return '''
<html><body>
  $padding
  <z-bookcard href="/book/99/dune.html" extension="EPUB" filesize="2.1 MB" year="1965" language="English">
    <div slot="title">Dune</div>
    <div slot="author">Frank Herbert</div>
  </z-bookcard>
</body></html>
''';
    };

    final provider = ZlibraryProvider(mirrors: ['http://127.0.0.1:${server.port}']);
    final books = await provider.search(
      const SearchQuery(text: 'Dune WebView Fallback'),
    );

    expect(requestedUrls, hasLength(1));
    expect(books, hasLength(1));
    expect(books.single.title, 'Dune');
    expect(books.single.author, 'Frank Herbert');
  });

  group('Locale recommendations & GoodReads parser fixes', () {
    test('cleanBookSearchTitle trims promotional chart suffixes cleanly', () {
      expect(
        cleanBookSearchTitle('不理想的妻子（唐嫣主演《此刻的生活》影视原著）'),
        '不理想的妻子',
      );
      expect(cleanBookSearchTitle('三体全集（全三册）'), '三体全集');
      expect(cleanBookSearchTitle('活着'), '活着');
    });

    test('parseWeReadBookList and parseDoubanCollection parse domestic feeds', () {
      final weread = parseWeReadBookList({
        'books': [
          {
            'bookInfo': {
              'title': '三体全集（全三册）',
              'author': '刘慈欣',
              'cover': 'https://cdn.weread.qq.com/cover/santi.jpg',
            },
          },
        ],
      });
      expect(weread, hasLength(1));
      expect(weread.single.title, '三体全集（全三册）');
      expect(weread.single.searchQuery, '三体全集');
      expect(weread.single.author, '刘慈欣');
      expect(weread.single.coverHeaders?['User-Agent'], contains('Mozilla/'));

      final douban = parseDoubanCollection({
        'subject_collection_items': [
          {
            'title': '活着',
            'info': '余华 / 作家出版社 / 2012-8',
            'cover': {'url': 'http://img9.doubanio.com/view/subject/l/public/s1.jpg'},
          },
        ],
      });
      expect(douban, hasLength(1));
      expect(douban.single.title, '活着');
      expect(douban.single.author, '余华');
      expect(douban.single.thumbnail,
          'https://img9.doubanio.com/view/subject/l/public/s1.jpg');
      expect(douban.single.coverHeaders?['Referer'], 'https://book.douban.com/');
      expect(douban.single.coverHeaders?['User-Agent'], contains('Mozilla/'));

      final ol = parseOpenLibraryTrendingJson({
        'works': [
          {
            'title': 'Atomic Habits',
            'author_name': ['James Clear'],
            'cover_i': 12539702,
          },
        ],
      });
      expect(ol, hasLength(1));
      expect(
        ol.single.thumbnail,
        'https://covers.openlibrary.org/b/id/12539702-M.jpg',
      );
    });

    test('SubCategoriesTypeList extracts GoodReads listImgs without selector bugs',
        () {
      const html = '''
<div class="listImgs">
  <a href="/book/show/44767458-dune">
    <img title="Dune" src="https://i.gr-assets.com/images/S/compressed.photo._SY75_.jpg" />
  </a>
</div>
''';
      final parsed = SubCategoriesTypeList().parseHtml(html);
      expect(parsed, hasLength(1));
      expect(parsed.single.title, 'Dune');
      expect(parsed.single.link, '/book/show/44767458-dune');
      expect(parsed.single.thumbnail, contains('._SY225_.'));
    });
  });

  group('Manual WebView challenge solving', () {
    test('WebviewChallengeSolver.isChallengePage detects DiamWall 517 pages', () {
      expect(
        WebviewChallengeSolver.isChallengePage(
          title: 'Access Denied | DiamWall',
          bodySnippet: '',
        ),
        isTrue,
      );
      expect(
        WebviewChallengeSolver.isChallengePage(
          title: 'Blocked',
          bodySnippet:
              'Our system has detected unusual traffic from your computer network.',
        ),
        isTrue,
      );
    });

    test(
        'InstanceManager.markManualVerified promotes 517/circuit-broken mirror to top reachable priority',
        () async {
      final slum = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final slowReachable = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final firewall517 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(slum.close);
      addTearDown(slowReachable.close);
      addTearDown(firewall517.close);

      slowReachable.listen((req) async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        if (req.uri.path == '/eapi/info/domains') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'success': 1, 'domains': ['slow.example']}));
        } else {
          req.response.statusCode = 200;
        }
        await req.response.close();
      });

      firewall517.listen((req) async {
        req.response
          ..statusCode = 517
          ..write('Access Denied | DiamWall');
        await req.response.close();
      });

      slum.listen((req) async {
        if (req.uri.path == '/zlibrary.html') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.html
            ..write('''
<div class="card" id="z.slow">
  <a class="card-title" href="http://127.0.0.1:${slowReachable.port}">http://127.0.0.1:${slowReachable.port}</a>
  <span class="status-badge up">up</span>
</div>
<div class="card" id="z.fw">
  <a class="card-title" href="http://127.0.0.1:${firewall517.port}">http://127.0.0.1:${firewall517.port}</a>
  <span class="status-badge protected">protected</span>
</div>
''');
        } else {
          req.response.statusCode = 200;
        }
        await req.response.close();
      });

      final manager = InstanceManager.forTest(
        catalogue: SlumCatalogue(baseUrl: 'http://127.0.0.1:${slum.port}'),
        store: MemoryPreferenceStore(),
      );

      await manager.probeService(MirrorService.zlibrary);
      final fwUrl = 'http://127.0.0.1:${firewall517.port}';
      final slowUrl = 'http://127.0.0.1:${slowReachable.port}';
      final fwHost = '127.0.0.1:${firewall517.port}';

      expect(
        manager.probeResultFor(MirrorService.zlibrary, fwUrl)?.status,
        ProbeStatus.diamWall,
      );
      expect(await manager.enabledUrls(MirrorService.zlibrary), [slowUrl]);

      // Trip the circuit breaker on the 517 mirror as well.
      for (var i = 0; i < 3; i++) {
        manager.circuitBreaker.recordFailure(MirrorService.zlibrary, fwHost);
      }
      expect(
        manager.circuitBreaker.isOpen(MirrorService.zlibrary, fwHost),
        isTrue,
      );

      manager.markManualVerified(MirrorService.zlibrary, fwUrl);

      final verified = manager.probeResultFor(MirrorService.zlibrary, fwUrl);
      expect(verified?.status, ProbeStatus.reachable);
      expect(verified?.reachable, isTrue);
      expect(
        manager.circuitBreaker.isOpen(MirrorService.zlibrary, fwHost),
        isFalse,
      );
      expect(
        await manager.enabledUrls(MirrorService.zlibrary),
        [fwUrl, slowUrl],
      );
    });
  });

  group('Fanqie Novel categories', () {
    test('chineseCategories exposes male, female, and finished Fanqie charts',
        () {
      final tags = chineseCategories.map((c) => c.tag).toList();
      expect(tags, containsAll([
        'fanqie:male_hot',
        'fanqie:female_hot',
        'fanqie:finished_hot',
      ]));
    });

    test('parseFanqieLibraryBookIds upgrades http covers and extracts ids', () {
      final entries = parseFanqieLibraryBookIds({
        'code': 0,
        'data': {
          'book_list': [
            {
              'book_id': '7665193065501445145',
              'book_name': '\uE522\uE42B\uE4C4',
              'thumb_url': 'http://p3-reading-sign.fqnovelpic.com/a.jpg',
            },
            {
              'bookId': '7617740782291651646',
              'thumbUrl': 'https://p3-reading-sign.fqnovelpic.com/b.jpg',
            },
          ],
        },
      });
      expect(entries, hasLength(2));
      expect(entries[0].bookId, '7665193065501445145');
      expect(entries[0].cover, 'https://p3-reading-sign.fqnovelpic.com/a.jpg');
      expect(entries[1].bookId, '7617740782291651646');
      expect(entries[1].cover, 'https://p3-reading-sign.fqnovelpic.com/b.jpg');
    });

    test(
        'parseFanqieBookPageMeta strips suffixes cleanly and rejects PUA/generic titles',
        () {
      const normalHtml = '''
<html><head>
<title>星际_重燃完整版在线免费阅读_星际_重燃小说_番茄小说官网</title>
</head><body>
<span class="author-name-text">天蚕土豆</span>
</body></html>
''';
      final normal = parseFanqieBookPageMeta(normalHtml);
      expect(normal, isNotNull);
      expect(normal!.title, '星际_重燃');
      expect(normal.author, '天蚕土豆');

      const genericHtml =
          '<html><head><title>番茄小说官网</title></head><body></body></html>';
      expect(parseFanqieBookPageMeta(genericHtml), isNull);

      const rankHtml =
          '<html><head><title>小说排行榜_番茄小说官网</title></head><body></body></html>';
      expect(parseFanqieBookPageMeta(rankHtml), isNull);

      const puaHtml = '''
<html><head>
<title>伪\uE4C2完整版在线免费阅读_番茄小说官网</title>
</head><body></body></html>
''';
      expect(parseFanqieBookPageMeta(puaHtml), isNull);
    });

    test(
        'fetchCategoryForTag resolves fanqie:male_hot preserving order & skipping failed pages while fetchTrendingForLanguage avoids fanqienovel.com',
        () async {
      final requestedUris = <Uri>[];
      final fakeDio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              requestedUris.add(options.uri);
              final u = options.uri.toString();
              if (u.contains('/api/author/library/book_list/v0/')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: jsonEncode({
                    'code': 0,
                    'data': {
                      'book_list': [
                        {
                          'book_id': '101',
                          'book_name': '\uE001',
                          'thumb_url': 'http://img.fqnovel.com/101.jpg',
                        },
                        {
                          'book_id': '102',
                          'book_name': '\uE002',
                          'thumb_url': 'http://img.fqnovel.com/102.jpg',
                        },
                        {
                          'book_id': '103',
                          'book_name': '\uE003',
                          'thumb_url': 'https://img.fqnovel.com/103.jpg',
                        },
                      ],
                    },
                  }),
                ));
                return;
              }
              if (u.endsWith('/page/101')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data:
                      '<title>神通者完整版在线免费阅读_神通者小说_番茄小说官网</title><span class="author-name-text">天蚕土豆</span>',
                ));
                return;
              }
              if (u.endsWith('/page/102')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 500,
                  data: 'error',
                ));
                return;
              }
              if (u.endsWith('/page/103')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data:
                      '<title>深空彼岸（精校版）完整版在线免费阅读_番茄小说官网</title><span class="author-name-text">辰东</span>',
                ));
                return;
              }
              if (u.contains('weread.qq.com')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: jsonEncode({
                    'books': [
                      {
                        'bookInfo': {
                          'title': '三体',
                          'author': '刘慈欣',
                          'cover': 'https://cdn.weread.qq.com/santi.jpg',
                        },
                      },
                    ],
                  }),
                ));
                return;
              }
              if (u.contains('m.douban.com')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: jsonEncode({
                    'subject_collection_items': [
                      {
                        'title': '活着',
                        'info': '余华 / 作家出版社',
                        'cover': {
                          'url': 'https://img9.doubanio.com/s1.jpg',
                        },
                      },
                    ],
                  }),
                ));
                return;
              }
              handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 404,
                data: '',
              ));
            },
          ),
        );

      final books = await fetchCategoryForTag('fanqie:male_hot', dio: fakeDio);
      expect(books, hasLength(2));
      expect(books[0].title, '神通者');
      expect(books[0].author, '天蚕土豆');
      expect(books[0].thumbnail, 'https://img.fqnovel.com/101.jpg');
      expect(books[0].coverHeaders?['User-Agent'], contains('Mozilla/'));
      expect(books[1].title, '深空彼岸（精校版）');
      expect(books[1].searchQuery, '深空彼岸');

      requestedUris.clear();
      final trending = await fetchTrendingForLanguage('zh', dio: fakeDio);
      expect(trending, isNotEmpty);
      expect(
        requestedUris.any((u) => u.host.contains('fanqienovel.com')),
        isFalse,
      );
    });
  });

  group('Trending fallback & cache resilience', () {
    test('en trending falls back to WeRead/Douban when overseas sources fail',
        () async {
      final fakeDio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final host = options.uri.host;
              if (host.contains('weread.qq.com')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: jsonEncode({
                    'books': [
                      {
                        'bookInfo': {
                          'title': '三体',
                          'author': '刘慈欣',
                          'cover': 'https://cdn.weread.qq.com/santi.jpg',
                        },
                      },
                    ],
                  }),
                ));
                return;
              }
              if (host.contains('m.douban.com')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: jsonEncode({
                    'subject_collection_items': [
                      {
                        'title': '活着',
                        'info': '余华 / 作家出版社',
                        'cover': {'url': 'https://img9.doubanio.com/s1.jpg'},
                      },
                    ],
                  }),
                ));
                return;
              }
              handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 500,
                data: 'unavailable',
              ));
            },
          ),
        );

      final books = await fetchTrendingForLanguage('en', dio: fakeDio);
      final titles = books.map((b) => b.title).toList();
      expect(titles, containsAll(['三体', '活着']));
    });

    test('zh trending falls back to OpenLibrary/PRH when domestic sources fail',
        () async {
      final fakeDio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final host = options.uri.host;
              if (host.contains('openlibrary.org')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: jsonEncode({
                    'works': [
                      {
                        'title': 'Atomic Habits',
                        'author_name': ['James Clear'],
                        'cover_i': 12539702,
                      },
                    ],
                  }),
                ));
                return;
              }
              if (host.contains('penguinrandomhouse.com')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data:
                      '<div class="book"><div class="title">Dune</div><img class="responsive_img" src="https://images.example/dune.jpg" /></div>',
                ));
                return;
              }
              handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 500,
                data: 'unavailable',
              ));
            },
          ),
        );

      final books = await fetchTrendingForLanguage('zh', dio: fakeDio);
      final titles = books.map((b) => b.title).toList();
      expect(titles, containsAll(['Atomic Habits', 'Dune']));
    });

    test('persists last-good trending cache and serves it when all sources fail',
        () async {
      final memStore = MemoryPreferenceStore();
      final okDio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.uri.host.contains('weread.qq.com')) {
                handler.resolve(Response<dynamic>(
                  requestOptions: options,
                  statusCode: 200,
                  data: jsonEncode({
                    'books': [
                      {
                        'bookInfo': {
                          'title': '长安的荔枝',
                          'author': '马伯庸',
                          'cover': 'https://cdn.weread.qq.com/lychee.jpg',
                        },
                      },
                    ],
                  }),
                ));
                return;
              }
              handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 500,
                data: 'unavailable',
              ));
            },
          ),
        );

      final fresh = await fetchTrendingForLanguage(
        'zh',
        dio: okDio,
        cacheStore: memStore,
      );
      expect(fresh.map((b) => b.title), ['长安的荔枝']);

      final failDio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              handler.resolve(Response<dynamic>(
                requestOptions: options,
                statusCode: 500,
                data: 'offline',
              ));
            },
          ),
        );

      final cached = await fetchTrendingForLanguage(
        'zh',
        dio: failDio,
        cacheStore: memStore,
      );
      expect(cached.map((b) => b.title), ['长安的荔枝']);
      expect(cached.single.author, '马伯庸');
      expect(cached.single.thumbnail, 'https://cdn.weread.qq.com/lychee.jpg');
    });
  });

  group('Z-Library detail diagnostics & proxy-region hints', () {
    test('classifies HTTP 451 geo-block with blockedUrl and body', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        req.response
          ..statusCode = 451
          ..write('Unavailable For Legal Reasons in your region');
        await req.response.close();
      });

      final provider =
          ZlibraryProvider(mirrors: ['http://127.0.0.1:${server.port}']);
      final res = await provider.fetchBookInfoWithDiagnostics(
        'http://127.0.0.1:${server.port}/book/123/test.html',
      );
      expect(res.data, isNull);
      expect(res.error?.type, NetworkErrorType.forbidden);
      expect(
        res.error?.blockedUrl,
        'http://127.0.0.1:${server.port}/book/123/test.html',
      );
      expect(res.error?.rawResponseBody, contains('Unavailable For Legal Reasons'));
    });

    test('classifies HTTP 517 DiamWall and 403 CF challenge as cloudflareBlock',
        () async {
      final prevOverride = WebviewChallengeSolver.overrideIsMobile;
      WebviewChallengeSolver.overrideIsMobile = false;
      addTearDown(() => WebviewChallengeSolver.overrideIsMobile = prevOverride);

      final server517 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final server403 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server517.close);
      addTearDown(server403.close);
      server517.listen((req) async {
        req.response
          ..statusCode = 517
          ..write('<title>Access Denied | DiamWall</title>');
        await req.response.close();
      });
      server403.listen((req) async {
        req.response
          ..statusCode = 403
          ..headers.set('cf-mitigated', 'challenge')
          ..write('<title>Just a moment...</title>');
        await req.response.close();
      });

      final res517 = await ZlibraryProvider(
        mirrors: ['http://127.0.0.1:${server517.port}'],
      ).fetchBookInfoWithDiagnostics(
        'http://127.0.0.1:${server517.port}/book/1/a.html',
      );
      expect(res517.error?.type, NetworkErrorType.cloudflareBlock);
      expect(res517.error?.blockedUrl, contains('/book/1/a.html'));
      expect(res517.error?.rawResponseBody, contains('DiamWall'));

      final res403 = await ZlibraryProvider(
        mirrors: ['http://127.0.0.1:${server403.port}'],
      ).fetchBookInfoWithDiagnostics(
        'http://127.0.0.1:${server403.port}/book/2/b.html',
      );
      expect(res403.error?.type, NetworkErrorType.cloudflareBlock);
      expect(res403.error?.blockedUrl, contains('/book/2/b.html'));
    });

    test('classifies HTTP 200 non-book interstitial as cloudflareBlock',
        () async {
      final prevOverride = WebviewChallengeSolver.overrideIsMobile;
      WebviewChallengeSolver.overrideIsMobile = false;
      addTearDown(() => WebviewChallengeSolver.overrideIsMobile = prevOverride);

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write('<html><body>Unrecognized anti-bot gate</body></html>');
        await req.response.close();
      });

      final res = await ZlibraryProvider(
        mirrors: ['http://127.0.0.1:${server.port}'],
      ).fetchBookInfoWithDiagnostics(
        'http://127.0.0.1:${server.port}/book/3/c.html',
      );
      expect(res.data, isNull);
      expect(res.error?.type, NetworkErrorType.cloudflareBlock);
      expect(res.error?.rawResponseBody, contains('anti-bot gate'));
    });

    testWidgets(
        'CustomErrorWidget displays factual diagnostics without hardcoded countries',
        (tester) async {
      final err = NetworkError(
        type: NetworkErrorType.cloudflareBlock,
        userMessage: 'Blocked',
        solution: 'Switch node',
        technicalDetails: 'Z-Library HTTP 517 | WebView verification did not complete',
        blockedUrl: 'https://z-lib.gd/book/123/test.html',
        rawResponseBody: '<html>Access Denied</html>',
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CustomErrorWidget(
              error: err,
              stackTrace: StackTrace.empty,
              onRefresh: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('美国节点'), findsNothing);
      expect(find.textContaining('新加坡'), findsNothing);
      expect(find.textContaining('人机验证'), findsWidgets);
      expect(find.textContaining('Z-Library HTTP 517'), findsOneWidget);
      expect(find.text('在浏览器中验证'), findsOneWidget);
      expect(find.text('查看拦截页面详情'), findsOneWidget);
    });

    test(
        'fetchBookInfoWithDiagnostics hands off 403/517 to visibleSolverFallback without HTTP timeout killing it',
        () async {
      final prevOverride = WebviewChallengeSolver.overrideIsMobile;
      final prevGui = WebviewChallengeSolver.guiEnabled;
      final prevFallback = WebviewChallengeSolver.visibleSolverFallback;
      addTearDown(() {
        WebviewChallengeSolver.overrideIsMobile = prevOverride;
        WebviewChallengeSolver.guiEnabled = prevGui;
        WebviewChallengeSolver.visibleSolverFallback = prevFallback;
        ChallengeHtmlCache.clear();
      });

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        req.response
          ..statusCode = 403
          ..headers.set('cf-mitigated', 'challenge')
          ..write('<title>Just a moment...</title>');
        await req.response.close();
      });

      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.guiEnabled = false;
      WebviewChallengeSolver.visibleSolverFallback = (url) async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final padding = '<!-- ${'x' * 1100} -->';
        return '''
<html><body>
  $padding
  <h1 itemprop="name">Dune</h1>
  <a class="color1" href="/author/Frank">Frank Herbert</a>
  <div id="bookDescriptionBox">Desert planet classic.</div>
  <a class="addDownloadedBook" href="/dl/999">Download</a>
</body></html>
''';
      };

      final res = await ZlibraryProvider(
        mirrors: ['http://127.0.0.1:${server.port}'],
      ).fetchBookInfoWithDiagnostics(
        'http://127.0.0.1:${server.port}/book/99/dune.html',
        timeout: const Duration(milliseconds: 100),
      );
      expect(res.data, isNotNull);
      expect(res.error, isNull);
      expect(res.data!.title, 'Dune');
    });

    test(
        'fetchBookInfoWithDiagnostics follows cross-origin 302 and strips account credentials on untrusted hosts',
        () async {
      final redirServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final untrustedDest =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(redirServer.close);
      addTearDown(untrustedDest.close);

      String? receivedCookieOnRedir;
      String? receivedCookieOnDest;
      String? receivedUserIdOnDest;
      String? receivedUserKeyOnDest;

      redirServer.listen((req) async {
        receivedCookieOnRedir = req.headers.value('cookie');
        req.response.statusCode = 302;
        req.response.headers.set(
          'location',
          'http://127.0.0.1:${untrustedDest.port}/book/42/redirected.html',
        );
        await req.response.close();
      });

      untrustedDest.listen((req) async {
        receivedCookieOnDest = req.headers.value('cookie');
        receivedUserIdOnDest = req.headers.value('remix-userid');
        receivedUserKeyOnDest = req.headers.value('remix-userkey');
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write('''
<html><body>
  <h1 itemprop="name">Redirected Book</h1>
  <a class="color1" href="/author/Tester">Tester</a>
  <div id="bookDescriptionBox">Loaded across 302.</div>
  <a class="addDownloadedBook" href="/dl/42">Download</a>
</body></html>
''');
        await req.response.close();
      });

      final provider = ZlibraryProvider(
        // Even when the destination is also in the mirror catalogue, cross-origin
        // redirects must strip account credentials so a compromised mirror cannot
        // harvest cookies/headers from another host.
        mirrors: [
          'http://127.0.0.1:${redirServer.port}',
          'http://127.0.0.1:${untrustedDest.port}',
        ],
        credentialsProvider: () async => ZlibraryCredentials(
          userId: '12345',
          userKey: 'secret-key',
          savedAt: DateTime(2026, 1, 1),
        ),
      );

      final res = await provider.fetchBookInfoWithDiagnostics(
        'http://127.0.0.1:${redirServer.port}/book/42/origin.html',
      );
      expect(res.error, isNull);
      expect(res.data, isNotNull);
      expect(res.data!.title, 'Redirected Book');
      expect(receivedCookieOnRedir, contains('remix_userid=12345'));
      expect(receivedCookieOnDest, isNull);
      expect(receivedUserIdOnDest, isNull);
      expect(receivedUserKeyOnDest, isNull);
    });

    test('isTrustedZlibRedirectHost rejects public-suffix & sibling subdomains',
        () {
      // Strict HTTPS www <-> apex is allowed on private domains.
      expect(
        ZlibraryProvider.isTrustedZlibRedirectHost(
          Uri.parse('https://z-lib.sk/book/1'),
          Uri.parse('https://www.z-lib.sk/book/1'),
        ),
        isTrue,
      );
      // Arbitrary sibling subdomains must NEVER share credentials.
      expect(
        ZlibraryProvider.isTrustedZlibRedirectHost(
          Uri.parse('https://a.pages.dev/book/1'),
          Uri.parse('https://b.pages.dev/book/1'),
        ),
        isFalse,
      );
      expect(
        ZlibraryProvider.isTrustedZlibRedirectHost(
          Uri.parse('https://a.workers.dev/book/1'),
          Uri.parse('https://b.workers.dev/book/1'),
        ),
        isFalse,
      );
      expect(
        ZlibraryProvider.isTrustedZlibRedirectHost(
          Uri.parse('https://a.github.io/book/1'),
          Uri.parse('https://b.github.io/book/1'),
        ),
        isFalse,
      );
      expect(
        ZlibraryProvider.isTrustedZlibRedirectHost(
          Uri.parse('https://pages.dev/book/1'),
          Uri.parse('https://www.pages.dev/book/1'),
        ),
        isFalse,
      );
      expect(
        ZlibraryProvider.isTrustedZlibRedirectHost(
          Uri.parse('https://sub1.z-lib.sk/book/1'),
          Uri.parse('https://sub2.z-lib.sk/book/1'),
        ),
        isFalse,
      );
    });
  });
}
