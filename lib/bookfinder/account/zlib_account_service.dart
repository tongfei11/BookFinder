// Dart imports:
import 'dart:async';
import 'dart:convert';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/preference_store.dart';

String localDayKey(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parsed daily quota from Z-Library `/eapi/user/profile`.
class ZlibraryQuota {
  const ZlibraryQuota({
    required this.userId,
    required this.used,
    required this.limit,
    required this.isPremium,
    required this.dayKey,
    this.stale = false,
    required this.fetchedAt,
  });

  final String userId;
  final int used;
  final int limit;
  final bool isPremium;
  final String dayKey;
  final bool stale;
  final DateTime fetchedAt;

  int get remaining => (limit - used).clamp(0, limit);

  bool isFromToday(DateTime now) => dayKey == localDayKey(now);

  ZlibraryQuota copyWith({bool? stale}) => ZlibraryQuota(
        userId: userId,
        used: used,
        limit: limit,
        isPremium: isPremium,
        dayKey: dayKey,
        stale: stale ?? this.stale,
        fetchedAt: fetchedAt,
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'used': used,
        'limit': limit,
        'isPremium': isPremium,
        'dayKey': dayKey,
        'stale': stale,
        'fetchedAt': fetchedAt.toIso8601String(),
      };

  static ZlibraryQuota? fromJson(Map<String, dynamic> json) {
    final userId = json['userId']?.toString().trim() ?? '';
    final used = _toNonNegInt(json['used']);
    final limit = _toNonNegInt(json['limit']);
    final dayKey = json['dayKey']?.toString().trim() ?? '';
    if (userId.isEmpty || used == null || limit == null || dayKey.isEmpty) {
      return null;
    }
    return ZlibraryQuota(
      userId: userId,
      used: used,
      limit: limit,
      isPremium: json['isPremium'] == true,
      dayKey: dayKey,
      stale: json['stale'] == true,
      fetchedAt: DateTime.tryParse(json['fetchedAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static int? _toNonNegInt(dynamic raw) {
    if (raw is int) return raw >= 0 ? raw : null;
    if (raw is num) {
      final v = raw.floor();
      return v >= 0 ? v : null;
    }
    if (raw is String) {
      final v = num.tryParse(raw.trim())?.floor();
      return (v != null && v >= 0) ? v : null;
    }
    return null;
  }
}

class ZlibraryAuthException implements Exception {
  const ZlibraryAuthException(this.message, {this.retryable = false});
  final bool retryable;
  final String message;

  @override
  String toString() => message;
}

/// Manages Z-Library account authentication (encrypted Keystore credentials)
/// and real quota retrieval via `/eapi/user/profile`.
class ZlibraryAccountService {
  ZlibraryAccountService({
    Dio? dio,
    SecureCredentialStore? credentialStore,
    PreferenceStore? quotaStore,
    Future<String?> Function()? originResolver,
    DateTime Function()? clock,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 10),
                headers: const {
                  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                      'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 '
                      'Safari/537.36',
                },
              ),
            ),
        _credentialStore = credentialStore ?? SecureCredentialStore(),
        _quotaStore = quotaStore ?? DbPreferenceStore(),
        _originResolver = originResolver ?? _defaultOriginResolver,
        _clock = clock ?? DateTime.now;

  static final ZlibraryAccountService instance = ZlibraryAccountService();
  static const String _quotaCacheKey = 'zlib_quota_cache_v1';

  final Dio _dio;
  final SecureCredentialStore _credentialStore;
  final PreferenceStore _quotaStore;
  final Future<String?> Function() _originResolver;
  final DateTime Function() _clock;
  final AppLogger _logger = AppLogger();

  static Future<String?> _defaultOriginResolver() async {
    final urls =
        await InstanceManager().enabledUrls(MirrorService.zlibrary);
    return urls.isEmpty ? null : urls.first;
  }

  Future<ZlibraryCredentials?> loadCredentials() =>
      _credentialStore.loadZlibraryCredentials();

  Future<ZlibraryQuota?> loadCachedQuota({String? expectedUserId}) async {
    try {
      final raw = await _quotaStore.read(_quotaCacheKey);
      if (raw is! String || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final quota = ZlibraryQuota.fromJson(decoded);
      if (quota == null) return null;
      if (expectedUserId != null && quota.userId != expectedUserId) {
        return null;
      }
      return quota;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCachedQuota(ZlibraryQuota? quota) async {
    if (quota == null) {
      await _quotaStore.write(_quotaCacheKey, '');
      return;
    }
    await _quotaStore.write(_quotaCacheKey, jsonEncode(quota.toJson()));
  }

  /// Authenticates with Z-Library EAPI using email & password.
  Future<({ZlibraryCredentials credentials, ZlibraryQuota? quota})>
      loginWithPassword({
    required String email,
    required String password,
    String? origin,
  }) async {
    final base = origin ?? await _originResolver();
    if (base == null || base.isEmpty) {
      throw const ZlibraryAuthException(
          'No reachable Z-Library mirror is available for login');
    }

    final cleanBase = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final response = await _dio.post<dynamic>(
      '$cleanBase/eapi/user/login',
      data: {'email': email.trim(), 'password': password},
      options: Options(
        followRedirects: false,
        contentType: Headers.formUrlEncodedContentType,
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );

    final decoded = _decodeJsonMap(response.data);
    if (response.statusCode != 200 ||
        decoded == null ||
        (decoded['success'] != 1 && decoded['success'] != true)) {
      final err = decoded?['error']?.toString() ??
          'Login failed (HTTP ${response.statusCode ?? 0})';
      // A rejected login, including an explicit API error, must stop retries.
      throw ZlibraryAuthException(
        err,
        retryable: decoded?['error'] == null &&
            (response.statusCode ?? 0) >= 500,
      );
    }

    final user = decoded['user'];
    if (user is! Map) {
      throw const ZlibraryAuthException('Invalid login response');
    }

    final userId = user['id']?.toString().trim() ?? '';
    final userKey =
        (user['remix_userkey'] ?? user['userkey'] ?? user['key'])
                ?.toString()
                .trim() ??
            '';
    if (userId.isEmpty || userKey.isEmpty) {
      throw const ZlibraryAuthException('Login response missing credentials');
    }

    final creds = ZlibraryCredentials(
      userId: userId,
      userKey: userKey,
      email: user['email']?.toString().trim() ?? email.trim(),
      savedAt: _clock(),
    );

    if (!await _credentialStore.saveZlibraryCredentials(creds)) {
      throw StateError('无法保存登录凭据，请检查安全存储');
    }
    await _saveCachedQuota(null);
    final quota = await refreshQuota(origin: cleanBase);
    return (credentials: creds, quota: quota);
  }

  /// Saves `remix_userid` + `remix_userkey` (from manual input or WebView cookies)
  /// and refreshes `/eapi/user/profile` when a mirror is reachable.
  Future<({ZlibraryCredentials credentials, ZlibraryQuota? quota})>
      loginWithToken({
    required String userId,
    required String userKey,
    String? email,
    String? origin,
  }) async {
    final trimmedId = userId.trim();
    final trimmedKey = userKey.trim();
    if (trimmedId.isEmpty || trimmedKey.isEmpty) {
      throw const ZlibraryAuthException('User ID and User Key are required');
    }

    final base = origin ?? await _originResolver();
    final tempCreds = ZlibraryCredentials(
      userId: trimmedId,
      userKey: trimmedKey,
      email: email?.trim(),
      savedAt: _clock(),
    );

    ZlibraryQuota? verifiedQuota;
    if (base != null && base.isNotEmpty) {
      final probe = await _fetchProfileQuota(tempCreds, base);
      if (probe.explicitAuthFailure) {
        throw const ZlibraryAuthException(
            'Z-Library rejected these session credentials');
      }
      verifiedQuota = probe.quota;
    }

    if (!await _credentialStore.saveZlibraryCredentials(tempCreds)) {
      throw StateError('无法保存登录凭据，请检查安全存储');
    }
    await _saveCachedQuota(verifiedQuota);
    return (credentials: tempCreds, quota: verifiedQuota);
  }

  Future<void> logout() async {
    await _credentialStore.clearZlibraryCredentials();
    await _saveCachedQuota(null);
  }

  /// Queries `/eapi/user/profile` for the currently signed-in account.
  ///
  /// Mirrors `xtapp/quota.lua`:
  /// - marks prior quota `stale: true` if refresh fails
  /// - rejects payloads whose `user.id` mismatches the active account
  Future<ZlibraryQuota?> refreshQuota({String? origin}) async {
    final creds = await loadCredentials();
    if (creds == null) return null;

    var cached = await loadCachedQuota(expectedUserId: creds.userId);
    if (cached != null) {
      cached = cached.copyWith(stale: true);
    }

    final base = origin ?? await _originResolver();
    if (base == null || base.isEmpty) {
      if (cached != null) await _saveCachedQuota(cached);
      return cached;
    }

    try {
      final outcome = await _fetchProfileQuota(creds, base);
      if (outcome.quota != null) {
        // Re-check active account in case user logged out / switched mid-flight.
        final stillActive = await loadCredentials();
        if (stillActive?.userId != creds.userId) {
          return null;
        }
        await _saveCachedQuota(outcome.quota);
        return outcome.quota;
      }
    } catch (e) {
      _logger.warning('Failed to refresh Z-Library quota',
          tag: 'ZlibraryAccount', error: e);
    }

    if (cached != null) {
      await _saveCachedQuota(cached);
    }
    return cached;
  }

  Future<({ZlibraryQuota? quota, bool explicitAuthFailure})> _fetchProfileQuota(
    ZlibraryCredentials creds,
    String baseUrl,
  ) async {
    final cleanBase =
        baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

    try {
      final response = await _dio.get<dynamic>(
        '$cleanBase/eapi/user/profile',
        options: Options(
          headers: creds.mirrorHeaders,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          receiveTimeout: const Duration(seconds: 6),
          sendTimeout: const Duration(seconds: 6),
        ),
      );

      final status = response.statusCode ?? 0;
      if (status == 401 || status == 403) {
        return (quota: null, explicitAuthFailure: true);
      }
      if (status != 200) {
        return (quota: null, explicitAuthFailure: false);
      }

      final decoded = _decodeJsonMap(response.data);
      if (decoded == null) {
        return (quota: null, explicitAuthFailure: false);
      }
      if (decoded['success'] != 1 && decoded['success'] != true) {
        return (quota: null, explicitAuthFailure: true);
      }

      final user = decoded['user'];
      if (user is! Map) {
        return (quota: null, explicitAuthFailure: false);
      }

      // Strict account isolation: discard mismatched payloads.
      if (user['id']?.toString() != creds.userId) {
        return (quota: null, explicitAuthFailure: false);
      }

      final used = ZlibraryQuota._toNonNegInt(user['downloads_today']);
      final limit = ZlibraryQuota._toNonNegInt(user['downloads_limit']);
      if (used == null || limit == null) {
        return (quota: null, explicitAuthFailure: false);
      }

      final rawPremium = user['isPremium'];
      final isPremium =
          rawPremium == true || rawPremium == 1 || rawPremium == '1';
      final now = _clock();
      return (
        quota: ZlibraryQuota(
          userId: creds.userId,
          used: used,
          limit: limit,
          isPremium: isPremium,
          dayKey: localDayKey(now),
          stale: false,
          fetchedAt: now,
        ),
        explicitAuthFailure: false,
      );
    } catch (_) {
      return (quota: null, explicitAuthFailure: false);
    }
  }

  static Map<String, dynamic>? _decodeJsonMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}
