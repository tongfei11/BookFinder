// Run explicitly with: flutter test manual_test/live_providers_test.dart
// Contacts external services and may consume a real download quota.

// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter_test/flutter_test.dart';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/services/libgen_service.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/search_manager.dart';

const _ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/125.0 Safari/537.36';

/// Fetches [url] and returns (contentType, bytes) - a real transfer.
Future<(String, List<int>)> _download(String url, {String? cookie}) async {
  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(minutes: 2),
    headers: {
      HttpHeaders.userAgentHeader: _ua,
      if (cookie != null) 'Cookie': cookie
    },
    followRedirects: true,
    maxRedirects: 5,
  ));
  try {
    final response = await dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    return (
      response.headers.value(HttpHeaders.contentTypeHeader) ?? '',
      response.data ?? const <int>[],
    );
  } finally {
    dio.close();
  }
}

void main() {
  // No TestWidgetsFlutterBinding on purpose: it replaces dart:io's
  // HttpClient with a fake, which would defeat live-network tests.

  test('live catalogue returns absolute mirror URLs for every service',
      () async {
    final manager = InstanceManager();
    for (final service in MirrorService.values) {
      final views = await manager.instances(service, force: true);
      expect(views, isNotEmpty, reason: service.name);
      for (final view in views) {
        expect(Uri.tryParse(view.url)?.hasAuthority, isTrue, reason: view.url);
      }
      final enabled = await manager.enabledUrls(service);
      var lastRank = -1;
      for (final url in enabled) {
        final view = views.firstWhere((v) => v.effectiveUrl == url);
        expect(view.isDown, isFalse, reason: url);
        if (service != MirrorService.zlibrary) continue;
        expect(view.site.protection.rank, greaterThanOrEqualTo(lastRank));
        lastRank = view.site.protection.rank;
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  const md5Temple = '7373b39d1addaf236328975f9bbef7c4';
  group('bookInfo (live network - run manually)', () {
    test('fetches a real book from an enabled libgen mirror', () async {
      final mirrors = await InstanceManager().enabledUrls(MirrorService.libgen);
      if (mirrors.isEmpty) {
        markTestSkipped('SLUM lists no attemptable libgen mirror right now');
        return;
      }

      final book = await LibgenService()
          .bookInfo('${mirrors.first}/ads.php?md5=$md5Temple');
      if (book == null) {
        markTestSkipped('the test book is not on ${mirrors.first}');
        return;
      }

      expect(book.title, isNotEmpty);
      expect(book.author, isNotEmpty);
      expect(book.mirror, contains('/get.php?md5='));
    });
  });
  group('libgen end to end', () {
    test('search parses books or reports unavailable mirrors', () async {
      try {
        final books =
            await LibgenProvider().search(const SearchQuery(text: 'flutter'));
        for (final book in books) {
          expect(book.title, isNotEmpty);
          expect(book.link, startsWith('http'));
        }
      } catch (e) {
        expect(e.toString(), contains('unreachable'),
            reason: 'the only acceptable failure is "nothing answered"');
      }
    }, timeout: const Timeout(Duration(seconds: 90)));
  });

  group('z-library end to end', () {
    test('search clears DiamWall and parses real results', () async {
      final books =
          await ZlibraryProvider().search(const SearchQuery(text: 'flutter'));

      if (books.isEmpty) {
        // DiamWall now answers a 307 with a __diamwall cookie and then a
        // 517 "Access Denied" page for flagged networks. That is a
        // mirror-side block, not a parser failure; the provider must
        // report it instead of hanging or inventing results.
        markTestSkipped('Z-Library blocked this network (DiamWall 517)');
        return;
      }
      for (final book in books) {
        expect(book.title, isNotEmpty);
        expect(book.link, contains('/book/'));
        expect(book.md5, isNotEmpty);
      }
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('book page parses and the download resolves to real file bytes',
        () async {
      final provider = ZlibraryProvider();
      final books = await provider.search(const SearchQuery(text: 'flutter'));
      if (books.isEmpty) {
        markTestSkipped('Z-Library blocked this network (DiamWall 517)');
        return;
      }
      final book = books.first;

      final info = await provider.bookInfo(book.link);
      expect(info, isNotNull, reason: 'the book page must parse');
      expect(info!.title, isNotEmpty);
      expect(info.format, isNotEmpty);

      // Resolve the /dl/ hop to the signed CDN URL, then fetch it.
      final resolved = await provider.resolveBookDownload(book.link);
      if (resolved.url == null) {
        // Z-Library rate-limits anonymous downloads per IP and says so
        // on the page it serves instead ("Daily limit reached ... more
        // than 5 downloads from your IP"). That is legitimate mirror
        // behaviour; fabricating a "success" is not. The refusal is
        // reported so the reason is visible rather than silent.
        markTestSkipped('z-lib withheld the file URL: '
            '${resolved.refusal ?? "no reason given"}');
        return;
      }

      final (contentType, bytes) = await _download(resolved.url!);
      expect(bytes.length, greaterThan(20000),
          reason: 'must be a real book file, not an error page');
      expect(contentType.toLowerCase(), isNot(contains('text/html')));
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('combined manager search', () {
    test('all enabled providers run with per-provider failures contained',
        () async {
      final result =
          await SearchManager().search(const SearchQuery(text: 'flutter'));

      expect(result.books, isNotEmpty,
          reason: 'at least the Z-Library mirrors must return results');
      for (final book in result.books) {
        expect(book.source, isNotNull,
            reason: 'every result must be tagged with its catalog');
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
