// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

// Flutter imports:
import 'package:flutter/foundation.dart';

// Package imports:
import 'package:dio/dio.dart';
import 'package:dio/io.dart';

// Project imports:
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/services/preference_store.dart';

/// DNS over HTTPS preset endpoints.
enum DohPreset {
  off,
  cloudflare,
  google,
  quad9,
  alidns,
  dnspod,
  custom,
}

extension DohPresetInfo on DohPreset {
  String get key => name;

  String get defaultUrl => switch (this) {
        DohPreset.off => '',
        DohPreset.cloudflare => 'https://1.1.1.1/dns-query',
        DohPreset.google => 'https://8.8.8.8/resolve',
        DohPreset.quad9 => 'https://dns.quad9.net:5053/dns-query',
        DohPreset.alidns => 'https://dns.alidns.com/resolve',
        DohPreset.dnspod => 'https://doh.pub/dns-query',
        DohPreset.custom => '',
      };

  String get displayName => switch (this) {
        DohPreset.off => '关闭（系统 DNS）',
        DohPreset.cloudflare => 'Cloudflare (1.1.1.1)',
        DohPreset.google => 'Google (8.8.8.8)',
        DohPreset.quad9 => 'Quad9',
        DohPreset.alidns => '阿里 DoH',
        DohPreset.dnspod => '腾讯 DNSPod',
        DohPreset.custom => '自定义 DoH',
      };

  static DohPreset fromKey(String? raw) {
    for (final value in DohPreset.values) {
      if (value.name == raw) return value;
    }
    return DohPreset.off;
  }
}

/// Supported proxy modes for outbound HTTP requests.
enum NetworkProxyType {
  none,
  http,
  socks5,
}

extension NetworkProxyTypeInfo on NetworkProxyType {
  static NetworkProxyType fromKey(String? raw) {
    for (final value in NetworkProxyType.values) {
      if (value.name == raw) return value;
    }
    return NetworkProxyType.none;
  }
}

/// Immutable outbound network configuration.
@immutable
class NetworkConfig {
  const NetworkConfig({
    this.preferIpv4 = false,
    this.dohPreset = DohPreset.off,
    this.customDohUrl = '',
    this.proxyType = NetworkProxyType.none,
    this.proxyHost = '',
    this.proxyPort = 7890,
    this.proxyUsername = '',
    this.proxyPassword = '',
  });

  final bool preferIpv4;
  final DohPreset dohPreset;
  final String customDohUrl;
  final NetworkProxyType proxyType;
  final String proxyHost;
  final int proxyPort;
  final String proxyUsername;
  final String proxyPassword;

  String get effectiveDohUrl {
    if (dohPreset == DohPreset.off) return '';
    if (dohPreset == DohPreset.custom) return customDohUrl.trim();
    return dohPreset.defaultUrl;
  }

  bool get hasDoh => effectiveDohUrl.startsWith('https://');

  bool get hasProxy =>
      proxyType != NetworkProxyType.none &&
      proxyHost.trim().isNotEmpty &&
      proxyPort > 0 &&
      proxyPort <= 65535;

  /// Formats proxy string for Dart [HttpClient.findProxy].
  String get findProxyDirective {
    if (!hasProxy) return 'DIRECT';
    final host = proxyHost.trim();
    final scheme = proxyType == NetworkProxyType.socks5 ? 'SOCKS5' : 'PROXY';
    return '$scheme $host:$proxyPort';
  }

  NetworkConfig copyWith({
    bool? preferIpv4,
    DohPreset? dohPreset,
    String? customDohUrl,
    NetworkProxyType? proxyType,
    String? proxyHost,
    int? proxyPort,
    String? proxyUsername,
    String? proxyPassword,
  }) {
    return NetworkConfig(
      preferIpv4: preferIpv4 ?? this.preferIpv4,
      dohPreset: dohPreset ?? this.dohPreset,
      customDohUrl: customDohUrl ?? this.customDohUrl,
      proxyType: proxyType ?? this.proxyType,
      proxyHost: proxyHost ?? this.proxyHost,
      proxyPort: proxyPort ?? this.proxyPort,
      proxyUsername: proxyUsername ?? this.proxyUsername,
      proxyPassword: proxyPassword ?? this.proxyPassword,
    );
  }

  /// Serializes non-sensitive network settings for SQLite preferences.
  ///
  /// [proxyPassword] is intentionally excluded and stored separately via
  /// [SecureStorageBackend] (Android Keystore on Android).
  Map<String, dynamic> toJson() => {
        'preferIpv4': preferIpv4,
        'dohPreset': dohPreset.key,
        'customDohUrl': customDohUrl,
        'proxyType': proxyType.name,
        'proxyHost': proxyHost,
        'proxyPort': proxyPort,
        'proxyUsername': proxyUsername,
      };

  static NetworkConfig fromJson(
    Map<String, dynamic> json, {
    String? proxyPassword,
  }) {
    final portRaw = json['proxyPort'];
    final port = portRaw is int
        ? portRaw
        : int.tryParse(portRaw?.toString() ?? '') ?? 7890;
    return NetworkConfig(
      preferIpv4: json['preferIpv4'] == true || json['preferIpv4'] == 1,
      dohPreset: DohPresetInfo.fromKey(json['dohPreset']?.toString()),
      customDohUrl: json['customDohUrl']?.toString() ?? '',
      proxyType: NetworkProxyTypeInfo.fromKey(json['proxyType']?.toString()),
      proxyHost: json['proxyHost']?.toString() ?? '',
      proxyPort: port.clamp(1, 65535),
      proxyUsername: json['proxyUsername']?.toString() ?? '',
      proxyPassword: proxyPassword ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NetworkConfig &&
      other.preferIpv4 == preferIpv4 &&
      other.dohPreset == dohPreset &&
      other.customDohUrl == customDohUrl &&
      other.proxyType == proxyType &&
      other.proxyHost == proxyHost &&
      other.proxyPort == proxyPort &&
      other.proxyUsername == proxyUsername &&
      other.proxyPassword == proxyPassword;

  @override
  int get hashCode => Object.hash(
        preferIpv4,
        dohPreset,
        customDohUrl,
        proxyType,
        proxyHost,
        proxyPort,
        proxyUsername,
        proxyPassword,
      );
}

class _DnsCacheEntry {
  _DnsCacheEntry(this.addresses, this.expiresAt);
  final List<InternetAddress> addresses;
  final DateTime expiresAt;
}

/// Lightweight DNS-over-HTTPS (RFC 8484 JSON API) resolver with TTL cache.
class DohResolver {
  DohResolver({
    Duration cacheTtl = const Duration(minutes: 5),
    Duration timeout = const Duration(seconds: 5),
    DateTime Function()? clock,
  })  : _cacheTtl = cacheTtl,
        _timeout = timeout,
        _clock = clock ?? DateTime.now;

  final Duration _cacheTtl;
  final Duration _timeout;
  final DateTime Function() _clock;
  final Map<String, _DnsCacheEntry> _cache = {};

  void clearCache() => _cache.clear();

  Future<List<InternetAddress>> resolve(
    String host, {
    required String dohUrl,
    bool preferIpv4 = false,
  }) async {
    final normalizedHost = host.trim().toLowerCase();
    if (normalizedHost.isEmpty ||
        InternetAddress.tryParse(normalizedHost) != null) {
      final parsed = InternetAddress.tryParse(normalizedHost);
      return parsed != null ? [parsed] : const [];
    }

    final cacheKey = '$dohUrl|$normalizedHost|${preferIpv4 ? 4 : 0}';
    final cached = _cache[cacheKey];
    if (cached != null && _clock().isBefore(cached.expiresAt)) {
      return cached.addresses;
    }

    final results = <InternetAddress>[];
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final ipv4 = await _queryType(client, dohUrl, normalizedHost, 'A');
      results.addAll(ipv4);
      if (!preferIpv4 || results.isEmpty) {
        final ipv6 = await _queryType(client, dohUrl, normalizedHost, 'AAAA');
        results.addAll(ipv6);
      }
    } finally {
      client.close(force: false);
    }

    if (results.isNotEmpty) {
      _cache[cacheKey] = _DnsCacheEntry(results, _clock().add(_cacheTtl));
    }
    return results;
  }

  Future<List<InternetAddress>> _queryType(
    HttpClient client,
    String dohUrl,
    String host,
    String type,
  ) async {
    try {
      final base = Uri.parse(dohUrl);
      final uri = base.replace(
        queryParameters: {
          ...base.queryParameters,
          'name': host,
          'type': type,
        },
      );
      final req = await client.getUrl(uri).timeout(_timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/dns-json');
      final res = await req.close().timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final body = await utf8.decodeStream(res).timeout(_timeout);
      return parseDnsJsonResponse(body, expectedType: type);
    } catch (_) {
      return const [];
    }
  }

  /// Parses RFC 8484 / Google / Cloudflare / AliDNS JSON responses.
  static List<InternetAddress> parseDnsJsonResponse(
    String rawJson, {
    required String expectedType,
  }) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return const [];
    final answers = decoded['Answer'];
    if (answers is! List) return const [];

    final wantCode = expectedType == 'AAAA' ? 28 : 1;
    final out = <InternetAddress>[];
    final seen = <String>{};
    for (final entry in answers) {
      if (entry is! Map<String, dynamic>) continue;
      final typeCode = entry['type'];
      if (typeCode is int && typeCode != wantCode) continue;
      final data = entry['data']?.toString().trim() ?? '';
      if (data.isEmpty || !seen.add(data)) continue;
      final addr = InternetAddress.tryParse(data);
      if (addr != null) out.add(addr);
    }
    return out;
  }
}

/// Global holder & HTTP adapter configurator for [NetworkConfig].
///
/// Updates take effect immediately on all [Dio] instances configured with
/// [configureDio], including `createDioWithLogging`, `MirrorProber`, and
/// `DownloadManager`.
class NetworkConfigService {
  static const _pendingKey = 'network_proxy_save_pending';
  bool recoveryRequired = false;

  void _disableInconsistentProxy([NetworkConfig? saved]) {
    recoveryRequired = true;
    _config = (saved ?? _config)
        .copyWith(proxyType: NetworkProxyType.none, proxyPassword: '');
    notifier.value = _config;
    _reconfigureAttachedDios();
  }

  static final NetworkConfigService instance = NetworkConfigService._internal();
  NetworkConfigService._internal();

  static const String storageKey = 'bookfinder_network_config';
  static const String proxyPasswordSecureKey = 'network_proxy_password_v1';

  final SecureStorageBackend _defaultSecureStore =
      AndroidPlatformBridge.isAndroidSupported
          ? const AndroidKeystoreBackend(strictReads: true)
          : MemorySecureStorageBackend();

  NetworkConfig _config = const NetworkConfig();
  final ValueNotifier<NetworkConfig> notifier =
      ValueNotifier<NetworkConfig>(const NetworkConfig());
  final DohResolver dohResolver = DohResolver();
  final List<WeakReference<Dio>> _attachedDios = [];

  NetworkConfig get config => _config;
  bool get sessionOnlyPassword =>
      _defaultSecureStore is MemorySecureStorageBackend;
  bool migrationPending = false;
  bool _saving = false;

  // Both Flutter engines share the name server. Hold the lock across the
  // entire SQLite + Keystore operation, including legacy migration and rollback.
  static const _lockName = 'bookfinder.network.config.lock';

  Future<T> _serialized<T>(Future<T> Function() operation) async {
    final port = RawReceivePort();
    final timer = Stopwatch()..start();
    try {
      while (
          !IsolateNameServer.registerPortWithName(port.sendPort, _lockName)) {
        // An engine can be destroyed mid-operation. Never steal a live lock.
        if (timer.elapsed >= const Duration(seconds: 5)) {
          throw TimeoutException('Network settings are busy');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      try {
        return await operation();
      } finally {
        IsolateNameServer.removePortNameMapping(_lockName);
      }
    } finally {
      port.close();
    }
  }

  Future<NetworkConfig> load({
    PreferenceStore? store,
    SecureStorageBackend? secureStore,
  }) async {
    final s = store ?? DbPreferenceStore(strictWrites: true);
    final sec = secureStore ?? _defaultSecureStore;
    try {
      return await _serialized(() async {
        migrationPending = false;
        final raw = await s.read(storageKey);
        final decoded =
            raw is String && raw.isNotEmpty ? jsonDecode(raw) : null;
        final values =
            decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
        final saved = NetworkConfig.fromJson(values);
        String password;
        try {
          // Never pair a partially saved secret with a different proxy.
          if (await sec.read(_pendingKey) != null) {
            _disableInconsistentProxy(saved);
            return _config;
          }
          password = await sec.read(proxyPasswordSecureKey) ?? '';
        } catch (_) {
          _disableInconsistentProxy(saved);
          return _config;
        }
        recoveryRequired = false;
        final legacyPassword = values['proxyPassword']?.toString() ?? '';
        if (password.isEmpty && legacyPassword.isNotEmpty) {
          password = legacyPassword;
          try {
            migrationPending =
                !await sec.write(proxyPasswordSecureKey, legacyPassword);
          } catch (_) {
            migrationPending = true;
          }
        }

        _config = saved.copyWith(proxyPassword: values.isEmpty ? '' : password);
        notifier.value = _config;
        _reconfigureAttachedDios();

        if (values.containsKey('proxyPassword') && !migrationPending) {
          migrationPending = true;
          await s.write(storageKey, jsonEncode(_config.toJson()));
          migrationPending = false;
        }
        return _config;
      });
    } on TimeoutException {
      _disableInconsistentProxy();
    } catch (_) {
      // Keep the last usable configuration on corrupt preferences.
    }
    return _config;
  }

  Future<void> save(
    NetworkConfig next, {
    PreferenceStore? store,
    SecureStorageBackend? secureStore,
  }) async {
    if (_saving) throw StateError('Network settings save already in progress');
    _saving = true;
    try {
      await _serialized(() => _save(
          next,
          store ?? DbPreferenceStore(strictWrites: true),
          secureStore ?? _defaultSecureStore));
    } finally {
      _saving = false;
    }
  }

  Future<void> _save(
      NetworkConfig next, PreferenceStore s, SecureStorageBackend sec) async {
    final previous = await sec.read(proxyPasswordSecureKey);
    Future<void> persist(String? password) async {
      final ok = password == null || password.isEmpty
          ? await sec.delete(proxyPasswordSecureKey)
          : await sec.write(proxyPasswordSecureKey, password);
      if (!ok) throw StateError('Secure storage unavailable');
    }

    final recovering = recoveryRequired || await sec.read(_pendingKey) != null;
    if (!await sec.write(_pendingKey, '1')) {
      throw StateError('Cannot start proxy settings save');
    }
    Future<void> finish() async {
      if (!await sec.delete(_pendingKey)) {
        throw StateError('Cannot finalize proxy settings save');
      }
    }

    try {
      await persist(next.proxyPassword);
      await s.write(storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      try {
        await persist(previous);
        if (!recovering) await finish();
      } catch (_) {
        _disableInconsistentProxy();
      }
      rethrow;
    }
    try {
      await finish();
    } catch (_) {
      _disableInconsistentProxy();
      rethrow;
    }
    recoveryRequired = false;
    migrationPending = false;
    _config = next;
    dohResolver.clearCache();
    notifier.value = next;
    _reconfigureAttachedDios();
  }

  /// Applies current proxy, IPv4-first, and DoH behavior to [dio] and
  /// re-applies automatically whenever [save] updates the config.
  void configureDio(Dio dio) {
    _attachedDios.removeWhere((ref) => ref.target == null);
    if (!_attachedDios.any((ref) => identical(ref.target, dio))) {
      _attachedDios.add(WeakReference(dio));
    }
    _applyAdapter(dio);
  }

  void _reconfigureAttachedDios() {
    _attachedDios.removeWhere((ref) {
      final dio = ref.target;
      if (dio == null) return true;
      _applyAdapter(dio);
      return false;
    });
  }

  void _applyAdapter(Dio dio) {
    final previous = dio.httpClientAdapter;
    if (previous is! IOHttpClientAdapter) return;
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => createHttpClient(),
    );
  }

  /// Builds a configured [HttpClient] respecting current [NetworkConfig].
  HttpClient createHttpClient({NetworkConfig? override}) {
    final cfg = override ?? _config;
    final client = HttpClient();

    if (cfg.hasProxy) {
      final directive = cfg.findProxyDirective;
      client.findProxy = (_) => directive;
      if (cfg.proxyUsername.trim().isNotEmpty) {
        client.authenticateProxy = (host, port, scheme, realm) {
          client.addProxyCredentials(
            host,
            port,
            realm ?? '',
            HttpClientBasicCredentials(cfg.proxyUsername, cfg.proxyPassword),
          );
          return Future.value(true);
        };
      }
    }

    if (!cfg.hasProxy && (cfg.hasDoh || cfg.preferIpv4)) {
      final resolver = dohResolver;
      final dohUrl = cfg.effectiveDohUrl;
      final preferIpv4 = cfg.preferIpv4;
      client.connectionFactory = (uri, proxyHost, proxyPort) async {
        final port =
            uri.port == 0 ? (uri.scheme == 'https' ? 443 : 80) : uri.port;
        final isHttps = uri.scheme == 'https';
        final targetHost = uri.host;

        List<InternetAddress> addresses = const [];
        if (dohUrl.startsWith('https://')) {
          addresses = await resolver.resolve(
            targetHost,
            dohUrl: dohUrl,
            preferIpv4: preferIpv4,
          );
        }
        if (addresses.isEmpty) {
          try {
            final lookupType =
                preferIpv4 ? InternetAddressType.IPv4 : InternetAddressType.any;
            addresses = await InternetAddress.lookup(
              targetHost,
              type: lookupType,
            );
            if (addresses.isEmpty && preferIpv4) {
              addresses = await InternetAddress.lookup(
                targetHost,
                type: InternetAddressType.any,
              );
            }
          } catch (_) {
            if (preferIpv4) {
              addresses = await InternetAddress.lookup(
                targetHost,
                type: InternetAddressType.any,
              );
            } else {
              rethrow;
            }
          }
        }

        final ordered = orderAddresses(addresses, preferIpv4: preferIpv4);
        Object? lastError;
        for (final addr in ordered) {
          try {
            final rawSocket = await Socket.connect(
              addr,
              port,
              timeout: client.connectionTimeout,
            );
            if (isHttps) {
              final secure = await SecureSocket.secure(
                rawSocket,
                host: targetHost,
              );
              return ConnectionTask.fromSocket(
                Future.value(secure),
                () => secure.destroy(),
              );
            }
            return ConnectionTask.fromSocket(
              Future.value(rawSocket),
              () => rawSocket.destroy(),
            );
          } catch (e) {
            lastError = e;
          }
        }
        if (lastError != null) throw lastError;
        throw SocketException('Unable to resolve $targetHost');
      };
    }

    return client;
  }

  /// Orders resolved addresses with IPv4 first when [preferIpv4] is true.
  static List<InternetAddress> orderAddresses(
    List<InternetAddress> addresses, {
    required bool preferIpv4,
  }) {
    if (!preferIpv4 || addresses.length <= 1) return addresses;
    final ipv4 = <InternetAddress>[];
    final other = <InternetAddress>[];
    for (final a in addresses) {
      if (a.type == InternetAddressType.IPv4) {
        ipv4.add(a);
      } else {
        other.add(a);
      }
    }
    return [...ipv4, ...other];
  }
}
