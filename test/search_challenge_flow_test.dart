import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/services/annas_archieve.dart';
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/preference_store.dart';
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

String _slumPage(List<({String url, String status, String? vendor})> mirrors) {
  final cards = StringBuffer();
  for (var i = 0; i < mirrors.length; i++) {
    final mirror = mirrors[i];
    final host = Uri.parse(mirror.url).host;
    cards.write('''
<div class="card" id="m$i">
  <div class="card-header">
    <div class="domain-info">
      <a href="${mirror.url}" class="card-title">$host</a>
    </div>
    <span class="status-badge ${mirror.status}">${mirror.status.toUpperCase()}</span>
  </div>
''');
    if (mirror.vendor != null) {
      cards.write('''
  <div>
    <strong>Protected Site</strong>
    <span>${mirror.vendor}</span>
  </div>
''');
    }
    cards.write('</div>\n');
  }
  return '<!doctype html><html><body>$cards</body></html>';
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
    ChallengeHtmlCache.clear();
  });

  group('Anna\'s Archive challenge preservation & host filtering', () {
    test('skips software.annas-archive.* utility hosts immediately', () async {
      final slum = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(slum.close);
      slum.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(_slumPage([
            (
              url: 'https://software.annas-archive.gl',
              status: 'up',
              vendor: null,
            ),
          ]));
        await req.response.close();
      });

      final manager = InstanceManager.forTest(
        catalogue: SlumCatalogue(
          store: MemoryPreferenceStore(),
          baseUrl: 'http://127.0.0.1:${slum.port}',
        ),
        store: MemoryPreferenceStore(),
      );

      final api = AnnasArchieve(
        dio: Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 2),
          receiveTimeout: const Duration(seconds: 2),
        )),
        instanceManager: manager,
      );

      await expectLater(
        api.searchBooks(searchQuery: '余华'),
        throwsA(isA<NetworkError>().having(
          (e) => e.technicalDetails ?? e.userMessage,
          'message',
          anything,
        )),
      );
    });

    test(
        'preserves earlier cloudflareBlock error when a later mirror serves non-Anna HTML',
        () async {
      final ddgHtml =
          File('test/fixtures/ddosguard_interstitial.html').readAsStringSync();
      final searchFixture =
          File('test/fixtures/search_results_sample.html').readAsStringSync();
      const gitlabHtml = '<!doctype html><html><head><title>Search · GitLab'
          '</title></head><body>GitLab</body></html>';

      final ddgServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final junkServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final slumServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(ddgServer.close);
      addTearDown(junkServer.close);
      addTearDown(slumServer.close);

      ddgServer.listen((req) async {
        req.response
          ..statusCode = 403
          ..headers.contentType = ContentType.html
          ..write(ddgHtml);
        await req.response.close();
      });
      junkServer.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(gitlabHtml);
        await req.response.close();
      });
      slumServer.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(_slumPage([
            // Placed first with same protection tier as ddgServer below so
            // software.* must be filtered out and ddgServer hit first.
            (
              url: 'https://software.annas-archive.gl',
              status: 'up',
              vendor: null,
            ),
            (
              url: 'http://127.0.0.1:${ddgServer.port}',
              status: 'up',
              vendor: null,
            ),
            (
              url: 'http://127.0.0.1:${junkServer.port}',
              status: 'protected',
              vendor: 'DDoS-Guard',
            ),
          ]));
        await req.response.close();
      });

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

      final solverUrls = <String>[];
      WebviewChallengeSolver.guiEnabled = false;
      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.headlessEnabled = false;
      WebviewChallengeSolver.visibleSolverFallback = (url) async {
        solverUrls.add(url);
        return searchFixture;
      };

      final manager = InstanceManager.forTest(
        catalogue: SlumCatalogue(
          store: MemoryPreferenceStore(),
          baseUrl: 'http://127.0.0.1:${slumServer.port}',
        ),
        store: MemoryPreferenceStore(),
      );
      final api = AnnasArchieve(
        dio: Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
        )),
        instanceManager: manager,
      );

      final books = await api.searchBooks(
        searchQuery: 'harry potter',
        allowVisibleFallback: true,
      );
      expect(books, isNotEmpty);
      expect(solverUrls, hasLength(1));
      expect(solverUrls.single, contains('127.0.0.1:${ddgServer.port}'));

      // With allowVisibleFallback: false and clean cache, it must preserve
      // cloudflareBlock + blockedUrl rather than losing it to the trailing GitLab mirror.
      ChallengeHtmlCache.clear();
      await expectLater(
        api.searchBooks(
          searchQuery: 'harry potter',
          allowVisibleFallback: false,
        ),
        throwsA(isA<NetworkError>()
            .having((e) => e.type, 'type', NetworkErrorType.cloudflareBlock)
            .having((e) => e.blockedUrl, 'blockedUrl',
                contains('127.0.0.1:${ddgServer.port}'))),
      );
    });
  });

  group('WebviewChallengeSolver gating and serialization', () {
    test('respects allowVisibleFallback and serializes concurrent calls',
        () async {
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

      var activeCount = 0;
      var maxConcurrent = 0;
      var callCount = 0;
      final usableHtml = '<html><body>${'book ' * 300}</body></html>';

      WebviewChallengeSolver.guiEnabled = false;
      WebviewChallengeSolver.overrideIsMobile = true;
      WebviewChallengeSolver.headlessEnabled = false;
      WebviewChallengeSolver.visibleSolverFallback = (url) async {
        callCount++;
        activeCount++;
        if (activeCount > maxConcurrent) maxConcurrent = activeCount;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        activeCount--;
        return usableHtml;
      };

      final skipped = await WebviewChallengeSolver.fetchHtmlAfterChallenge(
        'https://example.org/no-popup',
        allowVisibleFallback: false,
      );
      expect(skipped, isNull);
      expect(callCount, 0);

      final results = await Future.wait([
        WebviewChallengeSolver.fetchHtmlAfterChallenge('https://example.org/a'),
        WebviewChallengeSolver.fetchHtmlAfterChallenge('https://example.org/b'),
      ]);
      expect(results, [usableHtml, usableHtml]);
      expect(callCount, 2);
      expect(maxConcurrent, 1);
    });
  });

  group('SearchManager streaming challenge statuses', () {
    test(
        'marks DDoS/Cloudflare-gated providers as challengeRequired in auto mode without visible popup',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'libgen,zlibrary,annasArchive');

      final ddgHtml =
          File('test/fixtures/ddosguard_interstitial.html').readAsStringSync();
      final cfHtml =
          File('test/fixtures/cloudflare_interstitial.html').readAsStringSync();

      final aaServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final zlibServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final slumServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(aaServer.close);
      addTearDown(zlibServer.close);
      addTearDown(slumServer.close);

      aaServer.listen((req) async {
        req.response
          ..statusCode = 403
          ..headers.contentType = ContentType.html
          ..write(ddgHtml);
        await req.response.close();
      });
      zlibServer.listen((req) async {
        req.response
          ..statusCode = 403
          ..headers.set('cf-mitigated', 'challenge')
          ..headers.contentType = ContentType.html
          ..write(cfHtml);
        await req.response.close();
      });
      slumServer.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write(_slumPage([
            (
              url: 'http://127.0.0.1:${aaServer.port}',
              status: 'protected',
              vendor: 'DDoS-Guard',
            ),
          ]));
        await req.response.close();
      });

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

      final instanceManager = InstanceManager.forTest(
        catalogue: SlumCatalogue(
          store: MemoryPreferenceStore(),
          baseUrl: 'http://127.0.0.1:${slumServer.port}',
        ),
        store: MemoryPreferenceStore(),
      );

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
            blockedUrl: 'http://127.0.0.1:${zlibServer.port}/s/%E4%BD%99%E5%8D%8E',
          ),
          AnnasArchiveProvider(
            api: AnnasArchieve(
              dio: Dio(BaseOptions(
                connectTimeout: const Duration(seconds: 3),
                receiveTimeout: const Duration(seconds: 3),
              )),
              instanceManager: instanceManager,
            ),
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
      expect(zlibStatus?.blockedUrl,
          contains('127.0.0.1:${zlibServer.port}/s/'));

      final aaStatus = finalUpdate.providerStatuses['annasArchive'];
      expect(aaStatus?.phase, ProviderSearchPhase.challengeRequired);
      expect(
          aaStatus?.blockedUrl, contains('127.0.0.1:${aaServer.port}/search?'));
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

    test('legacy welib stored preference falls back safely without empty search',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'welib');
      final manager = SearchManager(database: db);
      final enabled = await manager.enabledProviders();
      expect(enabled, equals(SearchProviderId.values.toSet()));

      await db.savePreference('searchProviders', 'libgen,welib');
      final partial = await manager.enabledProviders();
      expect(partial, equals({SearchProviderId.libgen}));

      await db.savePreference('searchProviders', '');
      expect(await manager.enabledProviders(), isEmpty);
    });
  });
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
      userMessage: 'Cloudflare blocked',
      solution: 'Verify',
      technicalDetails: 'cf',
      blockedUrl: blockedUrl,
    );
  }
}
