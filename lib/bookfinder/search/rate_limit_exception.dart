// Project imports:
import 'package:openlib/core/slum.dart';

/// Raised when a provider returns HTTP 429 Too Many Requests.
///
/// Signals callers to respect [retryAfter] and enter provider cooldown
/// instead of brute-force rotating through mirrors.
class ProviderRateLimitException implements Exception {
  const ProviderRateLimitException({
    this.service,
    this.sourceName,
    required this.retryAfter,
    this.mirrorUrl,
  });

  final MirrorService? service;
  final String? sourceName;
  final Duration retryAfter;
  final String? mirrorUrl;

  @override
  String toString() =>
      'HTTP 429 from ${service?.name ?? sourceName ?? 'provider'}; retry after ${retryAfter.inSeconds}s';
}
