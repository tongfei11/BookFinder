// Book-detail routing: which provider serves a book URL.

// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/services/book_detail_routing.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/slum_catalogue.dart';

String _slumPage(List<String> origins) {
  final cards = StringBuffer();
  for (var i = 0; i < origins.length; i++) {
    final origin = origins[i];
    cards.write('''
<div class="card" id="x.m$i">
  <div class="card-header">
    <a href="$origin" class="card-title">${Uri.parse(origin).host}</a>
    <span class="status-badge up">UP</span>
  </div>
  <div>Latency: <span>120ms</span></div>
</div>
''');
  }
  return '<!doctype html><html><body>$cards</body></html>';
}

void main() {
  group('routeBookDetail (catalogue-driven)', () {
    late HttpServer catalogue;

    Future<void> serveCatalogue() async {
      catalogue = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      catalogue.listen((request) async {
        final body = switch (request.uri.path) {
          '/zlibrary.html' =>
            _slumPage(['https://go-to-library.sk', 'https://library-access.sk']),
          '/libgen.html' => _slumPage(['https://libgen.la']),
          _ => '<!doctype html><html><body></body></html>',
        };
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.html
          ..write(body);
        await request.response.close();
      });
    }

    InstanceManager managerFor(HttpServer slum) => InstanceManager.forTest(
          catalogue: SlumCatalogue(
            store: MemoryPreferenceStore(),
            baseUrl: 'http://127.0.0.1:${slum.port}',
          ),
          store: MemoryPreferenceStore(),
        );

    setUp(serveCatalogue);
    tearDown(() async => catalogue.close());

    const md5 = '00f8a97a0e03ac203235b306e249aa76';

    test('a SLUM-listed Z-Library mirror routes to Z-Library', () async {
      expect(
        await routeBookDetail(
            'https://go-to-library.sk/book/abc123/a-title.html',
            manager: managerFor(catalogue)),
        BookDetailRoute.zlibrary,
      );
      expect(
        await routeBookDetail(
            'https://library-access.sk/book/xyz789/another.html',
            manager: managerFor(catalogue)),
        BookDetailRoute.zlibrary,
      );
    });

    test('a libgen ads page routes to libgen', () async {
      expect(
        await routeBookDetail('https://libgen.la/ads.php?md5=$md5',
            manager: managerFor(catalogue)),
        BookDetailRoute.libgen,
      );
    });

    test('haodoo and kgbook route to direct Chinese providers', () async {
      expect(
        await routeBookDetail('https://www.haodoo.net/?M=book&P=123',
            manager: managerFor(catalogue)),
        BookDetailRoute.haodoo,
      );
      expect(
        await routeBookDetail('https://kgbook.com/novel/123.html',
            manager: managerFor(catalogue)),
        BookDetailRoute.kgbook,
      );
    });

    test('without a catalogue, known shapes route and unknown returns null',
        () async {
      final dead = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = dead.port;
      await dead.close();
      final offline = InstanceManager.forTest(
        catalogue: SlumCatalogue(
          store: MemoryPreferenceStore(),
          baseUrl: 'http://127.0.0.1:$port',
        ),
        store: MemoryPreferenceStore(),
      );

      expect(
        await routeBookDetail('https://unknown-zlib.example/book/1/x.html',
            manager: offline),
        BookDetailRoute.zlibrary,
      );
      expect(
        await routeBookDetail('https://unknown-host.example/md5/$md5',
            manager: offline),
        isNull,
      );
    });
  });
}
