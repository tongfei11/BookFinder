import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/search_manager.dart';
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

    test('legacy welib and annasArchive preferences fall back safely',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'welib');
      final manager = SearchManager(database: db);
      expect(await manager.enabledProviders(),
          equals(SearchProviderId.values.toSet()));

      await db.savePreference('searchProviders', 'annasArchive');
      expect(await manager.enabledProviders(),
          equals(SearchProviderId.values.toSet()));

      await db.savePreference('searchProviders', 'libgen,welib,annasArchive');
      expect(await manager.enabledProviders(), equals({SearchProviderId.libgen}));

      await db.savePreference('searchProviders', '');
      expect(await manager.enabledProviders(), isEmpty);
    });
  });
}
