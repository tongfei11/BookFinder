// Dart imports:
import 'dart:convert';
import 'dart:io';

// Package imports:
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/preference_store.dart';

void main() {
  group('NetworkConfig', () {
    test('formats proxy directive for HTTP and SOCKS5', () {
      const none = NetworkConfig();
      expect(none.hasProxy, isFalse);
      expect(none.findProxyDirective, 'DIRECT');

      const http = NetworkConfig(
        proxyType: NetworkProxyType.http,
        proxyHost: '127.0.0.1',
        proxyPort: 7890,
      );
      expect(http.hasProxy, isTrue);
      expect(http.findProxyDirective, 'PROXY 127.0.0.1:7890');

      const socks = NetworkConfig(
        proxyType: NetworkProxyType.socks5,
        proxyHost: '192.168.1.2',
        proxyPort: 1080,
      );
      expect(socks.hasProxy, isTrue);
      expect(socks.findProxyDirective, 'SOCKS5 192.168.1.2:1080');
    });

    test('serializes non-sensitive fields and omits proxyPassword from JSON',
        () {
      const original = NetworkConfig(
        preferIpv4: true,
        dohPreset: DohPreset.custom,
        customDohUrl: 'https://dns.example.com/dns-query',
        proxyType: NetworkProxyType.socks5,
        proxyHost: '127.0.0.1',
        proxyPort: 10808,
        proxyUsername: 'u',
        proxyPassword: 'p',
      );
      final json = original.toJson();
      expect(json.containsKey('proxyPassword'), isFalse);

      final roundTrip = NetworkConfig.fromJson(json, proxyPassword: 'p');
      expect(roundTrip, equals(original));
      expect(roundTrip.hasDoh, isTrue);
      expect(roundTrip.effectiveDohUrl, 'https://dns.example.com/dns-query');
    });

    test(
        'stores proxyPassword in SecureStorageBackend instead of PreferenceStore',
        () async {
      final store = MemoryPreferenceStore();
      final secureStore = MemorySecureStorageBackend();
      const next = NetworkConfig(
        preferIpv4: true,
        dohPreset: DohPreset.alidns,
        proxyType: NetworkProxyType.http,
        proxyHost: '127.0.0.1',
        proxyPort: 7890,
        proxyUsername: 'alice',
        proxyPassword: 'super-secret-password',
      );
      await NetworkConfigService.instance.save(
        next,
        store: store,
        secureStore: secureStore,
      );

      final rawPref = await store.read(NetworkConfigService.storageKey);
      expect(rawPref, isA<String>());
      expect(rawPref as String, isNot(contains('super-secret-password')));
      expect(rawPref, isNot(contains('proxyPassword')));
      expect(
        await secureStore.read(NetworkConfigService.proxyPasswordSecureKey),
        'super-secret-password',
      );

      final loaded = await NetworkConfigService.instance.load(
        store: store,
        secureStore: secureStore,
      );
      expect(loaded, equals(next));

      final dio = Dio();
      NetworkConfigService.instance.configureDio(dio);
      final adapterBefore = dio.httpClientAdapter;
      await NetworkConfigService.instance.save(
        const NetworkConfig(),
        store: store,
        secureStore: secureStore,
      );
      expect(identical(dio.httpClientAdapter, adapterBefore), isFalse);
      expect(
        await secureStore.read(NetworkConfigService.proxyPasswordSecureKey),
        isNull,
      );
    });

    test('migrates legacy plaintext proxyPassword out of PreferenceStore',
        () async {
      final store = MemoryPreferenceStore();
      final secureStore = MemorySecureStorageBackend();
      await store.write(
        NetworkConfigService.storageKey,
        jsonEncode({
          'preferIpv4': false,
          'dohPreset': 'off',
          'customDohUrl': '',
          'proxyType': 'http',
          'proxyHost': '10.0.0.2',
          'proxyPort': 8080,
          'proxyUsername': 'bob',
          'proxyPassword': 'legacy-plaintext-secret',
        }),
      );

      final loaded = await NetworkConfigService.instance.load(
        store: store,
        secureStore: secureStore,
      );
      expect(loaded.proxyPassword, 'legacy-plaintext-secret');
      expect(
        await secureStore.read(NetworkConfigService.proxyPasswordSecureKey),
        'legacy-plaintext-secret',
      );

      final scrubbedPref =
          await store.read(NetworkConfigService.storageKey) as String;
      expect(scrubbedPref, isNot(contains('legacy-plaintext-secret')));
      expect(scrubbedPref, isNot(contains('proxyPassword')));
    });
  });

  group('DohResolver', () {
    test('parses A and AAAA JSON answers accurately', () {
      final payload = jsonEncode({
        'Status': 0,
        'Answer': [
          {'name': 'example.com.', 'type': 5, 'data': 'alias.example.com.'},
          {'name': 'example.com.', 'type': 1, 'data': '93.184.216.34'},
          {'name': 'example.com.', 'type': 1, 'data': '93.184.216.34'},
          {'name': 'example.com.', 'type': 28, 'data': '2606:2800:220:1:248:1893:25c8:1946'},
        ],
      });
      final v4 = DohResolver.parseDnsJsonResponse(payload, expectedType: 'A');
      expect(v4.map((e) => e.address).toList(), ['93.184.216.34']);

      final v6 = DohResolver.parseDnsJsonResponse(payload, expectedType: 'AAAA');
      expect(
        v6.map((e) => e.address).toList(),
        ['2606:2800:220:1:248:1893:25c8:1946'],
      );
    });

    test('orders IPv4 before IPv6 when preferIpv4 is enabled', () {
      final addrs = [
        InternetAddress('2001:db8::1'),
        InternetAddress('1.1.1.1'),
        InternetAddress('2001:db8::2'),
        InternetAddress('8.8.8.8'),
      ];
      final ordered =
          NetworkConfigService.orderAddresses(addrs, preferIpv4: true);
      expect(
        ordered.map((e) => e.address).toList(),
        ['1.1.1.1', '8.8.8.8', '2001:db8::1', '2001:db8::2'],
      );
    });
  });

  group('Direct site domain overrides', () {
    test('persists, normalizes, and resets custom direct site domains', () async {
      final store = MemoryPreferenceStore();
      final manager = InstanceManager.forTest(store: store);

      expect(manager.effectiveDirectSiteHost('ixdzs8'), 'ixdzs8.com');
      final saved =
          await manager.setDirectSiteOverride('ixdzs8', 'mirror.ixdzs.test/');
      expect(saved, 'https://mirror.ixdzs.test');
      expect(manager.hasDirectSiteOverride('ixdzs8'), isTrue);
      expect(manager.effectiveDirectSiteHost('ixdzs8'), 'mirror.ixdzs.test');

      final reloaded = InstanceManager.forTest(store: store);
      await reloaded.loadDirectSiteOverrides();
      expect(reloaded.effectiveDirectSiteUrl('ixdzs8'), 'https://mirror.ixdzs.test');

      await reloaded.setDirectSiteOverride('ixdzs8', '');
      expect(reloaded.hasDirectSiteOverride('ixdzs8'), isFalse);
      expect(reloaded.effectiveDirectSiteUrl('ixdzs8'), 'https://ixdzs8.com');
    });
  });
}
