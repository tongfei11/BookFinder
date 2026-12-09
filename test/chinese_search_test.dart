// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter_test/flutter_test.dart';

// Package imports:
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Project imports:
import 'package:openlib/bookfinder/mirrors/mirror_circuit_breaker.dart';
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';
import 'package:openlib/core/annas_archive.dart';
import 'package:openlib/core/book_language.dart';
import 'package:openlib/core/slum.dart';
import 'package:openlib/services/annas_archieve.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/search_manager.dart';

class _TestPathProvider extends PathProviderPlatform {
  Future<String> _dir(String name) async {
    final dir = Directory('/tmp/openlib_cn_search_test/$name');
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

class _ScriptAwareProvider implements SearchProvider {
  _ScriptAwareProvider(this.idName, this.byQuery);

  final String idName;
  final Map<String, List<BookData>> byQuery;
  final List<String> seenQueries = [];

  @override
  SearchProviderId get id =>
      SearchProviderId.values.firstWhere((v) => v.name == idName);

  @override
  String get displayName => idName;

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    seenQueries.add(query.text);
    return byQuery[query.text] ?? const [];
  }
}

void main() {
  // Pure HttpServer tests: do not initialize TestWidgetsFlutterBinding.
  setUpAll(() {
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      PathProviderPlatform.instance = _TestPathProvider();
    }
  });

  setUp(() {
    MirrorCircuitBreaker.instance.resetAll();
  });

  group('Chinese language & UTF-8 query encoding', () {
    test('bookLanguageNames pins Chinese first', () {
      expect(bookLanguageNames.keys.first, 'zh');
      expect(bookLanguageNames['zh'], 'Chinese');
    });

    test('ArchiveParsing.buildSearchUrl percent-encodes CJK and special chars', () {
      final url = ArchiveParsing.buildSearchUrl(
        baseUrl: 'https://annas.example',
        query: '三体 & C++',
        author: '刘慈欣',
      );
      expect(url, contains('%E4%B8%89%E4%BD%93'));
      expect(url, contains('%26'));
      expect(url, contains('C%2B%2B'));
      expect(url, contains('author:%22%E5%88%98%E6%85%88%E6%AC%A3%22'));
      expect(url.contains('三体'), isFalse);
    });

    test('LibgenProvider & ZlibraryProvider transmit UTF-8 CJK queries cleanly',
        () async {
      final libgenServer =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final zlibServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(libgenServer.close);
      addTearDown(zlibServer.close);

      String? libgenRawQuery;
      String? zlibRawPath;

      libgenServer.listen((req) async {
        libgenRawQuery = req.uri.toString();
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write('''
<html><body>
<table id="tablelibgen">
  <tr><th>ID</th></tr>
  <tr><td>1</td><td>作者</td><td><a href="/ads.php?md5=11111111111111111111111111111111">三体</a></td><td></td><td></td><td>2008</td><td></td><td>2</td><td>1 MB</td><td>epub</td></tr>
</table>
</body></html>
''');
        await req.response.close();
      });

      zlibServer.listen((req) async {
        zlibRawPath = req.uri.path;
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write('''
<html><body>
<z-bookcard href="/book/999" extension="epub" filesize="1.2 MB" language="chinese" year="2008">
  <div slot="title">三体</div>
  <div slot="author">刘慈欣</div>
</z-bookcard>
</body></html>
''');
        await req.response.close();
      });

      final libgen = LibgenProvider(
        mirrors: ['http://127.0.0.1:${libgenServer.port}'],
      );
      final zlib = ZlibraryProvider(
        mirrors: ['http://127.0.0.1:${zlibServer.port}'],
      );

      final libgenResults = await libgen.search(const SearchQuery(text: '三体'));
      final zlibResults = await zlib.search(const SearchQuery(text: '三体'));

      expect(libgenRawQuery, contains('%E4%B8%89%E4%BD%93'));
      expect(zlibRawPath, contains('/s/%E4%B8%89%E4%BD%93'));
      expect(Uri.decodeComponent(zlibRawPath!), '/s/三体');
      expect(libgenResults.length, 1);
      expect(zlibResults.length, 1);
      expect(zlibResults.first.title, '三体');
    });
  });

  group('ChineseScriptConverter', () {
    test('converts Simplified <-> Traditional accurately and generates alternateQuery',
        () {
      expect(ChineseScriptConverter.toTraditional('三体'), '三體');
      expect(ChineseScriptConverter.toSimplified('紅樓夢'), '红楼梦');
      expect(ChineseScriptConverter.alternateQuery('三体'), '三體');
      expect(ChineseScriptConverter.alternateQuery('百年孤獨'), '百年孤独');
      expect(ChineseScriptConverter.alternateQuery('Clean Code'), isNull);
    });
  });

  group('Streaming S2T merge & HTTP 429 safeguard', () {
    test('merges Simplified + Traditional results when syncTraditionalSimplified is on',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'zlibrary');

      final zlib = _ScriptAwareProvider('zlibrary', {
        '三体': [
          BookData(title: '三体（简体版）', link: 'https://z/book/s', md5: ''),
        ],
        '三體': [
          BookData(title: '三體（繁體版）', link: 'https://z/book/t', md5: ''),
        ],
      });

      final manager = SearchManager(database: db, providers: [zlib]);
      final updates = await manager
          .searchStream(const SearchQuery(
            text: '三体',
            syncTraditionalSimplified: true,
          ))
          .toList();

      expect(updates.last.isComplete, isTrue);
      expect(updates.last.books.map((b) => b.title).toList(), [
        '三体（简体版）',
        '三體（繁體版）',
      ]);
      expect(zlib.seenQueries, ['三体', '三體']);
    });

    test('stops immediately on HTTP 429 without trying mirror 2 or S2T alternate query',
        () async {
      final db = MyLibraryDb.instance;
      await db.savePreference('searchProviders', 'zlibrary');

      final mirror1 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final mirror2 = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(mirror1.close);
      addTearDown(mirror2.close);

      var m1Hits = 0;
      var m2Hits = 0;

      mirror1.listen((req) async {
        m1Hits++;
        req.response.statusCode = 429;
        req.response.headers.set('Retry-After', '45');
        await req.response.close();
      });

      mirror2.listen((req) async {
        m2Hits++;
        req.response
          ..statusCode = 200
          ..write('<html></html>');
        await req.response.close();
      });

      final breaker = MirrorCircuitBreaker();
      final zlib = ZlibraryProvider(
        mirrors: [
          'http://127.0.0.1:${mirror1.port}',
          'http://127.0.0.1:${mirror2.port}',
        ],
        circuitBreaker: breaker,
      );

      final manager = SearchManager(
        database: db,
        providers: [zlib],
        circuitBreaker: breaker,
      );

      final updates = await manager
          .searchStream(const SearchQuery(
            text: '三体',
            syncTraditionalSimplified: true,
          ))
          .toList();

      expect(m1Hits, 1);
      expect(m2Hits, 0, reason: 'HTTP 429 must never hammer subsequent mirrors');
      final status = updates.last.providerStatuses['zlibrary'];
      expect(status?.phase, ProviderSearchPhase.rateLimited);
      expect(status?.retryAfter?.inSeconds, inInclusiveRange(43, 45));
      expect(breaker.isProviderRateLimited(MirrorService.zlibrary), isTrue);
    });
  });
}
