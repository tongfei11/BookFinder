// Dart imports:
import 'dart:async';
import 'dart:io';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/core/slum.dart';
import 'package:openlib/services/diamwall_solver.dart';

/// Rate-limit cooldown state for an entire search/download provider (HTTP 429).
class ProviderCooldownState {
  const ProviderCooldownState({
    required this.until,
    required this.retryAfter,
  });

  final DateTime until;
  final Duration retryAfter;

  bool isActiveAt(DateTime now) => now.isBefore(until);

  Duration remainingAt(DateTime now) {
    final diff = until.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }
}

/// Circuit breaker snapshot for a single mirror host.
class MirrorCircuitState {
  const MirrorCircuitState({
    required this.consecutiveFailures,
    this.openUntil,
    this.lastReason,
  });

  final int consecutiveFailures;
  final DateTime? openUntil;
  final String? lastReason;

  bool isOpenAt(DateTime now) =>
      openUntil != null && now.isBefore(openUntil!);
}

/// Tracks both:
/// 1. Per-mirror short-circuiting after consecutive 517 / reset / timeout errors
///    (default 2 failures -> 10m cooldown), NEVER tripping user custom mirrors.
/// 2. Per-provider HTTP 429 cooldown respecting `Retry-After` so the app pauses
///    instead of rotating and hammering mirrors.
class MirrorCircuitBreaker {
  MirrorCircuitBreaker({
    DateTime Function()? clock,
    this.failureThreshold = defaultFailureThreshold,
    this.cooldown = defaultCooldown,
  }) : _clock = clock ?? DateTime.now;

  static const int defaultFailureThreshold = 2;
  static const Duration defaultCooldown = Duration(minutes: 10);
  static const Duration defaultRetryAfter = Duration(seconds: 60);
  static const Duration maxRetryAfter = Duration(minutes: 60);

  /// Shared singleton used by [InstanceManager], [AnnasArchieve], and search
  /// providers so search & mirror probing share health state.
  static final MirrorCircuitBreaker instance = MirrorCircuitBreaker();

  final DateTime Function() _clock;
  final int failureThreshold;
  final Duration cooldown;

  final Map<String, MirrorCircuitState> _mirrorStates = {};
  final Map<MirrorService, Set<String>> _customHosts = {};
  final Map<MirrorService, ProviderCooldownState> _providerCooldowns = {};

  static String _key(MirrorService service, String host) =>
      '${service.name}:${host.toLowerCase()}';

  /// Parses an HTTP `Retry-After` header (integer seconds or HTTP-date).
  static Duration parseRetryAfter(
    String? headerValue, {
    DateTime Function()? now,
  }) {
    final trimmed = headerValue?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return defaultRetryAfter;
    }

    final seconds = int.tryParse(trimmed);
    if (seconds != null) {
      if (seconds <= 0) return const Duration(seconds: 1);
      final parsed = Duration(seconds: seconds);
      return parsed > maxRetryAfter ? maxRetryAfter : parsed;
    }

    try {
      final target = HttpDate.parse(trimmed);
      final current = (now ?? DateTime.now)().toUtc();
      final diff = target.toUtc().difference(current);
      if (diff <= Duration.zero) return const Duration(seconds: 1);
      return diff > maxRetryAfter ? maxRetryAfter : diff;
    } catch (_) {
      return defaultRetryAfter;
    }
  }

  /// Registers the active user-pinned custom hosts for [service].
  /// Custom hosts are permanently exempt from automatic circuit-tripping.
  void setCustomHosts(MirrorService service, Set<String> hosts) {
    _customHosts[service] = {for (final h in hosts) h.toLowerCase()};
  }

  bool isCustomHost(MirrorService service, String host) {
    return _customHosts[service]?.contains(host.toLowerCase()) ?? false;
  }

  /// True if [error] represents a 517 block, connection reset, or timeout
  /// that should count toward tripping a mirror.
  static bool isTripWorthyError(Object error) {
    if (error is TimeoutException || error is SocketException) {
      return true;
    }
    if (error is DioException) {
      final status = error.response?.statusCode;
      if (status == 517 ||
          (status != null &&
              DiamWallSolver()
                  .looksLikeBlock(status, error.response?.data?.toString() ?? ''))) {
        return true;
      }
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.connectionError:
          return true;
        case DioExceptionType.unknown:
          return error.error is SocketException ||
              error.error is TimeoutException ||
              error.error is HandshakeException;
        case DioExceptionType.badCertificate:
          return true;
        case DioExceptionType.badResponse:
        case DioExceptionType.cancel:
        case DioExceptionType.transformTimeout:
          return false;
      }
    }
    return false;
  }

  void recordFailure(
    MirrorService service,
    String host, {
    String? reason,
    bool isCustom = false,
  }) {
    final normalizedHost = host.toLowerCase();
    if (isCustom || isCustomHost(service, normalizedHost)) {
      return;
    }

    final key = _key(service, normalizedHost);
    final prev = _mirrorStates[key];
    final nextFailures = (prev?.consecutiveFailures ?? 0) + 1;
    final openUntil = nextFailures >= failureThreshold
        ? _clock().add(cooldown)
        : prev?.openUntil;

    _mirrorStates[key] = MirrorCircuitState(
      consecutiveFailures: nextFailures,
      openUntil: openUntil,
      lastReason: reason ?? prev?.lastReason,
    );
  }

  void recordSuccess(MirrorService service, String host) {
    _mirrorStates.remove(_key(service, host));
  }

  bool isOpen(
    MirrorService service,
    String host, {
    bool isCustom = false,
  }) {
    final normalizedHost = host.toLowerCase();
    if (isCustom || isCustomHost(service, normalizedHost)) {
      return false;
    }
    final state = _mirrorStates[_key(service, normalizedHost)];
    if (state == null) return false;
    return state.isOpenAt(_clock());
  }

  MirrorCircuitState? mirrorState(MirrorService service, String host) =>
      _mirrorStates[_key(service, host)];

  void recordRateLimit(
    MirrorService service, {
    String? retryAfterHeader,
    Duration? retryAfter,
  }) {
    final delay =
        retryAfter ?? parseRetryAfter(retryAfterHeader, now: _clock);
    final until = _clock().add(delay);
    _providerCooldowns[service] =
        ProviderCooldownState(until: until, retryAfter: delay);
  }

  bool isProviderRateLimited(MirrorService service) {
    final state = _providerCooldowns[service];
    if (state == null) return false;
    if (state.isActiveAt(_clock())) return true;
    _providerCooldowns.remove(service);
    return false;
  }

  Duration? providerCooldownRemaining(MirrorService service) {
    final state = _providerCooldowns[service];
    if (state == null) return null;
    final remaining = state.remainingAt(_clock());
    if (remaining <= Duration.zero) {
      _providerCooldowns.remove(service);
      return null;
    }
    return remaining;
  }

  void clearProviderCooldown(MirrorService service) {
    _providerCooldowns.remove(service);
  }

  void resetAll() {
    _mirrorStates.clear();
    _customHosts.clear();
    _providerCooldowns.clear();
  }
}
