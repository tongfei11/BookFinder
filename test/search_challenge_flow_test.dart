import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/services/book_detail_routing.dart';
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/slum_catalogue.dart';
import 'package:openlib/services/webview_challenge_solver.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakePathProvider extends PathProviderPlatform {
  Future<String> _dir(String name) async {
    final dir = Directory('/tmp/openlib_challenge_flow_test/$name');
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

class _FakeLibgenProvider implements SearchProvider {
  _FakeLibgenProvider(this.books);

  final List<BookData> books;

  @override
  SearchProviderId get id => SearchProviderId.libgen;

  @override
  String get displayName => 'Library Genesis';

  @override
  Future<List<BookData>> search(SearchQuery query) async => books;
}

class _FakeZlibChallengeProvider implements SearchProvider {
  _FakeZlibChallengeProvider({required this.blockedUrl});
  final String blockedUrl;

  @override
  SearchProviderId get id => SearchProviderId.zlibrary;

  @override
  String get displayName => 'Z-Library';

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    throw NetworkError(
      type: NetworkErrorType.cloudflareBlock,
      userMessage: 'Verification required',
      solution: 'Complete the challenge in the browser.',
      blockedUrl: blockedUrl,
    );
  }
}

void main() {
  setUpAll(() {
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      PathProviderPlatform.instance = _FakePathProvider();
    }
  });

  group('SearchManager streaming challenge statuses', () {
    test(
        'marks Cloudflare-gated Z-Library as challengeRequired in auto mode without visible popup',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'libgen,zlibrary');

      final prevGui = WebviewChallengeSolver.guiEnabled;
      final prevMobile = WebviewChallengeSolver.overrideIsMobile;
      final prevHeadless = WebviewChallengeSolver.headlessEnabled;
      final prevFallback = WebviewChallengeSolver.visibleSolverFallback;
      addTearDown(() {
        WebviewChallengeSolver.guiEnabled = prevGui;
        WebviewChallengeSolver.overrideIsMobile = prevMobile;
        WebviewChallengeSolver.headlessEnabled = prevHeadless;
        WebviewChallengeSolver.visibleSolverFallback = prevFallback;
      });

      var visibleCalls = 0;
      WebviewChallengeSolver.guiEnabled = false;
      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.headlessEnabled = false;
      WebviewChallengeSolver.visibleSolverFallback = (url) async {
        visibleCalls++;
        return null;
      };

      final manager = SearchManager(
        database: db,
        providers: [
          _FakeLibgenProvider([
            BookData(
              title: '活着',
              author: '余华',
              link: 'https://libgen.example/ads.php?md5=1234',
              md5: '1234',
            ),
          ]),
          _FakeZlibChallengeProvider(
            blockedUrl: 'https://z-lib.gd/s/%E4%BD%99%E5%8D%8E',
          ),
        ],
      );

      final updates =
          await manager.searchStream(const SearchQuery(text: '余华')).toList();
      final finalUpdate = updates.last;

      expect(visibleCalls, 0,
          reason: 'auto search must not pop blocking WebView prompts');
      expect(finalUpdate.isComplete, isTrue);
      expect(finalUpdate.books.map((b) => b.title), ['活着']);

      final zlibStatus = finalUpdate.providerStatuses['zlibrary'];
      expect(zlibStatus?.phase, ProviderSearchPhase.challengeRequired);
      expect(zlibStatus?.blockedUrl, 'https://z-lib.gd/s/%E4%BD%99%E5%8D%8E');
    });

    test('reports completed with 0 results when a provider finds no match',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'libgen');

      final manager = SearchManager(
        database: db,
        providers: [_FakeLibgenProvider(const [])],
      );
      final updates = await manager
          .searchStream(const SearchQuery(text: 'nonexistent'))
          .toList();

      final libgenStatus = updates.last.providerStatuses['libgen'];
      expect(libgenStatus?.phase, ProviderSearchPhase.completed);
      expect(libgenStatus?.resultCount, 0);
    });

    test('legacy annasArchive preference falls back safely while welib is valid',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'welib');
      final manager = SearchManager(database: db);
      expect(await manager.enabledProviders(), equals({SearchProviderId.welib}));

      await db.savePreference('searchProviders', 'annasArchive');
      expect(await manager.enabledProviders(),
          equals(SearchManager.defaultEnabledProviders));
      expect(
        SearchManager.defaultEnabledProviders.contains(SearchProviderId.welib),
        isFalse,
      );

      await db.savePreference('searchProviders', 'libgen,welib,annasArchive');
      expect(
        await manager.enabledProviders(),
        equals({SearchProviderId.libgen, SearchProviderId.welib}),
      );

      await db.savePreference('searchProviders', '');
      expect(await manager.enabledProviders(), isEmpty);
    });

    test('WelibProvider detects welib.gl 302 /verify_captcha as challengeRequired',
        () async {
      final prevOverride = WebviewChallengeSolver.overrideIsMobile;
      addTearDown(() {
        WebviewChallengeSolver.overrideIsMobile = prevOverride;
        ChallengeHtmlCache.clear();
      });
      WebviewChallengeSolver.overrideIsMobile = false;

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        req.response.statusCode = 302;
        req.response.headers.set('location', '/verify_captcha');
        await req.response.close();
      });

      final provider = WelibProvider(mirrors: ['http://127.0.0.1:${server.port}']);
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'welib');
      final manager = SearchManager(database: db, providers: [provider]);

      final updates = await manager
          .searchStream(const SearchQuery(text: '余华'))
          .toList();
      final status = updates.last.providerStatuses['welib'];
      expect(status?.phase, ProviderSearchPhase.challengeRequired);
      expect(status?.blockedUrl, contains('/search?q='));
    });

    test('WelibProvider parses cards, book page, download link and routes welib.gl',
        () async {
      final provider = WelibProvider(mirrors: const ['https://welib.gl']);
      const searchHtml = '''
<div class="book-card">
  <a href="/md5/0123456789abcdef0123456789abcdef"><h2>活着</h2></a>
  <a href="/search?q=余华">余华</a>
  <img data-src="https://welib.gl/cover.jpg" data-title="活着" data-author="余华" />
  <div class="overflow-x-auto whitespace-nowrap">
    <span>epub</span><span>· zh</span><span>· 1.2 MB</span>
  </div>
</div>
''';
      final books = provider.parseResults(searchHtml, 'https://welib.gl');
      expect(books, hasLength(1));
      expect(books.single.title, '活着');
      expect(books.single.author, '余华');
      expect(books.single.link,
          'https://welib.gl/md5/0123456789abcdef0123456789abcdef');

      const detailHtml = '''
<html><head>
  <title>活着 ( EPUB, 1.2 MB ) - WeLib</title>
  <meta property="og:image" content="https://welib.gl/cover.jpg" />
  <meta name="description" content="余华 Downloaded from z-lib.org" />
</head><body>
  <h1>活着</h1>
  <a href="/slow_download/0123456789abcdef0123456789abcdef/0/0">Download</a>
</body></html>
''';
      final detail = provider.parseBookPage(
        detailHtml,
        'https://welib.gl',
        'https://welib.gl/md5/0123456789abcdef0123456789abcdef',
      );
      expect(detail, isNotNull);
      expect(detail!.title, '活着');
      expect(detail.format, 'epub');
      expect(
        detail.mirror,
        'https://welib.gl/slow_download/0123456789abcdef0123456789abcdef/0/0',
      );

      expect(
        await routeBookDetail(
          'https://welib.gl/md5/0123456789abcdef0123456789abcdef',
        ),
        BookDetailRoute.welib,
      );
      expect(isWelibUrl('https://welib.gl/slow_download/abc/0/0'), isTrue);
      expect(
        WebviewChallengeSolver.isChallengePage(
          title: 'Verify you are human by completing the action below. - WeLib',
          bodySnippet: '',
        ),
        isTrue,
      );

      // Verify SlumCatalogue seeds welib.gl ahead of open-slum other.html.
      final slumServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(slumServer.close);
      slumServer.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(req.uri.path == '/other.html'
              ? '''
<div class="card" id="other.welib.org">
  <a class="card-title" href="https://welib.org">https://welib.org</a>
  <span class="status-badge protected">protected</span>
</div>
<div class="card" id="other.fmhy.net">
  <a class="card-title" href="https://fmhy.net">https://fmhy.net</a>
  <span class="status-badge up">up</span>
</div>
'''
              : '');
        await req.response.close();
      });
      final catalogue = SlumCatalogue(
        baseUrl: 'http://127.0.0.1:${slumServer.port}',
      );
      final welibSites = await catalogue.sites(MirrorService.welib);
      expect(welibSites.map((s) => s.host).toList(), ['welib.gl', 'welib.org']);
    });
  });
}
