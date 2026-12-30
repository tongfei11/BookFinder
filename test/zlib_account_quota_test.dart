// Unit & loopback HTTP server tests for M2 Z-Library credentials, header
// redaction, real quota parsing, CDN cookie isolation, and refusal classification.
// Intentionally pure Dart (no TestWidgetsFlutterBinding) so HttpClient/HttpServer
// makes real loopback TCP calls cleanly.

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/search_manager.dart';

class _RejectDelete extends MemorySecureStorageBackend {
  @override
  Future<bool> delete(String key) async => false;
}

void main() {
  test('logout reports credential removal failure', () async {
    final service = ZlibraryAccountService(
      credentialStore: SecureCredentialStore(backend: _RejectDelete()),
      quotaStore: MemoryPreferenceStore(),
    );
    await expectLater(service.logout(), throwsStateError);
  });

  test('SecureCredentialStore saves, loads, and clears credentials cleanly',
      () async {
    final backend = MemorySecureStorageBackend();
    final store = SecureCredentialStore(backend: backend);

    expect(await store.loadZlibraryCredentials(), isNull);

    final creds = ZlibraryCredentials(
      userId: '123456',
      userKey: 'key-xyz-999',
      email: 'reader@example.com',
      savedAt: DateTime.utc(2026, 5, 1),
    );
    expect(await store.saveZlibraryCredentials(creds), isTrue);

    final loaded = await store.loadZlibraryCredentials();
    expect(loaded, isNotNull);
    expect(loaded!.userId, '123456');
    expect(loaded.userKey, 'key-xyz-999');
    expect(loaded.email, 'reader@example.com');
    expect(loaded.mirrorHeaders['remix-userid'], '123456');
    expect(loaded.mirrorHeaders['remix-userkey'], 'key-xyz-999');
    expect(
      loaded.mirrorHeaders['Cookie'],
      'remix_userid=123456; remix_userkey=key-xyz-999',
    );

    await store.clearZlibraryCredentials();
    expect(await store.loadZlibraryCredentials(), isNull);
  });

  test('FileSecureStorageBackend persists credentials across store instances',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('bookfinder_cred_test_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final store1 = SecureCredentialStore(
      backend: FileSecureStorageBackend(directoryProvider: () async => tempDir),
    );
    expect(await store1.loadZlibraryCredentials(), isNull);

    final creds = ZlibraryCredentials(
      userId: '888001',
      userKey: 'secret-macos-key',
      email: 'mac@example.com',
      savedAt: DateTime.utc(2026, 12, 28),
    );
    expect(await store1.saveZlibraryCredentials(creds), isTrue);

    // Simulate app restart with a fresh backend pointing to the same directory.
    final store2 = SecureCredentialStore(
      backend: FileSecureStorageBackend(directoryProvider: () async => tempDir),
    );
    final loaded = await store2.loadZlibraryCredentials();
    expect(loaded, isNotNull);
    expect(loaded!.userId, '888001');
    expect(loaded.userKey, 'secret-macos-key');
    expect(loaded.email, 'mac@example.com');

    await store2.clearZlibraryCredentials();
    expect(await store2.loadZlibraryCredentials(), isNull);
  });

  test('FileSecureStorageBackend fails write when chmod fails and leaves no file',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('bookfinder_cred_chmod_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final backend = FileSecureStorageBackend(
      directoryProvider: () async => tempDir,
      restrictPermissions: (_) async => false,
    );

    expect(await backend.write('k1', 'secret'), isFalse);
    expect(await tempDir.list().toList(), isEmpty);
  });

  test('FileSecureStorageBackend serializes concurrent writes across keys',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('bookfinder_cred_conc_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final backend = FileSecureStorageBackend(
      directoryProvider: () async => tempDir,
    );

    final results = await Future.wait([
      backend.write('zlib', 'v1'),
      backend.write('proxy', 'v2'),
      backend.write('extra', 'v3'),
    ]);
    expect(results, everyElement(isTrue));
    expect(await backend.read('zlib'), 'v1');
    expect(await backend.read('proxy'), 'v2');
    expect(await backend.read('extra'), 'v3');
  });

  test(
      'FileSecureStorageBackend refuses to overwrite corrupt file and throws on strictReads',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('bookfinder_cred_corrupt_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final file = File('${tempDir.path}/credentials.json');
    await file.writeAsString('{corrupt-json');

    final lenient = FileSecureStorageBackend(
      directoryProvider: () async => tempDir,
    );
    expect(await lenient.read('zlib'), isNull);
    expect(await lenient.write('proxy', 'pw'), isFalse);
    expect(await lenient.delete('zlib'), isFalse);
    expect(await file.readAsString(), '{corrupt-json');

    final strict = FileSecureStorageBackend(
      directoryProvider: () async => tempDir,
      strictReads: true,
    );
    await expectLater(strict.read('proxy'), throwsFormatException);
  });

  test(
      'DesktopNativeSecureStorageBackend migrates legacy plaintext file and removes it',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('bookfinder_cred_migrate_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    final legacy = FileSecureStorageBackend(
      directoryProvider: () async => tempDir,
    );
    expect(await legacy.write('zlib_credentials_v1', 'legacy-secret'), isTrue);
    final legacyFile = File('${tempDir.path}/credentials.json');
    expect(await legacyFile.exists(), isTrue);

    final nativeVault = <String, String>{};
    final desktop = DesktopNativeSecureStorageBackend(
      legacyBackend: legacy,
      readOverride: (k) async => nativeVault[k],
      writeOverride: (k, v) async {
        nativeVault[k] = v;
        return true;
      },
      deleteOverride: (k) async {
        nativeVault.remove(k);
        return true;
      },
    );

    // First read migrates from legacy plaintext file to native vault and deletes legacy file.
    expect(await desktop.read('zlib_credentials_v1'), 'legacy-secret');
    expect(nativeVault['zlib_credentials_v1'], 'legacy-secret');
    expect(await legacyFile.exists(), isFalse);

    // Subsequent write/delete operate on native vault cleanly.
    expect(await desktop.write('network_proxy_password_v1', 'p@ss'), isTrue);
    expect(await desktop.read('network_proxy_password_v1'), 'p@ss');
    expect(await desktop.delete('network_proxy_password_v1'), isTrue);
    expect(await desktop.read('network_proxy_password_v1'), isNull);
  });

  test('DesktopNativeSecureStorageBackend rethrows on strictReads failure',
      () async {
    final strict = DesktopNativeSecureStorageBackend(
      strictReads: true,
      legacyBackend: MemorySecureStorageBackend(),
      readOverride: (_) async => throw StateError('keychain locked'),
    );
    await expectLater(strict.read('network_proxy_password_v1'), throwsStateError);
  });

  test('AppLogger.redactHeaders masks cookies and remix auth headers', () {
    final redacted = AppLogger.redactHeaders({
      'Cookie': 'remix_userid=42; remix_userkey=secret',
      'remix-userkey': 'secret',
      'REMIX_USERID': '42',
      'Authorization': 'Bearer tok',
      'User-Agent': 'BookFinder/1.0',
      'Referer': 'https://example.com',
    });

    expect(redacted['Cookie'], '[REDACTED]');
    expect(redacted['remix-userkey'], '[REDACTED]');
    expect(redacted['REMIX_USERID'], '[REDACTED]');
    expect(redacted['Authorization'], '[REDACTED]');
    expect(redacted['User-Agent'], 'BookFinder/1.0');
    expect(redacted['Referer'], 'https://example.com');
  });

  group('ZlibraryAccountService quota & session rules', () {
    late HttpServer server;
    late String origin;
    late String profileMode;
    late int loginStatus;
    late List<Map<String, String>> capturedHeaders;

    setUp(() async {
      loginStatus = 200;
      profileMode = 'ok';
      capturedHeaders = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      origin = 'http://127.0.0.1:${server.port}';
      server.listen((req) async {
        final hdrs = <String, String>{};
        req.headers.forEach((name, values) {
          hdrs[name.toLowerCase()] = values.join('; ');
        });
        capturedHeaders.add(hdrs);

        if (req.uri.path == '/eapi/user/login') {
          await utf8.decoder.bind(req).join();
          if (loginStatus != 200) {
            req.response.statusCode = loginStatus;
            req.response.write(loginStatus == 401
                ? '{"success":0,"error":"Invalid password"}'
                : 'Service unavailable');
            await req.response.close();
            return;
          }
          req.response.statusCode = 200;
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'success': 1,
            'user': {
              'id': 7001,
              'email': 'ebook@example.com',
              'remix_userkey': 'secret-login-key',
            },
          }));
        } else if (req.uri.path == '/eapi/user/profile') {
          req.response.statusCode = profileMode == '500' ? 500 : 200;
          req.response.headers.contentType = ContentType.json;
          if (profileMode == 'mismatch') {
            req.response.write(jsonEncode({
              'success': 1,
              'user': {
                'id': 9999,
                'downloads_today': 1,
                'downloads_limit': 50,
                'isPremium': 1,
              },
            }));
          } else if (profileMode == 'ok') {
            req.response.write(jsonEncode({
              'success': 1,
              'user': {
                'id': 7001,
                'downloads_today': 3,
                'downloads_limit': 10,
                'isPremium': 0,
              },
            }));
          } else {
            req.response.write('internal error');
          }
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('only server outages permit another mirror', () async {
      final service = ZlibraryAccountService(
        credentialStore: SecureCredentialStore(
          backend: MemorySecureStorageBackend(),
        ),
        quotaStore: MemoryPreferenceStore(),
        originResolver: () async => origin,
      );
      for (final status in [401, 429, 503]) {
        loginStatus = status;
        await expectLater(
          service.loginWithPassword(email: 'ebook@example.com', password: 'pw'),
          throwsA(isA<ZlibraryAuthException>().having(
              (error) => error.retryable, 'retryable', status == 503)),
        );
      }
    });

    test(
        'login, real quota parsing, stale fallback, account isolation, and day rollover',
        () async {
      var now = DateTime(2026, 6, 15, 10, 0);
      final service = ZlibraryAccountService(
        credentialStore: SecureCredentialStore(
          backend: MemorySecureStorageBackend(),
        ),
        quotaStore: MemoryPreferenceStore(),
        originResolver: () async => origin,
        clock: () => now,
      );

      final result = await service.loginWithPassword(
        email: 'ebook@example.com',
        password: 'pw',
      );
      expect(result.credentials.userId, '7001');
      expect(result.credentials.userKey, 'secret-login-key');
      expect(result.quota, isNotNull);
      expect(result.quota!.used, 3);
      expect(result.quota!.limit, 10);
      expect(result.quota!.remaining, 7);
      expect(result.quota!.isPremium, isFalse);
      expect(result.quota!.stale, isFalse);
      expect(result.quota!.isFromToday(now), isTrue);

      // Mismatched user.id payload is rejected; prior quota preserved as stale.
      profileMode = 'mismatch';
      final afterMismatch = await service.refreshQuota();
      expect(afterMismatch, isNotNull);
      expect(afterMismatch!.userId, '7001');
      expect(afterMismatch.limit, 10);
      expect(afterMismatch.stale, isTrue);

      // Server 500 keeps stale quota rather than discarding it.
      profileMode = '500';
      final afterError = await service.refreshQuota();
      expect(afterError, isNotNull);
      expect(afterError!.stale, isTrue);
      expect(afterError.remaining, 7);

      // Next local day marks the previous day's quota out of date.
      expect(afterError.isFromToday(DateTime(2026, 6, 16, 0, 5)), isFalse);
    });
  });

  test('ZlibraryProvider sends cookies to mirror ONLY and isolates CDN requests',
      () async {
    final mirrorHeadersSeen = <String, Map<String, String>>{};
    final cdnHeadersSeen = <Map<String, String>>[];

    final cdnServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final cdnOrigin = 'http://127.0.0.1:${cdnServer.port}';
    cdnServer.listen((req) async {
      final hdrs = <String, String>{};
      req.headers.forEach((name, values) {
        hdrs[name.toLowerCase()] = values.join('; ');
      });
      cdnHeadersSeen.add(hdrs);
      req.response.statusCode = 200;
      req.response.add([1, 2, 3, 4]);
      await req.response.close();
    });

    final mirrorServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final mirrorOrigin = 'http://127.0.0.1:${mirrorServer.port}';
    mirrorServer.listen((req) async {
      final hdrs = <String, String>{};
      req.headers.forEach((name, values) {
        hdrs[name.toLowerCase()] = values.join('; ');
      });
      mirrorHeadersSeen[req.uri.path] = hdrs;

      if (req.uri.path.startsWith('/s/')) {
        req.response.statusCode = 200;
        req.response.write('''
<html><body>
  <z-bookcard href="/book/42/sample.html" extension="EPUB" filesize="1.2 MB" year="2025">
    <div slot="title">Test Driven Book</div>
    <div slot="author">Ada Lovelace</div>
  </z-bookcard>
</body></html>
''');
      } else if (req.uri.path == '/book/42/sample.html') {
        req.response.statusCode = 200;
        req.response.write('''
<html><body>
  <h1 itemprop="name">Test Driven Book</h1>
  <a href="/dl/42/token-1">Download</a>
</body></html>
''');
      } else if (req.uri.path == '/dl/42/token-1') {
        req.response.statusCode = 302;
        req.response.headers.set('location', '$cdnOrigin/file.epub?sig=abc');
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });

    addTearDown(() async {
      await mirrorServer.close(force: true);
      await cdnServer.close(force: true);
    });

    final creds = ZlibraryCredentials(
      userId: '555',
      userKey: 'my-secret-token',
      savedAt: DateTime.utc(2026, 6, 15),
    );
    final provider = ZlibraryProvider(
      mirrors: [mirrorOrigin],
      credentialsProvider: () async => creds,
    );

    final books = await provider.search(const SearchQuery(text: 'Test Driven'));
    expect(books, hasLength(1));

    final resolved =
        await provider.resolveBookDownload('$mirrorOrigin/book/42/sample.html');
    expect(resolved.url, '$cdnOrigin/file.epub?sig=abc');
    expect(resolved.refusal, isNull);

    // Every mirror endpoint received account cookies.
    for (final path in ['/s/Test%20Driven', '/book/42/sample.html', '/dl/42/token-1']) {
      final h = mirrorHeadersSeen[path];
      expect(h, isNotNull, reason: 'missing request to $path');
      expect(h!['cookie'], contains('remix_userkey=my-secret-token'));
      expect(h['remix-userid'], '555');
    }

    // Download against the resolved signed CDN URL carries NO account cookies.
    final plainCdnClient = Dio();
    await plainCdnClient.get<List<int>>(
      resolved.url!,
      options: Options(responseType: ResponseType.bytes),
    );
    expect(cdnHeadersSeen, hasLength(1));
    expect(cdnHeadersSeen.single.containsKey('cookie'), isFalse);
    expect(cdnHeadersSeen.single.containsKey('remix-userid'), isFalse);
    expect(cdnHeadersSeen.single.containsKey('remix-userkey'), isFalse);
    expect(cdnHeadersSeen.single.containsKey('authorization'), isFalse);
  });

  test('classifyZlibraryRefusal covers all documented refusal reasons', () {
    expect(
      classifyZlibraryRefusal('Daily limit reached: 5 downloads from your IP'),
      ZlibraryRefusalKind.dailyLimit,
    );
    expect(
      classifyZlibraryRefusal('Please sign in or registration required'),
      ZlibraryRefusalKind.loginRequired,
    );
    expect(
      classifyZlibraryRefusal('Blocked', statusCode: 517),
      ZlibraryRefusalKind.firewallBlocked517,
    );
    expect(
      classifyZlibraryRefusal('Slow down', statusCode: 429),
      ZlibraryRefusalKind.rateLimited429,
    );
    expect(classifyZlibraryRefusal(null), ZlibraryRefusalKind.noLink);
  });
}
