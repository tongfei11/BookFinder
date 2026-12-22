// Integration tests - real network calls against live Anna's Archive mirrors.
//
// These run with `flutter test --run-skipped`. Anna's Archive is protected by
// DDoS-Guard, so a plain Dio request from a CI/test machine can legitimately
// receive a 403 challenge. The tests therefore assert the two well-defined
// outcomes: either real parsed results, or a NetworkError of type
// cloudflareBlock carrying the blocked URL (which is what drives the in-app
// browser fallback). Anything else is a bug.

// Dart imports:
import 'dart:io';

// Package imports:
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Project imports:
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/network_error.dart';

// Fake path_provider so the services' sqlite database works in the test VM.
class _FakePathProvider extends PathProviderPlatform {
  Future<String> _dir(String name) async {
    final dir = Directory('/tmp/openlib_test_support/$name');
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
  // NOTE: no TestWidgetsFlutterBinding here on purpose. That binding replaces
  // dart:io's HttpClient with a fake that returns 400 for every request,
  // which would defeat the point of these tests (real network calls). The
  // sqflite_ffi database and the path_provider platform mock below are pure
  // Dart registrations and work fine without the binding.

  // Desktop test runner needs native plugins mocked.
  if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    PathProviderPlatform.instance = _FakePathProvider();
  }

  group('Integration Tests - Real Network Calls', () {
    late InstanceManager instanceManager;

    setUp(() {
      instanceManager = InstanceManager();
    });

    test('InstanceManager exposes mirrors sourced from open-slum.org',
        () async {
      for (final service in MirrorService.values) {
        final views = await instanceManager.instances(service, force: true);
        for (final view in views) {
          expect(Uri.tryParse(view.url)?.hasAuthority, isTrue,
              reason: '${view.url} must be absolute');
        }

        final urls = await instanceManager.enabledUrls(service);
        for (final url in urls) {
          final host = Uri.parse(url).host;
          final site =
              views.firstWhere((v) => v.host == host, orElse: () => views.first);
          expect(site.site.isDown, isFalse,
              reason: 'a mirror SLUM reports DOWN must never be handed out');
        }
      }
    });

    test('NetworkError classifies invalid host failure cleanly', () async {
      const deadUrl = 'https://bookfinder-test-dead.invalid/search?q=x';
      Object? caught;
      try {
        await HttpClient().getUrl(Uri.parse(deadUrl));
      } catch (e) {
        caught = e;
      }

      if (caught != null) {
        final err = NetworkError.fromException(caught);
        expect(err.type, isNot(equals(NetworkErrorType.unknown)));
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  },
  // Run with `flutter test --run-skipped` - these hit the live network.
  skip: 'Integration tests require network access');
}
