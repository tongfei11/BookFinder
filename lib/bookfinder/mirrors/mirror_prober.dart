// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/bookfinder/mirrors/custom_mirror.dart';
import 'package:openlib/core/slum.dart';
import 'package:openlib/services/diamwall_solver.dart';

enum ProbeStatus {
  untested,
  reachable,
  diamWall,
  dnsOrNetworkError,
  tlsError,
  timeout,
  httpError,
}

/// Outcome of probing a single mirror from the user's current network.
class ProbeResult {
  const ProbeResult({
    required this.url,
    required this.host,
    required this.status,
    required this.reachable,
    this.finalOrigin,
    this.discoveredDomains = const [],
    this.latencyMs,
    this.httpStatus,
    this.errorSummary,
    required this.probedAt,
  });

  final String url;
  final String host;
  final ProbeStatus status;
  final bool reachable;
  final String? finalOrigin;
  final List<String> discoveredDomains;
  final int? latencyMs;
  final int? httpStatus;
  final String? errorSummary;
  final DateTime probedAt;

  /// True when the local network cannot reach this mirror cleanly (blocked,
  /// DNS poisoned, TLS interrupted, timed out, 517/5xx), as opposed to a 403
  /// anti-bot gate that may succeed in the WebView solver.
  bool get isUnreachableLocally =>
      status == ProbeStatus.diamWall ||
      status == ProbeStatus.dnsOrNetworkError ||
      status == ProbeStatus.tlsError ||
      status == ProbeStatus.timeout ||
      (status == ProbeStatus.httpError && (httpStatus ?? 0) >= 500);
}

/// Bounded concurrent local probe for discovered mirrors.
///
/// For Z-Library, probes `/eapi/info/domains` with manual redirect tracking (up
/// to 3 hops) and validates `{"success": 1, "domains": [...]}` just like the
/// BookFinder Lua core. For other services, tries `HEAD /` and falls back to
/// `GET /`. Any 517 / DiamWall challenge or network/TLS/timeout failure is marked
/// locally unreachable so auto-scheduling skips blocked mirrors cleanly.
class MirrorProber {
  MirrorProber({
    Dio? dio,
    this.maxConcurrency = defaultMaxConcurrency,
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
  })  : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: timeout,
              receiveTimeout: timeout,
              sendTimeout: timeout,
              headers: const {
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                    'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 '
                    'Safari/537.36',
              },
            )),
        _clock = clock ?? DateTime.now;

  static const int defaultMaxConcurrency = 4;
  static const Duration defaultTimeout = Duration(seconds: 6);
  static const int maxZlibraryRedirects = 3;

  final Dio _dio;
  final int maxConcurrency;
  final Duration timeout;
  final DateTime Function() _clock;
  final DiamWallSolver _diamWall = DiamWallSolver();

  /// Probes [sites] with at most [maxConcurrency] in-flight probes at once.
  Future<Map<String, ProbeResult>> probeBatch(
    MirrorService service,
    List<SlumSite> sites,
  ) async {
    if (sites.isEmpty) return const {};

    final results = <String, ProbeResult>{};
    var nextIndex = 0;
    final workerCount =
        sites.length < maxConcurrency ? sites.length : maxConcurrency;

    Future<void> runWorker() async {
      while (true) {
        final i = nextIndex++;
        if (i >= sites.length) return;
        final site = sites[i];
        final key = mirrorAuthorityForUrl(site.url, fallbackHost: site.host);
        results[key] = await probeSite(service, site.url);
      }
    }

    await Future.wait([for (var i = 0; i < workerCount; i++) runWorker()]);
    return results;
  }

  Future<ProbeResult> probeSite(MirrorService service, String baseUrl) {
    if (service == MirrorService.zlibrary) {
      return probeZlibrary(baseUrl);
    }
    return probeGeneric(baseUrl);
  }

  /// Probes a Z-Library mirror via `/eapi/info/domains`, following up to
  /// [maxZlibraryRedirects] redirects and tracking the effective final origin.
  Future<ProbeResult> probeZlibrary(String baseUrl) async {
    final stopwatch = Stopwatch()..start();
    final initialUri = Uri.tryParse(baseUrl);
    final host = initialUri?.host.toLowerCase() ?? '';
    final origin = _originOf(initialUri);
    if (origin == null) {
      return ProbeResult(
        url: baseUrl,
        host: host,
        status: ProbeStatus.dnsOrNetworkError,
        reachable: false,
        latencyMs: stopwatch.elapsedMilliseconds,
        errorSummary: 'Invalid mirror URL',
        probedAt: _clock(),
      );
    }

    var currentUri = Uri.parse('$origin/eapi/info/domains');
    for (var hop = 0; hop <= maxZlibraryRedirects; hop++) {
      try {
        final response = await _dio.getUri<dynamic>(
          currentUri,
          options: Options(
            followRedirects: false,
            responseType: ResponseType.plain,
            validateStatus: (_) => true,
            receiveTimeout: timeout,
            sendTimeout: timeout,
          ),
        );

        final statusCode = response.statusCode ?? 0;
        final bodyStr = response.data?.toString() ?? '';

        if (_diamWall.looksLikeBlock(statusCode, bodyStr)) {
          stopwatch.stop();
          return ProbeResult(
            url: baseUrl,
            host: host,
            status: ProbeStatus.diamWall,
            reachable: false,
            httpStatus: statusCode,
            latencyMs: stopwatch.elapsedMilliseconds,
            errorSummary: 'DiamWall block ($statusCode)',
            probedAt: _clock(),
          );
        }

        if (_isRedirect(statusCode)) {
          final location = response.headers.value('location');
          if (location == null || location.trim().isEmpty) {
            break;
          }
          currentUri = currentUri.resolve(location.trim());
          continue;
        }

        if (statusCode == 200) {
          final parsed = _parseZlibraryDomainsResponse(bodyStr);
          if (parsed != null) {
            stopwatch.stop();
            return ProbeResult(
              url: baseUrl,
              host: host,
              status: ProbeStatus.reachable,
              reachable: true,
              finalOrigin: _originOf(currentUri) ?? origin,
              discoveredDomains: parsed,
              httpStatus: statusCode,
              latencyMs: stopwatch.elapsedMilliseconds,
              probedAt: _clock(),
            );
          }
          // Non-domains 200 (e.g. parking/interstitial or HTML challenge).
          stopwatch.stop();
          return ProbeResult(
            url: baseUrl,
            host: host,
            status: ProbeStatus.httpError,
            reachable: false,
            finalOrigin: _originOf(currentUri),
            httpStatus: statusCode,
            latencyMs: stopwatch.elapsedMilliseconds,
            errorSummary: 'Unexpected /eapi/info/domains payload',
            probedAt: _clock(),
          );
        }

        if (statusCode == 404 || statusCode == 405) {
          return await probeGeneric(baseUrl, stopwatch: stopwatch);
        }

        stopwatch.stop();
        return ProbeResult(
          url: baseUrl,
          host: host,
          status: ProbeStatus.httpError,
          reachable: false,
          httpStatus: statusCode,
          latencyMs: stopwatch.elapsedMilliseconds,
          errorSummary: 'HTTP $statusCode',
          probedAt: _clock(),
        );
      } catch (e) {
        stopwatch.stop();
        return _fromException(
          url: baseUrl,
          host: host,
          error: e,
          latencyMs: stopwatch.elapsedMilliseconds,
        );
      }
    }

    stopwatch.stop();
    return ProbeResult(
      url: baseUrl,
      host: host,
      status: ProbeStatus.httpError,
      reachable: false,
      latencyMs: stopwatch.elapsedMilliseconds,
      errorSummary: 'Too many redirects',
      probedAt: _clock(),
    );
  }

  /// Probes a non-Z-Library mirror via `HEAD /`, falling back to `GET /`.
  Future<ProbeResult> probeGeneric(
    String baseUrl, {
    Stopwatch? stopwatch,
  }) async {
    final watch = stopwatch ?? (Stopwatch()..start());
    final uri = Uri.tryParse(baseUrl);
    final host = uri?.host.toLowerCase() ?? '';
    if (uri == null || host.isEmpty) {
      watch.stop();
      return ProbeResult(
        url: baseUrl,
        host: host,
        status: ProbeStatus.dnsOrNetworkError,
        reachable: false,
        latencyMs: watch.elapsedMilliseconds,
        errorSummary: 'Invalid mirror URL',
        probedAt: _clock(),
      );
    }

    try {
      var response = await _dio.headUri<dynamic>(
        uri,
        options: Options(
          followRedirects: true,
          maxRedirects: 3,
          validateStatus: (_) => true,
          receiveTimeout: timeout,
          sendTimeout: timeout,
        ),
      );

      var statusCode = response.statusCode ?? 0;
      var bodyStr = '';

      if (statusCode == 405 || statusCode == 501 || statusCode == 400) {
        response = await _dio.getUri<dynamic>(
          uri,
          options: Options(
            followRedirects: true,
            maxRedirects: 3,
            responseType: ResponseType.plain,
            validateStatus: (_) => true,
            receiveTimeout: timeout,
            sendTimeout: timeout,
          ),
        );
        statusCode = response.statusCode ?? 0;
        bodyStr = response.data?.toString() ?? '';
      } else if (statusCode == 517) {
        bodyStr = response.data?.toString() ?? '';
      }

      watch.stop();
      if (_diamWall.looksLikeBlock(statusCode, bodyStr)) {
        return ProbeResult(
          url: baseUrl,
          host: host,
          status: ProbeStatus.diamWall,
          reachable: false,
          httpStatus: statusCode,
          latencyMs: watch.elapsedMilliseconds,
          errorSummary: 'DiamWall block ($statusCode)',
          probedAt: _clock(),
        );
      }

      final finalOrigin = _originOf(response.realUri) ?? _originOf(uri);
      if (statusCode >= 200 && statusCode < 400) {
        return ProbeResult(
          url: baseUrl,
          host: host,
          status: ProbeStatus.reachable,
          reachable: true,
          finalOrigin: finalOrigin,
          httpStatus: statusCode,
          latencyMs: watch.elapsedMilliseconds,
          probedAt: _clock(),
        );
      }

      return ProbeResult(
        url: baseUrl,
        host: host,
        status: ProbeStatus.httpError,
        reachable: false,
        finalOrigin: finalOrigin,
        httpStatus: statusCode,
        latencyMs: watch.elapsedMilliseconds,
        errorSummary: 'HTTP $statusCode',
        probedAt: _clock(),
      );
    } catch (e) {
      watch.stop();
      return _fromException(
        url: baseUrl,
        host: host,
        error: e,
        latencyMs: watch.elapsedMilliseconds,
      );
    }
  }

  ProbeResult _fromException({
    required String url,
    required String host,
    required Object error,
    required int latencyMs,
  }) {
    final ProbeStatus status;
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.error is TimeoutException) {
        status = ProbeStatus.timeout;
      } else if (error.type == DioExceptionType.badCertificate ||
          error.error is HandshakeException ||
          error.error is TlsException) {
        status = ProbeStatus.tlsError;
      } else {
        status = ProbeStatus.dnsOrNetworkError;
      }
    } else if (error is TimeoutException) {
      status = ProbeStatus.timeout;
    } else if (error is HandshakeException || error is TlsException) {
      status = ProbeStatus.tlsError;
    } else {
      status = ProbeStatus.dnsOrNetworkError;
    }

    return ProbeResult(
      url: url,
      host: host,
      status: status,
      reachable: false,
      latencyMs: latencyMs,
      errorSummary: error.toString(),
      probedAt: _clock(),
    );
  }

  static bool _isRedirect(int statusCode) =>
      statusCode == 301 ||
      statusCode == 302 ||
      statusCode == 303 ||
      statusCode == 307 ||
      statusCode == 308;

  static String? _originOf(Uri? uri) {
    if (uri == null || uri.host.isEmpty) return null;
    final scheme = uri.scheme.isEmpty ? 'https' : uri.scheme.toLowerCase();
    final portSuffix = uri.hasPort &&
            !((scheme == 'https' && uri.port == 443) ||
                (scheme == 'http' && uri.port == 80))
        ? ':${uri.port}'
        : '';
    return '$scheme://${uri.host.toLowerCase()}$portSuffix';
  }

  static List<String>? _parseZlibraryDomainsResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final success = decoded['success'];
      if (success != 1 && success != true) return null;
      final rawDomains = decoded['domains'];
      if (rawDomains is! List) return null;

      final domains = <String>[];
      for (final item in rawDomains) {
        if (item is String && item.trim().isNotEmpty) {
          domains.add(item.trim());
        } else if (item is Map<String, dynamic>) {
          final domain = item['domain'] ?? item['url'] ?? item['host'];
          if (domain is String && domain.trim().isNotEmpty) {
            domains.add(domain.trim());
          }
        }
      }
      return domains;
    } catch (_) {
      return null;
    }
  }
}
