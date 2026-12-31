import 'package:openlib/core/book_language.dart';
// Dart imports:
import 'dart:async';

// Flutter imports:
import 'package:flutter/foundation.dart';

// Package imports:
import 'package:dio/dio.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/account/download_refusal.dart';
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';
import 'package:openlib/bookfinder/search/rate_limit_exception.dart';
import 'package:openlib/bookfinder/search/search_result_ranker.dart';
import 'package:openlib/bookfinder/search/search_stream_models.dart';
import 'package:openlib/bookfinder/sources/biquge_template_provider.dart';
import 'package:openlib/bookfinder/sources/copymanga_novel_provider.dart';
import 'package:openlib/bookfinder/sources/haodoo_provider.dart';
import 'package:openlib/bookfinder/sources/ixdzs8_provider.dart';
import 'package:openlib/bookfinder/sources/kgbook_provider.dart';
import 'package:openlib/bookfinder/sources/novelia_provider.dart';
import 'package:openlib/bookfinder/sources/sfacg_provider.dart';
import 'package:openlib/bookfinder/sources/wenku8_provider.dart';
import 'package:openlib/bookfinder/sources/yabook_provider.dart';
import 'package:openlib/core/book_models.dart';
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/diamwall_solver.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/webview_challenge_solver.dart';

export 'package:openlib/core/book_models.dart';
export 'package:openlib/bookfinder/account/download_refusal.dart';
export 'package:openlib/bookfinder/search/rate_limit_exception.dart';
export 'package:openlib/bookfinder/search/search_stream_models.dart';
export 'package:openlib/bookfinder/sources/biquge_template_provider.dart';
export 'package:openlib/bookfinder/sources/copymanga_novel_provider.dart';
export 'package:openlib/bookfinder/sources/haodoo_provider.dart';
export 'package:openlib/bookfinder/sources/ixdzs8_provider.dart';
export 'package:openlib/bookfinder/sources/kgbook_provider.dart';
export 'package:openlib/bookfinder/sources/novelia_provider.dart';
export 'package:openlib/bookfinder/sources/sfacg_provider.dart';
export 'package:openlib/bookfinder/sources/wenku8_provider.dart';
export 'package:openlib/bookfinder/sources/yabook_provider.dart';

/// One searchable catalog the app can query.
enum SearchProviderId {
  zlibrary,
  libgen,
  haodoo,
  kgbook,
  ixdzs8,
  welib,
  yabook,
  copymanga,
  novelia,
  wenku8,
  sfacg,
  linovelib,
  xbiqugeInfo,
  quanben,
  dingdian888,
  sudugu,
  shuhaige,
}

/// A source of [BookData] results. Implementations own their fetching,
/// parsing and error handling - the manager merges whatever comes back.
abstract class SearchProvider {
  /// Stable id for persistence and settings toggles.
  SearchProviderId get id;

  /// Human name shown in settings.
  String get displayName;

  /// Runs a search. Must return [] when nothing matches; throws when the
  /// provider is unreachable. A throw is contained by the manager.
  Future<List<BookData>> search(SearchQuery query);
}

/// The filters the results page collects, in provider-neutral form.
///
/// [author], [publisher] and [year] carry field-specific values from
/// the advanced search panel; providers translate them into whatever
/// their backend supports.
@immutable
class SearchQuery {
  final String text;
  final String content;
  final String sort;
  final String fileType;
  final String language;
  final String year;
  final String author;
  final String publisher;
  final bool filtersEnabled;
  final int page;

  /// Null keeps all active providers; a selection searches only that catalog.
  final SearchProviderId? source;

  /// When true, also searches the opposite Chinese script (Simplified <-> Trad)
  /// cleanly after the primary query succeeds without rate limiting.
  final bool syncTraditionalSimplified;

  /// Controls whether blocked sources may escalate to a full-screen visible
  /// WebView fallback during search.
  final bool allowVisibleFallback;

  /// Optional upper bound on concurrent provider requests (e.g. 2 on
  /// single-core / <1.5 GiB RAM devices). Null means unlimited fan-out.
  final int? maxConcurrency;

  /// Optional throttle interval coalescing intermediate stream updates to
  /// reduce main-thread deduplication and UI redraws on weak CPUs.
  final Duration emitThrottle;

  const SearchQuery({
    required this.text,
    this.content = '',
    this.sort = '',
    this.fileType = '',
    this.language = '',
    this.year = '',
    this.author = '',
    this.publisher = '',
    this.filtersEnabled = false,
    this.page = 1,
    this.source,
    this.syncTraditionalSimplified = true,
    this.allowVisibleFallback = true,
    this.maxConcurrency,
    this.emitThrottle = Duration.zero,
  });

  SearchQuery copyWith({
    String? text,
    int? page,
    SearchProviderId? source,
    bool? syncTraditionalSimplified,
    bool? allowVisibleFallback,
    int? maxConcurrency,
    Duration? emitThrottle,
  }) {
    return SearchQuery(
      text: text ?? this.text,
      content: content,
      sort: sort,
      fileType: fileType,
      language: language,
      year: year,
      author: author,
      publisher: publisher,
      filtersEnabled: filtersEnabled,
      page: page ?? this.page,
      source: source ?? this.source,
      syncTraditionalSimplified:
          syncTraditionalSimplified ?? this.syncTraditionalSimplified,
      allowVisibleFallback:
          allowVisibleFallback ?? this.allowVisibleFallback,
      maxConcurrency: maxConcurrency ?? this.maxConcurrency,
      emitThrottle: emitThrottle ?? this.emitThrottle,
    );
  }

  bool get isEmpty =>
      text.trim().isEmpty && author.trim().isEmpty && publisher.trim().isEmpty;
}

/// The plain-HTML header most library mirrors expect from a browser.
const _browserHeaders = {
  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
};

/// Library Genesis (libgen.li family): an HTML table of results, one
/// row per book. Mirror order comes from the instance manager so the
/// user's enabled/prioritized mirrors in settings are respected.
class LibgenProvider implements SearchProvider {
  LibgenProvider({
    Dio? dio,
    List<String>? mirrors,
    MirrorCircuitBreaker? circuitBreaker,
  })  : _dio = dio ??
            createDioWithLogging(
                options: BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: _browserHeaders,
            )),
        _mirrors = mirrors,
        _breaker = circuitBreaker ??
            (mirrors != null
                ? MirrorCircuitBreaker()
                : MirrorCircuitBreaker.instance);

  final Dio _dio;
  final List<String>? _mirrors;
  final MirrorCircuitBreaker _breaker;
  final AppLogger _logger = AppLogger();

  /// Diagnostic flags from the most recent [search] call so callers like
  /// [SearchManager] can distinguish a Cloudflare challenge or network
  /// failure from a genuine 0-result query while keeping [search] itself
  /// returning `[]`.
  bool lastSearchBlocked = false;
  bool lastSearchFailed = false;
  String? lastBlockedUrl;

  @override
  SearchProviderId get id => SearchProviderId.libgen;

  @override
  String get displayName => 'Library Genesis';

  /// Parses a libgen results page. Public so tests can feed a captured
  /// page without network. Handles both table layouts in the wild:
  /// the libgen.li/vg "tablelibgen" table and the older table.c.
  List<BookData> parseResults(String html, String baseUrl) {
    final document = html_parser.parse(html);

    // The libgen.li/vg family marks its results table with an id. The
    // older libgen layout uses a table.c; rows live in its tbody.
    final liRows = document.querySelectorAll('#tablelibgen tr');
    if (liRows.any((row) => row.querySelectorAll('td').length >= 9)) {
      return liRows
          .map((row) => _liRowToBook(row, baseUrl))
          .whereType<BookData>()
          .toList();
    }

    final legacyRows = document.querySelectorAll('table.c tbody tr');
    return legacyRows
        .map((row) => _legacyRowToBook(row, baseUrl))
        .whereType<BookData>()
        .toList();
  }

  BookData? _liRowToBook(dom.Element row, String baseUrl) {
    final cells = row.querySelectorAll('td');
    // libgen.li-family layout: [title(+links), author, series,
    // year, language, pages, size, extension, mirrors].
    if (cells.length < 9) return null;

    final titleCell = cells[0];
    // The first link points at series.php - the work's own title. The
    // edition links below it describe specific editions and DOI lines;
    // they are longer and would drown the real title out.
    final seriesLink =
        titleCell.querySelector('a[href*="series.php"], a[href*="index.php?"]');
    final title = (seriesLink ?? titleCell.querySelector('a'))?.text.trim() ??
        titleCell.text.trim();
    if (title.isEmpty) return null;

    // An md5 download link from the mirrors cell, if present. Fall
    // back to the edition link's id - unique per book either way.
    final md5Link = cells[8]
        .querySelectorAll('a[href*="md5="]')
        .map((a) => a.attributes['href'] ?? '')
        .whereType<String>()
        .toList();
    final md5 = _md5FromHref(md5Link) ??
        cells[0]
            .querySelectorAll('a[href*="id="]')
            .map((a) => RegExp(r'id=(\d+)')
                .firstMatch(a.attributes['href'] ?? '')
                ?.group(1))
            .whereType<String>()
            .firstOrNull;

    String cell(int i) => cells.length > i ? cells[i].text.trim() : '';

    final info = [
      cell(4), // language
      if (cell(7).isNotEmpty) cell(7).toUpperCase(), // extension
      cell(6).replaceAll(RegExp(r'\s+'), ' '), // size
      cell(3), // year
    ].where((s) => s.isNotEmpty).join(', ');

    final md5Value = md5;
    final fallbackLink = titleCell.querySelector('a');
    final fallbackHref = fallbackLink?.attributes['href'] ?? '';
    return BookData(
      title: title,
      author: cell(1).isEmpty ? 'Unknown' : cell(1),
      thumbnail: null,
      link: md5Value != null
          ? '$baseUrl/ads.php?md5=$md5Value'
          : (fallbackHref.startsWith('http')
              ? fallbackHref
              : '$baseUrl$fallbackHref'),
      md5: md5Value ?? title,
      publisher: cell(2).isEmpty ? null : cell(2),
      format: cell(7),
      info: info.isEmpty ? null : info,
    );
  }

  BookData? _legacyRowToBook(dom.Element row, String baseUrl) {
    final cells = row.querySelectorAll('td');
    // Older libgen layout: [id, author, title(+link), publisher, year,
    // pages, language, size, extension, ...mirror links].
    if (cells.length < 5) return null;

    final titleCell = cells[2];
    final titleLink = titleCell.querySelector('a');
    final href = titleLink?.attributes['href'];
    final title = (titleLink?.text ?? titleCell.text).trim();
    if (title.isEmpty || href == null) return null;

    String cell(int i) => cells.length > i ? cells[i].text.trim() : '';

    final info = [
      cell(6), // language
      if (cell(8).isNotEmpty) cell(8).toUpperCase(), // extension
      cell(7), // size
      cell(4), // year
    ].where((s) => s.isNotEmpty).join(', ');

    return BookData(
      title: title,
      author: cell(1).isEmpty ? 'Unknown' : cell(1),
      thumbnail: null,
      link: href.startsWith('http') ? href : '$baseUrl$href',
      md5: _md5FromHref([href]) ?? title,
      publisher: cell(3).isEmpty ? null : cell(3),
      format: cell(8),
      info: info.isEmpty ? null : info,
    );
  }

  String? _md5FromHref(List<String> hrefs) {
    for (final href in hrefs) {
      final match = RegExp(r'[?&]md5=([0-9a-fA-F]{32})').firstMatch(href);
      if (match != null) return match.group(1);
    }
    return null;
  }

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    // Field-specific search: libgen.li/vg accept columns[]= codes
    // restricting which fields 'req' is matched against - a=author,
    // p=publisher, t=title. When the user gave an author or publisher,
    // fold both into req and restrict matching to those columns so
    // 'Asimov' finds books BY Asimov, not books mentioning him.
    final author = query.author.trim();
    final publisher = query.publisher.trim();
    final useColumns =
        query.filtersEnabled && (author.isNotEmpty || publisher.isNotEmpty);
    final req = useColumns
        ? [
            if (author.isNotEmpty) author,
            if (publisher.isNotEmpty) publisher,
            if (query.text.trim().isNotEmpty) query.text.trim(),
          ].join(' ')
        : query.text;

    final params = StringBuffer('req=${Uri.encodeQueryComponent(req)}');
    if (useColumns) {
      if (author.isNotEmpty) params.write('&columns[]=a');
      if (publisher.isNotEmpty) params.write('&columns[]=p');
    }
    if (query.filtersEnabled) {
      if (query.fileType.isNotEmpty) {
        params.write('&extension=${Uri.encodeQueryComponent(query.fileType)}');
      }
      if (query.language.isNotEmpty) {
        params.write('&language=${Uri.encodeQueryComponent(query.language)}');
      }
      if (query.year.isNotEmpty) {
        params.write('&year=${Uri.encodeQueryComponent(query.year)}');
      }
    }
    if (query.page > 1) {
      params.write('&page=${query.page}');
    }

    if (_breaker.isProviderRateLimited(MirrorService.libgen)) {
      throw ProviderRateLimitException(
        service: MirrorService.libgen,
        retryAfter:
            _breaker.providerCooldownRemaining(MirrorService.libgen) ??
                MirrorCircuitBreaker.defaultRetryAfter,
      );
    }

    final mirrors =
        _mirrors ?? await InstanceManager().enabledUrls(MirrorService.libgen);

    if (mirrors.isEmpty) {
      // Every libgen mirror SLUM knows is DOWN (or switched off by the
      // user). The contract is to never touch a down host, so this ends
      // here instead of throwing against a dead address.
      _logger.warning('No attemptable libgen mirror; not searching',
          tag: 'LibgenProvider');
      return const [];
    }

    _logger.info('Searching Library Genesis', tag: 'LibgenProvider', metadata: {
      'req': req,
      'page': query.page,
      'mirrors': mirrors.length,
    });

    Object? lastError;
    for (final mirror in mirrors) {
      final hostKey = mirrorAuthorityForUrl(mirror);
      if (_breaker.isOpen(MirrorService.libgen, hostKey)) {
        continue;
      }
      try {
        final response = await _dio.get('$mirror/index.php?$params&res=100');
        if (response.statusCode == 429) {
          _breaker.recordRateLimit(
            MirrorService.libgen,
            retryAfterHeader: response.headers.value('retry-after'),
          );
          throw ProviderRateLimitException(
            service: MirrorService.libgen,
            retryAfter:
                _breaker.providerCooldownRemaining(MirrorService.libgen) ??
                    MirrorCircuitBreaker.defaultRetryAfter,
            mirrorUrl: mirror,
          );
        }
        if (response.statusCode == 517) {
          _breaker.recordFailure(
            MirrorService.libgen,
            hostKey,
            reason: 'HTTP 517',
          );
          continue;
        }
        if (response.statusCode != 200) {
          _logger.warning('Libgen mirror answered with a non-200',
              tag: 'LibgenProvider',
              metadata: {'mirror': mirror, 'status': response.statusCode});
          continue;
        }
        _breaker.recordSuccess(MirrorService.libgen, hostKey);
        final books = parseResults(response.data.toString(), mirror);
        _logger.info('Libgen search returned ${books.length} books',
            tag: 'LibgenProvider', metadata: {'mirror': mirror});
        return books;
      } on ProviderRateLimitException {
        rethrow;
      } catch (e) {
        if (e is DioException && e.response?.statusCode == 429) {
          _breaker.recordRateLimit(
            MirrorService.libgen,
            retryAfterHeader: e.response?.headers.value('retry-after'),
          );
          throw ProviderRateLimitException(
            service: MirrorService.libgen,
            retryAfter:
                _breaker.providerCooldownRemaining(MirrorService.libgen) ??
                    MirrorCircuitBreaker.defaultRetryAfter,
            mirrorUrl: mirror,
          );
        }
        if (MirrorCircuitBreaker.isTripWorthyError(e)) {
          _breaker.recordFailure(
            MirrorService.libgen,
            hostKey,
            reason: e.toString(),
          );
        }
        lastError = e;
        _logger.warning('Libgen mirror failed, trying next',
            tag: 'LibgenProvider', error: e, metadata: {'mirror': mirror});
      }
    }
    _logger.error('All libgen mirrors failed',
        tag: 'LibgenProvider', error: lastError);
    throw Exception('Library Genesis unreachable: $lastError');
  }
}

/// Outcome of asking a Z-Library mirror for a book's file URL.
///
/// Exactly one of [url] / [refusal] is meaningful: a resolved signed CDN
/// URL, or a reason the user can act on.
@immutable
class ZlibraryDownload {
  final String? url;

  /// Human-readable reason the mirror withheld the file. Null when the
  /// mirror simply had no working link.
  final String? refusal;

  /// Classified refusal reason for actionable recovery UI.
  final ZlibraryRefusalKind? kind;

  const ZlibraryDownload({this.url, this.refusal, this.kind});

  bool get ok => url != null;
}

class _BookInfoErrorTracker {
  NetworkError? rateLimitError;
  NetworkError? geoBlockError;
  NetworkError? challengeError;
  NetworkError? otherError;

  NetworkError bestError({
    required String fallbackUrl,
    int? timedOutSeconds,
    bool webviewAttempted = false,
  }) {
    NetworkError base;
    if (timedOutSeconds != null) {
      base = geoBlockError ??
          challengeError ??
          rateLimitError ??
          NetworkError(
            type: NetworkErrorType.timeout,
            userMessage: 'Z-Library book page timed out',
            solution:
                '• Try retrying or switching your network/proxy node\n• Probe mirrors in Settings > Nodes',
            technicalDetails:
                'Timed out after ${timedOutSeconds}s fetching book detail page',
            blockedUrl: fallbackUrl,
          );
    } else {
      base = rateLimitError ??
          geoBlockError ??
          challengeError ??
          otherError ??
          NetworkError(
            type: NetworkErrorType.unknown,
            userMessage: 'Could not read this Z-Library book page',
            solution:
                '• Try retrying or switching your network/proxy node or mirror',
            blockedUrl: fallbackUrl,
          );
    }

    if (!webviewAttempted) return base;
    final detail = base.technicalDetails;
    final suffix = 'WebView verification did not complete';
    final nextDetail = (detail == null || detail.trim().isEmpty)
        ? suffix
        : (detail.contains(suffix) ? detail : '$detail | $suffix');
    return NetworkError(
      type: base.type,
      userMessage: base.userMessage,
      solution: base.solution,
      technicalDetails: nextDetail,
      rawResponseBody: base.rawResponseBody,
      blockedUrl: base.blockedUrl ?? fallbackUrl,
      retryAfterSeconds: base.retryAfterSeconds,
    );
  }
}

/// Z-Library: mirrors sit behind a DiamWall proof-of-work gate, so the
/// provider solves the 503 challenge headlessly (no webview) before
/// parsing results. It still yields an empty result when every mirror
/// fails instead of failing the whole search.
class ZlibraryProvider implements SearchProvider {
  ZlibraryProvider({
    Dio? dio,
    List<String>? mirrors,
    MirrorCircuitBreaker? circuitBreaker,
    Future<ZlibraryCredentials?> Function()? credentialsProvider,
  })  : _dio = dio ??
            createDioWithLogging(
                options: BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: _browserHeaders,
            )),
        _mirrors = mirrors,
        _solver = DiamWallSolver(),
        _breaker = circuitBreaker ??
            (mirrors != null
                ? MirrorCircuitBreaker()
                : MirrorCircuitBreaker.instance),
        _credentialsProvider = credentialsProvider ??
            (mirrors != null
                ? null
                : () => ZlibraryAccountService.instance.loadCredentials());

  final AppLogger _logger = AppLogger();
  final MirrorCircuitBreaker _breaker;
  final Future<ZlibraryCredentials?> Function()? _credentialsProvider;

  Future<Map<String, String>?> _accountHeaders() async {
    final creds = await _credentialsProvider?.call();
    return creds?.mirrorHeaders;
  }

  static Map<String, String>? _mergeHeaders(
    Map<String, String>? base,
    Map<String, String>? extra,
  ) {
    if ((base == null || base.isEmpty) && (extra == null || extra.isEmpty)) {
      return null;
    }
    final merged = <String, String>{...?base};
    if (extra != null) {
      for (final entry in extra.entries) {
        if (entry.key.toLowerCase() == 'cookie' && merged['Cookie'] != null) {
          merged['Cookie'] = '${merged['Cookie']}; ${entry.value}';
        } else {
          merged[entry.key] = entry.value;
        }
      }
    }
    return merged;
  }

  /// The Z-Library mirrors to try, best first, from open-slum.org.
  ///
  /// Nothing here is hardcoded: the instance manager reads SLUM's
  /// zlibrary page and orders deliberately - unprotected before
  /// DiamWall before the browser-only gates - and drops mirrors SLUM
  /// reports DOWN. When no webview solver exists on this platform the
  /// browser-only gates are filtered out entirely, because a 503 from
  /// them can never be passed headlessly.
  Future<List<String>> _resolveMirrors() async {
    return InstanceManager().enabledUrls(
      MirrorService.zlibrary,
      headlessOnly: !WebviewChallengeSolver.isSupported,
    );
  }

  final Dio _dio;
  final List<String>? _mirrors;
  final DiamWallSolver _solver;

  @override
  SearchProviderId get id => SearchProviderId.zlibrary;

  @override
  String get displayName => 'Z-Library';

  static bool _isBrowserChallengeResponse(
    int statusCode,
    String body,
    Headers headers,
  ) {
    if (statusCode == 403 || statusCode == 503 || statusCode == 517) {
      return true;
    }
    if (headers.value('cf-mitigated')?.toLowerCase() == 'challenge') {
      return true;
    }
    return WebviewChallengeSolver.isChallengePage(
      title: body.length > 512 ? body.substring(0, 512) : body,
      bodySnippet: body.length > 2000 ? body.substring(0, 2000) : body,
    );
  }

  static String _buildZlibSearchUrl(
    String mirror,
    String queryText,
    Map<String, dynamic> parameters,
  ) {
    final base = '$mirror/s/${Uri.encodeComponent(queryText)}';
    if (parameters.isEmpty) return base;
    return Uri.parse(base).replace(
      queryParameters: {
        for (final entry in parameters.entries)
          entry.key: entry.value.toString(),
      },
    ).toString();
  }

  List<BookData> _filterSearchResults(
    List<BookData> rawBooks,
    SearchQuery query,
    String? language,
  ) {
    return rawBooks.where((book) {
      if (!query.filtersEnabled) return true;
      final matchesLanguage = language == null ||
          bookLanguageName(book.info)?.toLowerCase() == language;
      final matchesType = query.fileType.isEmpty ||
          (book.info ?? '')
              .toLowerCase()
              .contains(query.fileType.toLowerCase());
      return matchesLanguage && matchesType;
    }).toList();
  }

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    if (_breaker.isProviderRateLimited(MirrorService.zlibrary)) {
      throw ProviderRateLimitException(
        service: MirrorService.zlibrary,
        retryAfter:
            _breaker.providerCooldownRemaining(MirrorService.zlibrary) ??
                MirrorCircuitBreaker.defaultRetryAfter,
      );
    }

    final mirrors = _mirrors ?? await _resolveMirrors();
    final accountHeaders = await _accountHeaders();

    _logger.info('Searching Z-Library', tag: 'ZlibraryProvider', metadata: {
      'query': query.text,
      'page': query.page,
      'mirrors': mirrors.length,
    });

    // Names and parameter keys come from Z-Library's search form.
    final language = bookLanguageName(query.language)?.toLowerCase();
    final parameters = <String, dynamic>{
      if (query.page > 1) 'page': query.page,
      if (query.filtersEnabled && language != null) 'languages[]': language,
      if (query.filtersEnabled && query.fileType.isNotEmpty)
        'extensions[]': query.fileType.toUpperCase(),
    };

    final webviewCandidates =
        <({String mirror, String hostKey, String url})>[];

    for (final mirror in mirrors) {
      final hostKey = mirrorAuthorityForUrl(mirror);
      if (_breaker.isOpen(MirrorService.zlibrary, hostKey)) {
        continue;
      }
      final searchUrl = _buildZlibSearchUrl(mirror, query.text, parameters);
      try {
        var hop = await _followDiamWallRedirect(
          '$mirror/s/${Uri.encodeComponent(query.text)}',
          queryParameters: parameters,
          headers: accountHeaders,
          allowCrossOrigin: true,
        );
        var response = hop.response;
        if (response.statusCode == 429) {
          _breaker.recordRateLimit(
            MirrorService.zlibrary,
            retryAfterHeader: response.headers.value('retry-after'),
          );
          throw ProviderRateLimitException(
            service: MirrorService.zlibrary,
            retryAfter:
                _breaker.providerCooldownRemaining(MirrorService.zlibrary) ??
                    MirrorCircuitBreaker.defaultRetryAfter,
            mirrorUrl: mirror,
          );
        }
        if (_solver.looksLikeBlock(
            response.statusCode ?? 0, response.data.toString())) {
          if (!WebviewChallengeSolver.isSupported) {
            _breaker.recordFailure(
              MirrorService.zlibrary,
              hostKey,
              reason: 'DiamWall block (${response.statusCode})',
            );
          } else {
            webviewCandidates
                .add((mirror: hop.finalOrigin, hostKey: hostKey, url: searchUrl));
          }
          _logger.warning('Z-Library blocked this network; trying next mirror',
              tag: 'ZlibraryProvider',
              metadata: {'mirror': mirror, 'status': response.statusCode});
          continue;
        }
        if (_solver.looksLikeChallenge(
            response.statusCode ?? 0, response.data.toString())) {
          // DiamWall 503: solve the embedded SHA1 proof-of-work,
          // attach the resulting cookies and retry once.
          final cookies = await _solver.solve(response.data.toString());
          if (cookies != null) {
            _logger.debug('DiamWall solved, retrying with cookies',
                tag: 'ZlibraryProvider', metadata: {'mirror': mirror});
            final cookieHeader =
                cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
            try {
              final targetAccountHeaders = _accountHeadersForTarget(
                mirror,
                hop.finalUrl,
                accountHeaders,
              );
              hop = await _followDiamWallRedirect(
                hop.finalUrl,
                queryParameters:
                    Uri.tryParse(hop.finalUrl)?.query.isEmpty ?? true
                        ? parameters
                        : null,
                headers: _mergeHeaders(
                    targetAccountHeaders, {'Cookie': cookieHeader}),
                allowCrossOrigin: true,
              );
              response = hop.response;
            } on ProviderRateLimitException {
              rethrow;
            } catch (e) {
              if (MirrorCircuitBreaker.isTripWorthyError(e)) {
                _breaker.recordFailure(
                  MirrorService.zlibrary,
                  hostKey,
                  reason: e.toString(),
                );
              }
              _logger.warning('Request failed after solving the challenge',
                  tag: 'ZlibraryProvider',
                  error: e,
                  metadata: {'mirror': mirror});
              continue; // Next mirror.
            }
          } else {
            webviewCandidates
                .add((mirror: hop.finalOrigin, hostKey: hostKey, url: searchUrl));
            _logger.warning('Unsolvable DiamWall challenge, skipping mirror',
                tag: 'ZlibraryProvider', metadata: {'mirror': mirror});
            continue; // Unsolvable challenge; next mirror.
          }
        }
        if (response.statusCode == 429) {
          _breaker.recordRateLimit(
            MirrorService.zlibrary,
            retryAfterHeader: response.headers.value('retry-after'),
          );
          throw ProviderRateLimitException(
            service: MirrorService.zlibrary,
            retryAfter:
                _breaker.providerCooldownRemaining(MirrorService.zlibrary) ??
                    MirrorCircuitBreaker.defaultRetryAfter,
            mirrorUrl: mirror,
          );
        }
        final status = response.statusCode ?? 0;
        final bodyStr = response.data.toString();
        if (status != 200) {
          if (_isBrowserChallengeResponse(status, bodyStr, response.headers)) {
            webviewCandidates
                .add((mirror: hop.finalOrigin, hostKey: hostKey, url: searchUrl));
          }
          _logger.warning('Z-Library mirror answered with a non-200',
              tag: 'ZlibraryProvider',
              metadata: {'mirror': mirror, 'status': status});
          continue;
        }
        _breaker.recordSuccess(MirrorService.zlibrary, hostKey);
        final books = _filterSearchResults(
          parseResults(bodyStr, hop.finalOrigin),
          query,
          language,
        );
        if (books.isNotEmpty) {
          _logger.info('Z-Library search returned ${books.length} books',
              tag: 'ZlibraryProvider', metadata: {'mirror': mirror});
          return books;
        }
      } on ProviderRateLimitException {
        rethrow;
      } catch (e) {
        if (e is DioException && e.response?.statusCode == 429) {
          _breaker.recordRateLimit(
            MirrorService.zlibrary,
            retryAfterHeader: e.response?.headers.value('retry-after'),
          );
          throw ProviderRateLimitException(
            service: MirrorService.zlibrary,
            retryAfter:
                _breaker.providerCooldownRemaining(MirrorService.zlibrary) ??
                    MirrorCircuitBreaker.defaultRetryAfter,
            mirrorUrl: mirror,
          );
        }
        if (e is DioException &&
            e.response != null &&
            _isBrowserChallengeResponse(
              e.response!.statusCode ?? 0,
              e.response!.data?.toString() ?? '',
              e.response!.headers,
            )) {
          webviewCandidates
              .add((mirror: mirror, hostKey: hostKey, url: searchUrl));
        }
        if (MirrorCircuitBreaker.isTripWorthyError(e)) {
          _breaker.recordFailure(
            MirrorService.zlibrary,
            hostKey,
            reason: e.toString(),
          );
        }
        // Next mirror; Z-Library mirrors are unstable by nature.
        _logger.warning('Z-Library mirror failed, trying next',
            tag: 'ZlibraryProvider', error: e, metadata: {'mirror': mirror});
      }
    }

    if (WebviewChallengeSolver.isSupported && webviewCandidates.isNotEmpty) {
      var visibleAttempted = false;
      for (final candidate in webviewCandidates.take(2)) {
        final cached = ChallengeHtmlCache.get(candidate.url);
        final allowVisible = query.allowVisibleFallback && !visibleAttempted;
        final html = cached ??
            await WebviewChallengeSolver.fetchHtmlAfterChallenge(
              candidate.url,
              allowVisibleFallback: allowVisible,
            );
        if (cached == null && allowVisible) {
          visibleAttempted = true;
        }
        if (html == null || html.isEmpty) {
          // If the user dismissed or cancelled a visible challenge, stop
          // immediately instead of popping up a second WebView.
          if (visibleAttempted) break;
          continue;
        }
        final books = _filterSearchResults(
          parseResults(html, candidate.mirror),
          query,
          language,
        );
        if (books.isNotEmpty) {
          _breaker.recordSuccess(MirrorService.zlibrary, candidate.hostKey);
          _logger.info(
              'Z-Library WebView fallback returned ${books.length} books',
              tag: 'ZlibraryProvider',
              metadata: {'mirror': candidate.mirror});
          return books;
        }
      }
    }

    _logger.warning('All Z-Library mirrors failed for this search',
        tag: 'ZlibraryProvider');
    return const [];
  }

  /// Parses a Z-Library results page. Public so tests can feed a
  /// captured page without network. Live markup uses custom
  /// `z-bookcard` elements - there are no `<a href="/book/">` anchors -
  /// with metadata in attributes (`extension`, `filesize`, `year`,
  /// `language`, `publisher`, `rating`) and in `slot=` divs (`title`,
  /// `author`).
  List<BookData> parseResults(String html, String baseUrl) {
    final document = html_parser.parse(html);
    final books = <BookData>[];
    for (final card in document.querySelectorAll('z-bookcard')) {
      // No-results pages contain a realistic but hidden decoy card.
      // Respect the page's visibility instead of treating it as a match.
      dom.Element? ancestor = card;
      var hidden = false;
      while (ancestor != null) {
        if (ancestor.attributes.containsKey('hidden') ||
            ancestor.attributes['aria-hidden']?.trim().toLowerCase() ==
                'true') {
          hidden = true;
          break;
        }
        ancestor = ancestor.parent;
      }
      if (hidden) continue;
      final href = card.attributes['href'];
      final title = card.querySelector('div[slot="title"]')?.text.trim() ?? '';
      if (href == null || href.isEmpty || title.isEmpty) continue;

      final author =
          card.querySelector('div[slot="author"]')?.text.trim() ?? '';
      final rawCover = card.querySelector('img')?.attributes['data-src'] ??
          card.querySelector('img')?.attributes['src'];
      final cover = rawCover?.replaceFirst(
        RegExp(r'/covers(?:100|200)/'),
        '/covers299/',
      );

      final info = [
        card.attributes['language'],
        card.attributes['extension']?.toUpperCase(),
        card.attributes['filesize'],
        card.attributes['year'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(', ');

      books.add(BookData(
        format: card.attributes['extension'],
        title: title,
        author: author.isEmpty ? 'Unknown' : author,
        thumbnail: cover,
        link: href.startsWith('http') ? href : '$baseUrl$href',
        md5: _bookIdFromHref(href) ?? href,
        publisher: card.attributes['publisher'],
        info: info.isEmpty ? null : info,
      ));
    }
    return books;
  }

  /// Z-Library has no md5 on its search pages; the book href's id
  /// segment (`/book/<id>/slug.html`) is the stable unique id instead.
  String? _bookIdFromHref(String href) =>
      RegExp(r'/book/([0-9a-zA-Z]+)').firstMatch(href)?.group(1);

  static bool _looksLikeGeoOrLegalBlock(int statusCode, String body) {
    if (statusCode == 451) return true;
    final lower = body.toLowerCase();
    const markers = [
      'unavailable for legal reasons',
      'blocked in your country',
      'not available in your country',
      'not available in your region',
      'access from your country',
      'domain has been seized',
      'federal bureau of investigation',
      'court order',
    ];
    return markers.any(lower.contains);
  }

  /// Fetches a book detail page (`/book/<id>/slug.html`) and returns it
  /// as [BookInfoData], with [BookInfoData.mirror] pointing at the
  /// resolved CDN download URL and `isFastDownload` true - the resolved
  /// link serves the file directly, exactly like libgen's get.php.
  /// Null when every mirror fails or the page cannot be parsed.
  Future<BookInfoData?> bookInfo(
    String url, {
    Duration timeout = const Duration(seconds: 8),
  }) async =>
      (await fetchBookInfoWithDiagnostics(url, timeout: timeout)).data;

  /// Same as [bookInfo], but retains structured [NetworkError] diagnostics
  /// (geo-blocks, DiamWall/Cloudflare challenges, HTTP 429, or timeouts)
  /// including `blockedUrl` and `rawResponseBody`.
  ///
  /// [timeout] only bounds the HTTP mirror loop so a visible WebView
  /// verification fallback is never killed mid-flight by the HTTP timer.
  Future<({BookInfoData? data, NetworkError? error})>
      fetchBookInfoWithDiagnostics(
    String url, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final cancellation = CancelToken();
    final tracker = _BookInfoErrorTracker();
    final webviewCandidates = <({String mirror, String url})>[];
    var httpTimedOut = false;
    BookInfoData? directData;

    try {
      directData = await _fetchBookInfoHttp(
        url,
        cancellation,
        tracker,
        webviewCandidates,
      ).timeout(
        timeout,
        onTimeout: () {
          httpTimedOut = true;
          _logger.warning('Z-Library book page HTTP fetch timed out',
              tag: 'ZlibraryProvider', metadata: {'url': url});
          return null;
        },
      );
    } finally {
      cancellation.cancel('Book detail HTTP request finished');
    }

    if (directData != null) {
      return (data: directData, error: null);
    }

    var webviewAttempted = false;
    if (WebviewChallengeSolver.isSupported && webviewCandidates.isNotEmpty) {
      webviewAttempted = true;
      final candidate = webviewCandidates.first;
      final html = ChallengeHtmlCache.get(candidate.url) ??
          await WebviewChallengeSolver.fetchHtmlAfterChallenge(
            candidate.url,
            timeout: const Duration(seconds: 5),
          );
      if (html != null && html.isNotEmpty) {
        final data = parseBookPage(html, candidate.mirror, candidate.url);
        if (data != null) return (data: data, error: null);
      }
    }

    return (
      data: null,
      error: tracker.bestError(
        fallbackUrl: url,
        timedOutSeconds: httpTimedOut ? timeout.inSeconds : null,
        webviewAttempted: webviewAttempted,
      ),
    );
  }

  Future<BookInfoData?> _fetchBookInfoHttp(
    String url,
    CancelToken cancellation,
    _BookInfoErrorTracker tracker,
    List<({String mirror, String url})> webviewCandidates,
  ) async {
    final available = _mirrors ?? await _resolveMirrors();
    final accountHeaders = await _accountHeaders();
    final origin = Uri.parse(url).origin;
    // Start with the mirror that actually returned this result. Only use
    // configured mirrors, retaining the user's disabled-host choices.
    final mirrors = [
      ...available.where((mirror) => Uri.parse(mirror).origin == origin),
      ...available.where((mirror) => Uri.parse(mirror).origin != origin),
    ];
    final path = Uri.parse(url).path;

    for (final mirror in mirrors) {
      if (cancellation.isCancelled) return null;
      final pageUrl = '$mirror$path';
      try {
        var hop = await _followDiamWallRedirect(
          pageUrl,
          cancelToken: cancellation,
          headers: accountHeaders,
          allowCrossOrigin: true,
        );
        hop = await _passDiamWall(
          mirror,
          hop,
          hop.finalUrl,
          cancelToken: cancellation,
          accountHeaders: accountHeaders,
          allowCrossOrigin: true,
        );
        final response = hop.response;
        final resolvedUrl = hop.finalUrl;
        final resolvedOrigin = hop.finalOrigin;
        final status = response.statusCode ?? 0;
        final bodyStr = response.data?.toString() ?? '';
        if (status == 429) {
          _breaker.recordRateLimit(
            MirrorService.zlibrary,
            retryAfterHeader: response.headers.value('retry-after'),
          );
          final cooldown =
              _breaker.providerCooldownRemaining(MirrorService.zlibrary) ??
                  MirrorCircuitBreaker.defaultRetryAfter;
          tracker.rateLimitError = NetworkError(
            type: NetworkErrorType.rateLimited,
            userMessage:
                'Too many requests. Please wait ${cooldown.inSeconds} seconds.',
            solution:
                '• Wait for the cooldown timer to finish\n• Try another catalog source\n• Avoid rapid repeated requests',
            technicalDetails: 'Z-Library HTTP 429',
            rawResponseBody: bodyStr,
            blockedUrl: resolvedUrl,
            retryAfterSeconds: cooldown.inSeconds,
          );
          continue;
        }
        if (_looksLikeGeoOrLegalBlock(status, bodyStr)) {
          tracker.geoBlockError = NetworkError(
            type: NetworkErrorType.forbidden,
            userMessage:
                'Z-Library denied access from this IP or region',
            solution:
                '• Tap Verify in Browser or inspect the blocked page\n• Try switching your network or proxy node\n• Switch to another mirror in Settings > Nodes',
            technicalDetails: 'Z-Library HTTP $status (region/IP block)',
            rawResponseBody: bodyStr,
            blockedUrl: resolvedUrl,
          );
          continue;
        }
        if (_solver.looksLikeBlock(status, bodyStr) ||
            _isBrowserChallengeResponse(status, bodyStr, response.headers)) {
          tracker.challengeError ??= NetworkError(
            type: NetworkErrorType.cloudflareBlock,
            userMessage:
                'Z-Library triggered anti-bot verification or IP block',
            solution:
                '• Tap Verify in Browser below to solve the challenge manually\n• If verification fails to open or times out, try switching your network or proxy node\n• Switch to another mirror in Settings > Nodes',
            technicalDetails:
                'Z-Library HTTP $status (anti-bot / DiamWall / Cloudflare)',
            rawResponseBody: bodyStr,
            blockedUrl: resolvedUrl,
          );
          webviewCandidates.add((mirror: resolvedOrigin, url: resolvedUrl));
          continue;
        }
        if (status != 200) {
          final location = response.headers.value('location');
          final redirectDetail = (status >= 300 &&
                  status < 400 &&
                  location != null &&
                  location.isNotEmpty)
              ? ' -> $location'
              : '';
          tracker.otherError ??= NetworkError(
            type: status == 403
                ? NetworkErrorType.forbidden
                : (status >= 500
                    ? NetworkErrorType.serverUnavailable
                    : NetworkErrorType.unknown),
            userMessage: 'Z-Library returned HTTP $status',
            solution:
                '• Try switching your network/proxy node or mirror\n• Retry in a moment',
            technicalDetails: 'Z-Library HTTP $status$redirectDetail',
            rawResponseBody: bodyStr,
            blockedUrl: resolvedUrl,
          );
          continue;
        }
        final data = parseBookPage(bodyStr, resolvedOrigin, resolvedUrl);
        if (data != null) return data;
        tracker.challengeError ??= NetworkError(
          type: NetworkErrorType.cloudflareBlock,
          userMessage:
              'Z-Library returned an unrecognized verification or blocked page',
          solution:
              '• Tap Verify in Browser below to inspect or solve the challenge\n• If verification fails to open or times out, try switching your network or proxy node\n• Switch to another mirror in Settings > Nodes',
          technicalDetails: 'Z-Library HTTP 200 without book detail markup',
          rawResponseBody: bodyStr,
          blockedUrl: resolvedUrl,
        );
        webviewCandidates.add((mirror: resolvedOrigin, url: resolvedUrl));
      } catch (error) {
        if (cancellation.isCancelled) return null;
        tracker.otherError ??= NetworkError.fromException(error);
        _logger.warning('Z-Library book page failed',
            tag: 'ZlibraryProvider',
            error: error,
            metadata: {'mirror': mirror});
      }
    }
    return null;
  }

  static bool _isLoopbackHost(String host) {
    final lower = host.toLowerCase();
    return lower == '127.0.0.1' ||
        lower == 'localhost' ||
        lower == '::1' ||
        lower == '[::1]';
  }

  /// Shared hosting / public-suffix domains where sibling subdomains belong
  /// to unrelated tenants and must never share credentials.
  static const Set<String> _publicHostingSuffixes = {
    'github.io',
    'gitlab.io',
    'pages.dev',
    'workers.dev',
    'vercel.app',
    'netlify.app',
    'web.app',
    'firebaseapp.com',
    'appspot.com',
    'herokuapp.com',
    'cloudfront.net',
    'amazonaws.com',
    'blogspot.com',
    'wordpress.com',
    'azurewebsites.net',
    'fly.dev',
    'onrender.com',
    'railway.app',
    'surge.sh',
    'eu.org',
  };

  /// Strict cross-origin credential trust rule for Z-Library redirects.
  ///
  /// Credentials (`Cookie`, `remix-userid`, `remix-userkey`) are ONLY forwarded
  /// on same-origin hops or strict HTTPS `www.` <-> apex canonical redirects
  /// (never across unrelated subdomains, never under public hosting suffixes
  /// like `pages.dev`/`workers.dev`/`github.io`, and never across arbitrary
  /// third-party mirrors in the catalogue).
  @visibleForTesting
  static bool isTrustedZlibRedirectHost(Uri from, Uri to) {
    if (from.origin == to.origin) return true;

    final fromScheme = from.scheme.toLowerCase();
    final toScheme = to.scheme.toLowerCase();
    if (fromScheme != 'https' || toScheme != 'https') return false;

    final fromPort = from.hasPort ? from.port : 443;
    final toPort = to.hasPort ? to.port : 443;
    if (fromPort != toPort) return false;

    final fromHost = from.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    final toHost = to.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (fromHost.isEmpty ||
        toHost.isEmpty ||
        _isLoopbackHost(fromHost) ||
        _isLoopbackHost(toHost)) {
      return false;
    }

    // Only allow strict apex <-> www.<apex> canonicalization.
    final String apex;
    if (toHost == 'www.$fromHost') {
      apex = fromHost;
    } else if (fromHost == 'www.$toHost') {
      apex = toHost;
    } else {
      return false;
    }

    // Never treat a public hosting suffix itself (or its subdomain) as a
    // credential-sharing apex.
    if (!apex.contains('.') ||
        _publicHostingSuffixes.contains(apex) ||
        _publicHostingSuffixes.any((s) => apex.endsWith('.$s'))) {
      return false;
    }
    return true;
  }

  static Map<String, String>? _accountHeadersForTarget(
    String originMirror,
    String targetUrl,
    Map<String, String>? accountHeaders,
  ) {
    if (accountHeaders == null || accountHeaders.isEmpty) return null;
    final from = Uri.tryParse(originMirror);
    final to = Uri.tryParse(targetUrl);
    if (from == null || to == null) return null;
    if (isTrustedZlibRedirectHost(from, to)) {
      return accountHeaders;
    }
    return null;
  }

  static String? _findCookieHeader(Map<String, String>? headers) {
    if (headers == null) return null;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'cookie') return entry.value;
    }
    return null;
  }

  static Map<String, String> _withoutCookieHeader(
    Map<String, String>? headers,
  ) {
    if (headers == null) return <String, String>{};
    return {
      for (final entry in headers.entries)
        if (entry.key.toLowerCase() != 'cookie') entry.key: entry.value,
    };
  }

  static Map<String, String> _withoutAccountHeaders(
    Map<String, String>? headers,
  ) {
    if (headers == null) return <String, String>{};
    const stripped = {'cookie', 'remix-userid', 'remix-userkey'};
    return {
      for (final entry in headers.entries)
        if (!stripped.contains(entry.key.toLowerCase())) entry.key: entry.value,
    };
  }

  static Map<String, String> _parseCookiePairs(String header) {
    final pairs = <String, String>{};
    for (final part in header.split(';')) {
      final trimmed = part.trim();
      final eq = trimmed.indexOf('=');
      if (eq <= 0) continue;
      final name = trimmed.substring(0, eq).trim();
      final value = trimmed.substring(eq + 1).trim();
      if (name.isNotEmpty) pairs[name] = value;
    }
    return pairs;
  }

  static String? _mergeCookieHeaders(String? existing, String? added) {
    final merged = <String, String>{};
    if (existing != null && existing.trim().isNotEmpty) {
      merged.addAll(_parseCookiePairs(existing));
    }
    if (added != null && added.trim().isNotEmpty) {
      merged.addAll(_parseCookiePairs(added));
    }
    if (merged.isEmpty) return null;
    return merged.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  static String? _stripGateCookies(String? cookieHeader) {
    if (cookieHeader == null || cookieHeader.trim().isEmpty) return null;
    const gateNames = {
      '__diamwall',
      'dwid',
      'c_token',
      'cf_clearance',
      '__cf_bm',
    };
    final filtered = <String, String>{};
    for (final entry in _parseCookiePairs(cookieHeader).entries) {
      final lower = entry.key.toLowerCase();
      if (gateNames.contains(lower) || lower.startsWith('__ddg')) continue;
      filtered[entry.key] = entry.value;
    }
    if (filtered.isEmpty) return null;
    return filtered.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  /// GETs [url] and follows DiamWall's 307 self-redirect and (when
  /// [allowCrossOrigin] is true) safe HTTPS/loopback cross-origin 3xx
  /// redirects. On cross-origin hops, anti-bot gate cookies are always dropped
  /// and account credentials are stripped unless [isTrustedZlibRedirectHost]
  /// holds (strict HTTPS `www.` <-> apex only).
  Future<({Response response, String finalUrl, String finalOrigin})>
      _followDiamWallRedirect(
    String url, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Map<String, String>? headers,
    bool allowCrossOrigin = false,
  }) async {
    var currentUrl = url;
    var currentHeaders =
        headers == null ? null : Map<String, String>.from(headers);
    Options buildOptions(Map<String, String>? requestHeaders) => Options(
          validateStatus: (_) => true,
          followRedirects: false,
          maxRedirects: 0,
          headers: requestHeaders ?? const <String, String>{},
        );
    var response = await _dio.get(
      currentUrl,
      queryParameters: queryParameters,
      cancelToken: cancelToken,
      options: buildOptions(currentHeaders),
    );
    for (var hop = 0; hop < 4; hop++) {
      final status = response.statusCode ?? 0;
      if (status < 300 || status >= 400) break;
      final location = response.headers.value('location');
      if (location == null || location.trim().isEmpty) break;
      final from = Uri.tryParse(currentUrl);
      // A Location may be relative; resolve it before comparing origins.
      final to = from?.resolve(location.trim());
      if (from == null || to == null) break;

      final sameOrigin = from.origin == to.origin;
      if (!sameOrigin) {
        if (!allowCrossOrigin) break;
        final scheme = to.scheme.toLowerCase();
        final allowedScheme =
            scheme == 'https' || (scheme == 'http' && _isLoopbackHost(to.host));
        if (!allowedScheme) break;
      }

      final existingCookie = _findCookieHeader(currentHeaders);
      final Map<String, String> nextHeaders;
      if (sameOrigin) {
        nextHeaders = _withoutCookieHeader(currentHeaders);
        final gateCookie = DiamWallSolver.cookieHeaderFrom(response);
        final mergedCookie = _mergeCookieHeaders(existingCookie, gateCookie);
        if (mergedCookie != null) {
          nextHeaders['Cookie'] = mergedCookie;
        }
      } else if (isTrustedZlibRedirectHost(from, to)) {
        nextHeaders = _withoutCookieHeader(currentHeaders);
        final accountCookie = _stripGateCookies(existingCookie);
        if (accountCookie != null) {
          nextHeaders['Cookie'] = accountCookie;
        }
      } else {
        // Cross-origin target: strip Cookie and Z-Library account headers.
        nextHeaders = _withoutAccountHeaders(currentHeaders);
      }

      currentUrl = to.toString();
      currentHeaders = nextHeaders.isEmpty ? null : nextHeaders;
      response = await _dio.get(
        currentUrl,
        // Keep query params when the redirect target omits them; let the
        // target's own query win otherwise.
        queryParameters: to.query.isEmpty ? queryParameters : null,
        cancelToken: cancelToken,
        options: buildOptions(currentHeaders),
      );
    }
    final parsedFinal = Uri.tryParse(currentUrl);
    final finalOrigin = (parsedFinal != null &&
            parsedFinal.hasScheme &&
            parsedFinal.host.isNotEmpty)
        ? parsedFinal.origin
        : url;
    return (
      response: response,
      finalUrl: currentUrl,
      finalOrigin: finalOrigin,
    );
  }

  /// GETs [url], solving a DiamWall 503 (once) and a second 503 on the
  /// download hop if present. Returns the first response that is not a
  /// challenge along with its final resolved URL and origin.
  Future<({Response response, String finalUrl, String finalOrigin})>
      _passDiamWall(
    String mirror,
    ({Response response, String finalUrl, String finalOrigin}) first,
    String url, {
    CancelToken? cancelToken,
    Map<String, String>? accountHeaders,
    bool allowCrossOrigin = false,
  }) async {
    var hop = first;

    if (!_solver.looksLikeChallenge(
        hop.response.statusCode ?? 0, hop.response.data.toString())) {
      return hop;
    }
    final cookies = await _solver.solve(hop.response.data.toString());
    if (cookies == null) return hop;
    final cookieHeader =
        cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

    final firstAccountHeaders = _accountHeadersForTarget(
      mirror,
      hop.finalUrl,
      accountHeaders,
    );
    hop = await _followDiamWallRedirect(
      url,
      cancelToken: cancelToken,
      headers: _mergeHeaders(firstAccountHeaders, {'Cookie': cookieHeader}),
      allowCrossOrigin: allowCrossOrigin,
    );
    // A second challenge can appear right at the download hop; solve
    // it too before giving up on this mirror.
    if (_solver.looksLikeChallenge(
        hop.response.statusCode ?? 0, hop.response.data.toString())) {
      final again = await _solver.solve(hop.response.data.toString());
      if (again != null) {
        final header =
            again.entries.map((e) => '${e.key}=${e.value}').join('; ');
        final secondAccountHeaders = _accountHeadersForTarget(
          mirror,
          hop.finalUrl,
          accountHeaders,
        );
        hop = await _followDiamWallRedirect(
          hop.finalUrl,
          cancelToken: cancelToken,
          headers: _mergeHeaders(secondAccountHeaders, {'Cookie': header}),
          allowCrossOrigin: allowCrossOrigin,
        );
      }
    }
    return hop;
  }

  /// Convenience for the download button: re-fetches the book page
  /// (fresh /dl/ ids), then resolves the first id that answers with
  /// a real CDN redirect. One DiamWall solve for the page plus one
  /// per dead id - usually a single solve in total.
  ///
  /// Mirrors refuse for reasons the user can act on (the anonymous
  /// daily download limit, a login wall); [ZlibraryDownload.refusal]
  /// carries that reason instead of a bare null.
  Future<ZlibraryDownload> resolveBookDownload(String bookPageUrl) async {
    final accountHeaders = await _accountHeaders();
    final pageFetch = await _allDownloadLinksWithStatus(
      bookPageUrl,
      accountHeaders: accountHeaders,
    );
    if (pageFetch.blockedKind != null) {
      return ZlibraryDownload(
        refusal: pageFetch.refusal,
        kind: pageFetch.blockedKind,
      );
    }
    final links = pageFetch.links;
    if (links.isEmpty) {
      return const ZlibraryDownload(
        refusal: 'No download link found on the book page. '
            'The book may have no files on this mirror.',
        kind: ZlibraryRefusalKind.noLink,
      );
    }

    final acceptAnyStatus = Options(
      validateStatus: (_) => true,
      followRedirects: false,
      maxRedirects: 0,
    );

    String? refusal;
    ZlibraryRefusalKind? kind;
    for (final link in links) {
      final outcome = await _resolveOneDownloadUrl(
        link,
        acceptAnyStatus,
        accountHeaders: accountHeaders,
      );
      if (outcome.url != null) return ZlibraryDownload(url: outcome.url);
      if (refusal == null && outcome.refusal != null) {
        refusal = outcome.refusal;
        kind = outcome.kind;
      }
    }
    // Only a reason the mirror itself gave is reported; when there is
    // none the caller's own generic message applies.
    return ZlibraryDownload(refusal: refusal, kind: kind);
  }

  Future<
      ({
        List<String> links,
        ZlibraryRefusalKind? blockedKind,
        String? refusal,
      })> _allDownloadLinksWithStatus(
    String bookPageUrl, {
    Map<String, String>? accountHeaders,
  }) async {
    final mirrors = _mirrors ?? await _resolveMirrors();
    final path = Uri.parse(bookPageUrl).path;
    ZlibraryRefusalKind? lastBlockedKind;
    String? lastRefusal;

    for (final mirror in mirrors) {
      final hostKey = mirrorAuthorityForUrl(mirror);
      try {
        var hop = await _followDiamWallRedirect(
          '$mirror$path',
          headers: accountHeaders,
          allowCrossOrigin: true,
        );
        hop = await _passDiamWall(
          mirror,
          hop,
          hop.finalUrl,
          accountHeaders: accountHeaders,
          allowCrossOrigin: true,
        );
        final response = hop.response;
        final resolvedOrigin = hop.finalOrigin;
        final status = response.statusCode ?? 0;
        final bodyStr = response.data?.toString() ?? '';
        if (status == 429) {
          _breaker.recordRateLimit(
            MirrorService.zlibrary,
            retryAfterHeader: response.headers.value('retry-after'),
          );
          return (
            links: const <String>[],
            blockedKind: ZlibraryRefusalKind.rateLimited429,
            refusal: 'Too many requests (HTTP 429). Please wait before retrying.',
          );
        }
        if (_solver.looksLikeBlock(status, bodyStr)) {
          _breaker.recordFailure(MirrorService.zlibrary, hostKey,
              reason: 'HTTP $status');
          lastBlockedKind = ZlibraryRefusalKind.firewallBlocked517;
          lastRefusal =
              'Current Z-Library mirror triggered firewall protection ($status).';
          continue;
        }
        if (status != 200) {
          _logger.warning('Book page fetch got a non-200',
              tag: 'ZlibraryProvider',
              metadata: {'mirror': mirror, 'status': response.statusCode});
          continue;
        }

        final links = _extractDownloadLinks(bodyStr);
        if (links.isNotEmpty) {
          return (
            links: links
                .map((href) =>
                    href.startsWith('http') ? href : '$resolvedOrigin$href')
                .toList(),
            blockedKind: null,
            refusal: null,
          );
        }
        final pageRefusal = _refusalFromPage(bodyStr);
        if (pageRefusal != null) {
          lastBlockedKind = classifyZlibraryRefusal(pageRefusal);
          lastRefusal = pageRefusal;
        }
      } catch (e) {
        // Next mirror; Z-Library mirrors are unstable by nature.
        _logger.warning('Book page fetch failed, trying next mirror',
            tag: 'ZlibraryProvider', error: e, metadata: {'mirror': mirror});
      }
    }
    return (
      links: const <String>[],
      blockedKind: lastBlockedKind,
      refusal: lastRefusal,
    );
  }

  /// Pulls every distinct /dl/ href out of a book page, visible ones
  /// first (hidden <template> links go last - they are often dead).
  List<String> _extractDownloadLinks(String html) {
    final document = html_parser.parse(html);
    final links = <String>[];
    for (final a in document.querySelectorAll('a[href^="/dl/"]')) {
      final href = a.attributes['href'];
      if (href == null || links.contains(href)) continue;
      final inTemplate = aAncestorHasClass(a, 'template');
      if (inTemplate) {
        links.add(href);
      } else {
        links.insert(0, href);
      }
    }
    return links;
  }

  /// True when [element] sits inside a <template> (z-lib hides its
  /// first download link there for bots).
  bool aAncestorHasClass(dom.Element element, String needle) {
    dom.Element? node = element;
    while (node != null) {
      if (node.localName == needle) return true;
      node = node.parent;
    }
    return false;
  }

  /// Resolves the `/dl/<id>` link on a book page to its final CDN URL
  /// (DiamWall once, then a 302 to a signed CDN link). The resolved
  /// URL expires, so it is only worth fetching right before a download.
  /// Some `/dl/` ids answer 204 forever; [alternates] (the other ids
  /// from the book page) are tried in order when the primary fails.
  Future<String?> resolveDownloadUrl(String dlUrl,
      {List<String> alternates = const []}) async {
    final accountHeaders = await _accountHeaders();
    final acceptAnyStatus = Options(
      validateStatus: (_) => true,
      // Follow nothing: the 302 Location is the answer we want.
      followRedirects: false,
      maxRedirects: 0,
    );

    for (final candidate in [dlUrl, ...alternates]) {
      final outcome = await _resolveOneDownloadUrl(
        candidate,
        acceptAnyStatus,
        accountHeaders: accountHeaders,
      );
      if (outcome.url != null) return outcome.url;
    }
    return null;
  }

  /// One `/dl/<id>` candidate: solve DiamWall if challenged, then read
  /// the 302 Location. 200 that is not an HTML page counts as resolved -
  /// the downloader follows redirects anyway. 204 and 404 mean this id
  /// is dead; the caller tries the next one.
  ///
  /// A 200 that IS an HTML page is the mirror talking to us: Z-Library
  /// answers with a "Downloading ..." page carrying a reason
  /// ("Daily limit reached ... more than 5 downloads from your IP",
  /// "Please sign in"). That reason is returned so the UI can tell the
  /// user something actionable instead of a bare failure.
  Future<({String? url, String? refusal, ZlibraryRefusalKind? kind})>
      _resolveOneDownloadUrl(
    String candidate,
    Options acceptAnyStatus, {
    Map<String, String>? accountHeaders,
  }) async {
    var response = await _dio.get(
      candidate,
      options: acceptAnyStatus.copyWith(headers: accountHeaders),
    );
    if (_solver.looksLikeChallenge(
        response.statusCode ?? 0, response.data.toString())) {
      final cookies = await _solver.solve(response.data.toString());
      if (cookies == null) {
        return (url: null, refusal: null, kind: null);
      }
      final cookieHeader =
          cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
      response = await _dio.get(
        candidate,
        options: acceptAnyStatus.copyWith(
          headers: _mergeHeaders(accountHeaders, {'Cookie': cookieHeader}),
        ),
      );
    }

    final status = response.statusCode ?? 0;
    final body = response.data.toString();
    if (status == 429) {
      _breaker.recordRateLimit(
        MirrorService.zlibrary,
        retryAfterHeader: response.headers.value('retry-after'),
      );
      return (
        url: null,
        refusal: 'Too many requests (HTTP 429).',
        kind: ZlibraryRefusalKind.rateLimited429,
      );
    }
    if (_solver.looksLikeBlock(status, body)) {
      _breaker.recordFailure(
        MirrorService.zlibrary,
        mirrorAuthorityForUrl(candidate),
        reason: 'HTTP $status',
      );
      return (
        url: null,
        refusal: 'Current mirror triggered firewall protection ($status).',
        kind: ZlibraryRefusalKind.firewallBlocked517,
      );
    }
    if (status == 302 || status == 301) {
      final location = response.headers.value('location');
      if (location != null && location.startsWith('http')) {
        return (url: location, refusal: null, kind: null);
      }
    }
    if (status == 200) {
      if (_solver.looksLikeChallenge(200, body)) {
        return (url: null, refusal: null, kind: null);
      }
      if (!body.toLowerCase().contains('<html')) {
        // The CDN itself served the bytes.
        return (url: candidate, refusal: null, kind: null);
      }
      final refusal = _refusalFromPage(body);
      return (
        url: null,
        refusal: refusal,
        kind: refusal != null ? classifyZlibraryRefusal(refusal) : null,
      );
    }
    return (url: null, refusal: null, kind: null);
  }

  /// Reads the reason out of a Z-Library download page that withheld the
  /// file. Returns null when the page says nothing we recognize, so a
  /// caller never shows an invented message.
  String? _refusalFromPage(String html) {
    final text = html_parser
            .parse(html)
            .body
            ?.text
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim()
            .toLowerCase() ??
        '';
    if (text.isEmpty) return null;

    if (text.contains('downloads from your ip') ||
        text.contains('daily limit reached')) {
      return 'Daily download limit reached for this network. '
          'Sign in to Z-Library in the app browser, or try again tomorrow.';
    }
    // Deliberately specific: every z-lib page carries a "Login" nav link,
    // so a bare 'login' match would mislabel any unrecognized page.
    if (text.contains('please sign in to your account') ||
        text.contains('registration to download')) {
      return 'Z-Library asks to sign in before serving this file.';
    }
    return null;
  }

  /// Parses a Z-Library book detail page. Public so tests can feed a
  /// captured page without network. Live markup: `h1[itemprop=name]`
  /// title, `.authors a` author, `bookProperty property_*` rows for
  /// year/publisher/language/file, and `/dl/<id>` anchors for the
  /// download. The file row reads like "EPUB, 430.04 MB".
  BookInfoData? parseBookPage(String html, String baseUrl, String pageUrl) {
    final document = html_parser.parse(html);

    final title =
        document.querySelector('h1[itemprop="name"]')?.text.trim() ?? '';
    if (title.isEmpty) return null;

    final author =
        document.querySelector('.authors a')?.text.trim() ?? 'Unknown';

    String? pickBookCover() {
      bool isValidCover(String? src) {
        if (src == null || src.trim().isEmpty) return false;
        final lower = src.trim().toLowerCase();
        if (lower.startsWith('data:')) return false;
        if (lower.contains('avatar') ||
            lower.contains('/users/') ||
            lower.contains('profile') ||
            lower.contains('logo') ||
            lower.endsWith('.svg')) {
          return false;
        }
        return true;
      }

      String normalizeCover(String src) => src
          .trim()
          .replaceFirst(RegExp(r'/covers(?:100|200)/'), '/covers299/');

      for (final selector in const [
        '.details-book-cover img',
        '.book-details-cover img',
        '.details-book-cover z-cover',
        'z-cover',
      ]) {
        final el = document.querySelector(selector);
        if (el == null) continue;
        for (final attr in const ['data-src', 'src', 'cover']) {
          final val = el.attributes[attr]?.trim();
          if (isValidCover(val)) return normalizeCover(val!);
        }
        final nestedImg = el.querySelector('img');
        if (nestedImg != null) {
          final dataSrc = nestedImg.attributes['data-src']?.trim();
          if (isValidCover(dataSrc)) return normalizeCover(dataSrc!);
          final src = nestedImg.attributes['src']?.trim();
          if (isValidCover(src)) return normalizeCover(src!);
        }
      }
      final ogImg = document
          .querySelector('meta[property="og:image"]')
          ?.attributes['content']
          ?.trim();
      if (isValidCover(ogImg)) return normalizeCover(ogImg!);
      return null;
    }

    final cover = pickBookCover();

    String? format;
    String? size;
    String? year;
    String? publisher;
    String? language;
    for (final row in document.querySelectorAll('.bookProperty')) {
      final label =
          row.querySelector('.property_label')?.text.trim().toLowerCase() ?? '';
      final value = row.querySelector('.property_value')?.text.trim() ?? '';
      if (row.classes.contains('property_file') ||
          row.classes.contains('property__file') ||
          label.startsWith('file:') ||
          label.startsWith('file：') ||
          label.startsWith('文件') ||
          label.startsWith('格式')) {
        final parts = value.split(RegExp(r'[,，]'));
        final rawFormat = parts.isNotEmpty ? parts[0].trim() : '';
        final match = RegExp(r'^([A-Za-z0-9]{2,8})\b').firstMatch(rawFormat);
        if (match != null) {
          format = match.group(1);
        } else if (rawFormat.isNotEmpty) {
          format = rawFormat;
        }
        size = parts.length > 1 ? parts[1].trim() : null;
      } else if (row.classes.contains('property_year') ||
          label.startsWith('year:') ||
          label.startsWith('year：') ||
          label.startsWith('年份')) {
        year = value;
      } else if (row.classes.contains('property_publisher') ||
          label.startsWith('publisher:') ||
          label.startsWith('publisher：') ||
          label.startsWith('出版社')) {
        publisher = value;
      } else if (row.classes.contains('property_language') ||
          label.startsWith('language:') ||
          label.startsWith('language：') ||
          label.startsWith('语言')) {
        language = value;
      }
    }

    if (format == null || format.isEmpty) {
      for (final extEl in document.querySelectorAll(
          '.dlButton .book-property__extension, .addDownloadedBook .book-property__extension, .book-property__extension')) {
        final candidate = extEl.text.trim();
        if (RegExp(r'^[A-Za-z0-9]{2,8}$').hasMatch(candidate)) {
          format = candidate;
          break;
        }
      }
    }
    if (format == null || format.isEmpty) {
      for (final linkEl in document.querySelectorAll('a[href*="extension="]')) {
        final href = linkEl.attributes['href'];
        if (href == null || href.isEmpty) continue;
        final extParam =
            Uri.tryParse(href)?.queryParameters['extension']?.trim() ?? '';
        if (RegExp(r'^[A-Za-z0-9]{2,8}$').hasMatch(extParam)) {
          format = extParam;
          break;
        }
      }
    }

    // A book page carries several /dl/ ids and some answer 204
    // forever; the visible ones are the live ones, so prefer those.
    final dlHrefs = _extractDownloadLinks(html);
    final dlHref = dlHrefs.isEmpty ? null : dlHrefs.first;

    final info = [
      language,
      format,
      size,
      year,
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');

    final descriptionElement = document.querySelector('#bookDescriptionBox');
    final description = descriptionElement == null
        ? ''
        : html_parser
                .parseFragment(descriptionElement.innerHtml
                    .replaceAll(
                        RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
                    .replaceAll(
                        RegExp(r'</p\s*>', caseSensitive: false), '\n\n'))
                .text
                ?.trim() ??
            '';

    return BookInfoData(
      title: title,
      author: author,
      thumbnail: cover,
      publisher: publisher,
      info: info.isEmpty ? null : info,
      // The book page URL is stable across mirrors; keep the one we
      // actually loaded so re-opens do not loop through dead mirrors.
      link: pageUrl,
      md5: _bookIdFromHref(pageUrl) ?? title,
      format: format ?? '',
      description: description.isEmpty ? null : description,
      mirror: dlHref == null ? null : '$baseUrl$dlHref',
      isFastDownload: false,
    );
  }
}

/// Combined outcome of a fan-out search.
@immutable
class SearchManagerResult {
  final List<BookData> books;

  /// Display names of providers that threw; the UI can mention them while
  /// still showing the surviving results.
  final List<String> failedProviders;

  /// The catalog the returned books came from ('' when several sources
  /// contributed or none found anything). Single value because the chain
  /// stops at the first provider with results.
  final String resultSource;

  const SearchManagerResult(
      {required this.books,
      required this.failedProviders,
      this.resultSource = ''});
}

/// Outcome of resolving a WeLib `/slow_download/` page.
class WelibDownload {
  final String? url;

  /// Human-readable reason WeLib did not offer the file. Null when the
  /// page simply carried no link.
  final String? refusal;

  const WelibDownload({this.url, this.refusal});

  bool get ok => url != null;
}

/// WeLib (`welib.gl` primary + `welib.org` fallback).
///
/// Search pages are protected by `/verify_captcha` (on `welib.gl`) or
/// Cloudflare (on `welib.org`). During multi-source fan-out, WeLib never
/// interrupts other sources with a blocking WebView; instead it records
/// [lastSearchBlocked] and [lastBlockedUrl] so the UI renders a tappable
/// "需验证" chip that opens [ChallengeSolverPage].
class WelibProvider implements SearchProvider {
  WelibProvider({
    Dio? dio,
    List<String>? mirrors,
    MirrorCircuitBreaker? circuitBreaker,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
                headers: _browserHeaders,
              ),
            ),
        _mirrors = mirrors,
        _breaker = circuitBreaker ??
            (mirrors != null
                ? MirrorCircuitBreaker()
                : MirrorCircuitBreaker.instance);

  final Dio _dio;
  final List<String>? _mirrors;
  final MirrorCircuitBreaker _breaker;
  final AppLogger _logger = AppLogger();

  bool lastSearchBlocked = false;
  bool lastSearchFailed = false;
  String? lastBlockedUrl;

  @override
  SearchProviderId get id => SearchProviderId.welib;

  @override
  String get displayName => 'WeLib';

  Future<List<String>> _resolveMirrors() =>
      InstanceManager().enabledUrls(MirrorService.welib);

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    lastSearchBlocked = false;
    lastSearchFailed = false;
    lastBlockedUrl = null;

    if (_breaker.isProviderRateLimited(MirrorService.welib)) {
      throw ProviderRateLimitException(
        service: MirrorService.welib,
        retryAfter:
            _breaker.providerCooldownRemaining(MirrorService.welib) ??
                MirrorCircuitBreaker.defaultRetryAfter,
      );
    }

    final mirrors = _mirrors ?? await _resolveMirrors();
    if (mirrors.isEmpty) {
      lastSearchFailed = true;
      _logger.warning('No attemptable WeLib mirror; not searching',
          tag: 'WelibProvider');
      return const [];
    }

    bool anySucceeded = false;
    for (final mirror in mirrors) {
      final hostKey = mirrorAuthorityForUrl(mirror);
      if (_breaker.isOpen(MirrorService.welib, hostKey)) {
        continue;
      }
      try {
        final searchUrl = '$mirror/search${_queryString(query)}';
        final page = await _fetchPage(
          searchUrl,
          allowVisibleFallback: query.allowVisibleFallback,
        );
        if (page.status == 429) {
          throw ProviderRateLimitException(
            service: MirrorService.welib,
            retryAfter:
                _breaker.providerCooldownRemaining(MirrorService.welib) ??
                    MirrorCircuitBreaker.parseRetryAfter(page.retryAfter),
            mirrorUrl: mirror,
          );
        }
        if (page.challengeBlocked) {
          lastSearchBlocked = true;
          lastBlockedUrl ??= searchUrl;
          continue;
        }
        final html = page.html;
        if (html == null) continue;
        anySucceeded = true;
        _breaker.recordSuccess(MirrorService.welib, hostKey);
        final books = parseResults(html, mirror);
        if (books.isNotEmpty) return books;
      } on ProviderRateLimitException {
        rethrow;
      } catch (e) {
        if (MirrorCircuitBreaker.isTripWorthyError(e)) {
          _breaker.recordFailure(
            MirrorService.welib,
            hostKey,
            reason: e.toString(),
          );
        }
        _logger.warning('WeLib mirror failed, trying next',
            tag: 'WelibProvider', error: e, metadata: {'mirror': mirror});
      }
    }
    if (!anySucceeded && !lastSearchBlocked) {
      lastSearchFailed = true;
    }
    _logger.warning('All WeLib mirrors failed for this search',
        tag: 'WelibProvider');
    return const [];
  }

  Future<String?> _fetchHtml(String url) async => (await _fetchPage(url)).html;

  Future<
      ({
        String? html,
        int? status,
        String? retryAfter,
        bool challengeBlocked,
      })> _fetchPage(String url, {bool allowVisibleFallback = true}) async {
    final cached = ChallengeHtmlCache.get(url);
    if (cached != null) {
      _logger.debug('Using cached challenge HTML',
          tag: 'WelibProvider', metadata: {'url': url});
      return (
        html: cached,
        status: 200,
        retryAfter: null,
        challengeBlocked: false,
      );
    }

    final noRedirect = Options(
      validateStatus: (_) => true,
      followRedirects: false,
      maxRedirects: 0,
    );
    final hostKey = mirrorAuthorityForUrl(url);

    final Response<String> response;
    try {
      response = await _dio.get<String>(url, options: noRedirect);
    } catch (e) {
      if (MirrorCircuitBreaker.isTripWorthyError(e)) {
        _breaker.recordFailure(
          MirrorService.welib,
          hostKey,
          reason: e.toString(),
        );
      }
      _logger.warning('WeLib request failed', tag: 'WelibProvider', error: e);
      return (
        html: null,
        status: null,
        retryAfter: null,
        challengeBlocked: false,
      );
    }

    final status = response.statusCode;
    final body = response.data ?? '';
    if (status == 429) {
      final retryAfter = response.headers.value('retry-after');
      _breaker.recordRateLimit(
        MirrorService.welib,
        retryAfterHeader: retryAfter,
      );
      return (
        html: null,
        status: status,
        retryAfter: retryAfter,
        challengeBlocked: false,
      );
    }
    if (status == 517) {
      _breaker.recordFailure(
        MirrorService.welib,
        hostKey,
        reason: 'HTTP 517',
      );
      return (
        html: null,
        status: status,
        retryAfter: null,
        challengeBlocked: false,
      );
    }
    if (!_isChallengeResponse(response, body)) {
      final ok = status != null && status >= 200 && status < 300;
      return (
        html: ok ? body : null,
        status: status,
        retryAfter: null,
        challengeBlocked: false,
      );
    }

    if (!WebviewChallengeSolver.isSupported) {
      _logger.warning('WeLib requires captcha/Cloudflare and no solver is available',
          tag: 'WelibProvider', metadata: {'url': url});
      return (
        html: null,
        status: status,
        retryAfter: null,
        challengeBlocked: true,
      );
    }
    final html = await WebviewChallengeSolver.fetchHtmlAfterChallenge(
      url,
      allowVisibleFallback: allowVisibleFallback,
    );
    final usable = WebviewChallengeSolver.isUsableHtml(html);
    return (
      html: usable ? html : null,
      status: status,
      retryAfter: null,
      challengeBlocked: !usable,
    );
  }

  String _queryString(SearchQuery query) {
    final params = <String, String>{'q': query.text};
    if (query.page > 1) params['page'] = query.page.toString();
    return '?${params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
  }

  bool _isChallengeResponse(Response<String> response, String html) {
    if (response.headers.value('cf-mitigated')?.toLowerCase() == 'challenge') {
      return true;
    }

    final status = response.statusCode ?? 0;
    final location = (response.headers.value('location') ?? '').toLowerCase();
    if (status >= 300 &&
        status < 400 &&
        (location.contains('/verify_captcha') || location.contains('captcha'))) {
      return true;
    }

    if (response.realUri.path.toLowerCase().contains('/verify_captcha')) {
      return true;
    }

    final lower = html.toLowerCase();
    if (lower.isEmpty) return false;
    if (lower.contains('verify you are human') ||
        lower.contains('/verify_captcha')) {
      return true;
    }
    if (status != 403 && status != 429 && status != 503) return false;

    const markers = [
      'just a moment',
      'attention required',
      'challenges.cloudflare.com',
      'cf-browser-verification',
    ];
    return markers.any(lower.contains);
  }

  /// Parses WeLib `.book-card` search result items.
  List<BookData> parseResults(String html, String baseUrl) {
    final document = html_parser.parse(html);
    final books = <BookData>[];

    for (final card in document.querySelectorAll('.book-card')) {
      final link = card.querySelector('a[href^="/md5/"]');
      final href = link?.attributes['href'];
      if (href == null || href.isEmpty) continue;

      final img = card.querySelector('img');
      final title = _firstNonEmpty([
        link?.querySelector('h2')?.text,
        link?.text,
        img?.attributes['data-title'],
      ]);
      if (title == null) continue;

      final author = _firstNonEmpty([
        card.querySelector('a[href^="/search?q="]')?.text,
        img?.attributes['data-author'],
      ]);

      final metadata = card
              .querySelector('div.overflow-x-auto.whitespace-nowrap')
              ?.children
              .where((element) => element.localName == 'span')
              .map((element) =>
                  element.text.replaceFirst(RegExp(r'^\s*·\s*'), '').trim())
              .where((value) => value.isNotEmpty)
              .toList() ??
          const <String>[];
      final language = metadata
          .skip(1)
          .map(bookLanguageName)
          .whereType<String>()
          .firstOrNull;
      final info = [
        if (language != null) language,
        if (metadata.isNotEmpty) metadata.first.toUpperCase(),
        ...metadata.skip(1).where((value) => bookLanguageName(value) == null),
      ].join(', ');

      books.add(BookData(
        title: title,
        author: author,
        thumbnail: img?.attributes['data-src'] ?? img?.attributes['src'],
        link: href.startsWith('http') ? href : '$baseUrl$href',
        md5: _bookIdFromHref(href) ?? href,
        publisher: null,
        info: info.isEmpty ? null : info,
      ));
    }
    return books;
  }

  String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      final trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }

  String? _bookIdFromHref(String href) =>
      RegExp(r'/md5/([0-9a-fA-F]{32})').firstMatch(href)?.group(1);

  Future<BookInfoData?> bookInfo(String url) async {
    final mirrors = _mirrors ?? await _resolveMirrors();
    final id = _bookIdFromHref(url);
    if (id == null) return null;

    for (final mirror in mirrors) {
      try {
        final pageUrl = '$mirror/md5/$id';
        final html = await _fetchHtml(pageUrl);
        if (html == null) continue;
        final data = parseBookPage(html, mirror, pageUrl);
        if (data != null) return data;
      } catch (e) {
        _logger.warning('WeLib book page failed, trying next mirror',
            tag: 'WelibProvider', error: e, metadata: {'mirror': mirror});
      }
    }
    return null;
  }

  BookInfoData? parseBookPage(String html, String baseUrl, String pageUrl) {
    final document = html_parser.parse(html);

    final title = document.querySelector('h1')?.text.trim() ?? '';
    if (title.isEmpty) return null;

    final id = _bookIdFromHref(pageUrl) ?? title;

    String? format;
    String? size;
    final pageTitle = document.querySelector('title')?.text ?? '';
    final meta = RegExp(r'\(\s*([A-Za-z0-9]+)\s*,\s*([\d.]+\s*[KMGT]?B)\s*\)')
        .firstMatch(pageTitle);
    if (meta != null) {
      format = meta.group(1);
      size = meta.group(2);
    }

    final cover = document
        .querySelector('meta[property="og:image"]')
        ?.attributes['content'];

    final description = document
        .querySelector('meta[name="description"]')
        ?.attributes['content'];
    final author =
        description != null && description.contains('Downloaded from')
            ? description.split('Downloaded from').first.trim()
            : null;

    String? language;
    String? publisher;
    for (final row in document.querySelectorAll('div')) {
      final text = row.text;
      if (text.length > 200) continue;
      final lower = text.toLowerCase();
      if (lower.startsWith('language') && language == null) {
        language = text
            .replaceFirst(RegExp(r'^language', caseSensitive: false), '')
            .trim();
      }
      if (lower.startsWith('publisher') && publisher == null) {
        publisher = text
            .replaceFirst(RegExp(r'^publisher', caseSensitive: false), '')
            .trim();
      }
    }

    final slowDownload = document
            .querySelector('a[href^="/slow_download/"]')
            ?.attributes['href'] ??
        '/slow_download/$id/0/0';

    final info = [
      language,
      format,
      size,
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');

    return BookInfoData(
      title: title,
      author: (author == null || author.isEmpty) ? 'Unknown' : author,
      thumbnail: cover,
      publisher: publisher,
      info: info.isEmpty ? null : info,
      link: pageUrl,
      md5: id,
      format: format?.toLowerCase() ?? 'epub',
      description: null,
      mirror: slowDownload.startsWith('http')
          ? slowDownload
          : '$baseUrl$slowDownload',
      isFastDownload: false,
    );
  }

  Future<WelibDownload> resolveDownload(String pageUrl) async {
    final page = await _fetchPage(pageUrl);
    if (page.html == null) {
      if (page.status == 429) {
        return const WelibDownload(
          refusal: 'WeLib is rate-limiting downloads right now. '
              'Wait a few minutes and try again.',
        );
      }
      if (page.challengeBlocked || page.status == 403 || page.status == 503) {
        return const WelibDownload(
          refusal: 'WeLib did not let this client through its bot check. '
              'Try again, or open the book in the app browser.',
        );
      }
      return const WelibDownload();
    }

    final md5 = RegExp(r'/slow_download/([0-9a-fA-F]{32})')
        .firstMatch(pageUrl)
        ?.group(1);
    final origin = Uri.tryParse(pageUrl)?.origin ?? '';
    final document = html_parser.parse(page.html!);

    final partnerHref = document
        .querySelector('a.js-partner-download-link[href]')
        ?.attributes['href'];
    if (partnerHref != null && partnerHref.isNotEmpty) {
      return WelibDownload(
        url: partnerHref.startsWith('http')
            ? partnerHref
            : '$origin$partnerHref',
      );
    }

    for (final a in document.querySelectorAll('a[href]')) {
      final href = a.attributes['href'] ?? '';
      if (_isBookDownloadLink(href, md5)) {
        return WelibDownload(
          url: href.startsWith('http') ? href : '$origin$href',
        );
      }
    }
    return const WelibDownload();
  }

  bool _isBookDownloadLink(String href, String? md5) {
    final lower = href.toLowerCase();
    if (RegExp(r'\.(epub|pdf|mobi|azw3?|fb2|djvu|cbr|cbz|zip)(\?|$)')
        .hasMatch(lower)) {
      return true;
    }
    if (md5 == null || !href.contains(md5)) return false;
    return lower.contains('/fast_download/') ||
        lower.contains('/auto_download/');
  }
}

/// Fan-out search across the enabled providers, merging and de-duplicating
/// results. One provider failing never takes the rest down.
class SearchManager {
  static const Set<SearchProviderId> lightNovelProviders = {
    SearchProviderId.wenku8,
    SearchProviderId.copymanga,
    SearchProviderId.sfacg,
    SearchProviderId.novelia,
    SearchProviderId.linovelib,
  };

  static const Set<SearchProviderId> webNovelProviders = {
    SearchProviderId.ixdzs8,
    SearchProviderId.xbiqugeInfo,
    SearchProviderId.quanben,
    SearchProviderId.dingdian888,
    SearchProviderId.sudugu,
    SearchProviderId.shuhaige,
  };

  /// Default enabled sources for fresh installs: only sources verified
  /// end-to-end (search -> detail -> full download) default ON.
  static const Set<SearchProviderId> defaultEnabledProviders = {
    SearchProviderId.zlibrary,
    SearchProviderId.libgen,
    SearchProviderId.copymanga,
    SearchProviderId.sfacg,
    SearchProviderId.xbiqugeInfo,
    SearchProviderId.quanben,
  };

  SearchManager({
    MyLibraryDb? database,
    List<SearchProvider>? providers,
    MirrorCircuitBreaker? circuitBreaker,
  })  : _database = database ?? MyLibraryDb.instance,
        _providers = providers ??
            [
              ZlibraryProvider(),
              LibgenProvider(),
              HaodooProvider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('haodoo'),
              ),
              KgbookProvider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('kgbook'),
              ),
              Ixdzs8Provider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('ixdzs8'),
              ),
              WelibProvider(),
              YabookProvider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('yabook'),
              ),
              CopyMangaNovelProvider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('copymanga'),
              ),
              NoveliaProvider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('novelia'),
              ),
              Wenku8Provider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('wenku8'),
              ),
              SfacgProvider(
                baseUrl: InstanceManager().effectiveDirectSiteUrl('sfacg'),
              ),
              WebNovelHtmlProvider(
                id: SearchProviderId.linovelib,
                displayName: '哔哩轻小说',
                defaultBaseUrl: 'https://www.linovelib.com',
                searchPath: '/S6/',
                queryParam: 'searchkey',
                usePost: true,
                isLightNovel: true,
                baseUrl: InstanceManager().effectiveDirectSiteUrl('linovelib'),
              ),
              WebNovelHtmlProvider(
                id: SearchProviderId.xbiqugeInfo,
                displayName: '笔趣阁',
                defaultBaseUrl: 'https://www.xbiquge.info',
                searchPath: '/search.php',
                queryParam: 'q',
                baseUrl:
                    InstanceManager().effectiveDirectSiteUrl('xbiqugeInfo'),
              ),
              WebNovelHtmlProvider(
                id: SearchProviderId.quanben,
                displayName: '全本小说网',
                defaultBaseUrl: 'https://www.quanben.io',
                searchPath: '/index.php?c=book&a=search',
                queryParam: 'keywords',
                baseUrl: InstanceManager().effectiveDirectSiteUrl('quanben'),
              ),
              WebNovelHtmlProvider(
                id: SearchProviderId.dingdian888,
                displayName: '顶点小说',
                defaultBaseUrl: 'https://www.dingdian888.com',
                searchPath: '/s.php',
                queryParam: 's',
                usePost: true,
                baseUrl:
                    InstanceManager().effectiveDirectSiteUrl('dingdian888'),
              ),
              WebNovelHtmlProvider(
                id: SearchProviderId.sudugu,
                displayName: '速读谷',
                defaultBaseUrl: 'https://www.sudugu.cc',
                searchPath: '/modules/article/search.php',
                queryParam: 'searchkey',
                baseUrl: InstanceManager().effectiveDirectSiteUrl('sudugu'),
              ),
              WebNovelHtmlProvider(
                id: SearchProviderId.shuhaige,
                displayName: '书海阁',
                defaultBaseUrl: 'https://www.shuhaige.net',
                searchPath: '/search.html',
                queryParam: 'searchkey',
                usePost: true,
                extraPostData: const {'searchtype': 'all'},
                extraHeaders: const {'Cookie': "waf_sc=''; HMACCOUNT=''"},
                baseUrl: InstanceManager().effectiveDirectSiteUrl('shuhaige'),
              ),
            ],
        _breaker = circuitBreaker ?? MirrorCircuitBreaker.instance;

  final MyLibraryDb _database;
  final List<SearchProvider> _providers;
  final MirrorCircuitBreaker _breaker;

  static const _providerPrefsKey = 'searchProviders';

  static MirrorService? _serviceForProvider(SearchProviderId id) {
    switch (id) {
      case SearchProviderId.libgen:
        return MirrorService.libgen;
      case SearchProviderId.zlibrary:
        return MirrorService.zlibrary;
      case SearchProviderId.welib:
        return MirrorService.welib;
      case SearchProviderId.haodoo:
      case SearchProviderId.kgbook:
      case SearchProviderId.ixdzs8:
      case SearchProviderId.yabook:
      case SearchProviderId.copymanga:
      case SearchProviderId.novelia:
      case SearchProviderId.wenku8:
      case SearchProviderId.sfacg:
      case SearchProviderId.linovelib:
      case SearchProviderId.xbiqugeInfo:
      case SearchProviderId.quanben:
      case SearchProviderId.dingdian888:
      case SearchProviderId.sudugu:
      case SearchProviderId.shuhaige:
        return null;
    }
  }

  /// Which providers the user enabled in settings. Defaults to
  /// [defaultEnabledProviders] (WeLib defaults off).
  Future<Set<SearchProviderId>> enabledProviders() async {
    try {
      final stored = await _database.getPreference(_providerPrefsKey);
      final ids = (stored as String).split(',');
      final resolved = ids
          .map((id) =>
              SearchProviderId.values.where((v) => v.name == id).firstOrNull)
          .whereType<SearchProviderId>()
          .toSet();
      return resolved.isEmpty && ids.contains('annasArchive')
          ? Set<SearchProviderId>.from(defaultEnabledProviders)
          : resolved;
    } catch (_) {
      return Set<SearchProviderId>.from(defaultEnabledProviders);
    }
  }

  Future<void> setProviderEnabled(SearchProviderId id, bool enabled) async {
    final current = await enabledProviders();
    if (enabled) {
      current.add(id);
    } else {
      // The app needs at least one source to search.
      if (current.length == 1) return;
      current.remove(id);
    }
    await _database.savePreference(
        _providerPrefsKey, current.map((p) => p.name).join(','));
  }

  /// Concurrent streaming fan-out across enabled providers.
  ///
  /// As soon as each provider responds, its deduplicated results are emitted
  /// immediately. When [SearchQuery.syncTraditionalSimplified] is enabled, an
  /// alternate Simplified/Traditional query is issued ONLY when a provider's
  /// primary query succeeded and that provider is not in HTTP 429 cooldown.
  Stream<SearchStreamUpdate> searchStream(SearchQuery query) {
    final controller = StreamController<SearchStreamUpdate>();
    unawaited(_runStreamingSearch(query, controller));
    return controller.stream;
  }

  Future<void> _runStreamingSearch(
    SearchQuery query,
    StreamController<SearchStreamUpdate> controller,
  ) async {
    try {
      final enabled = await enabledProviders();
      final active = _providers
          .where((p) => query.source == null
              ? enabled.contains(p.id)
              : p.id == query.source)
          .toList();

      if (active.isEmpty) {
        if (!controller.isClosed) {
          controller.add(const SearchStreamUpdate(
            books: [],
            providerStatuses: {},
            failedProviders: [],
            isComplete: true,
          ));
        }
        return;
      }

      final preferredIds = switch (query.content) {
        'light_novel' => lightNovelProviders,
        'web_novel' => webNovelProviders,
        _ => const <SearchProviderId>{},
      };
      if (preferredIds.isNotEmpty) {
        active.sort((a, b) {
          final pa = preferredIds.contains(a.id) ? 0 : 1;
          final pb = preferredIds.contains(b.id) ? 0 : 1;
          return pa.compareTo(pb);
        });
      }
      final preferredSourceNames = {
        for (final p in active)
          if (preferredIds.contains(p.id)) p.displayName,
      };

      final logger = AppLogger();
      logger.info('Streaming search across sources', tag: 'SearchManager', metadata: {
        'query': query.text,
        'syncS2T': query.syncTraditionalSimplified,
        'providers': [for (final p in active) p.displayName],
      });

      final altQueryText = query.syncTraditionalSimplified
          ? ChineseScriptConverter.alternateQuery(query.text)
          : null;

      final statuses = <String, ProviderSearchStatus>{
        for (final p in active)
          p.id.name: ProviderSearchStatus(
            providerId: p.id.name,
            displayName: p.displayName,
            phase: ProviderSearchPhase.searching,
          ),
      };
      final rawBooks = <BookData>[];
      final failed = <String>[];
      final resultSources = <String>{};
      String? usedAlternateQuery;

      Timer? throttleTimer;
      bool pendingEmit = false;

      void emitNow({bool isComplete = false}) {
        if (controller.isClosed) return;
        final deduped = _dedupe(
          rawBooks,
          queryText: query.text,
          preferredSources: preferredSourceNames,
          sort: query.filtersEnabled ? query.sort : '',
        );
        final sourceLabel =
            resultSources.length == 1 ? resultSources.first : '';
        controller.add(SearchStreamUpdate(
          books: deduped,
          providerStatuses: Map<String, ProviderSearchStatus>.unmodifiable(
              Map.of(statuses)),
          failedProviders: List<String>.unmodifiable(List.of(failed)),
          isComplete: isComplete,
          resultSource: sourceLabel,
          usedAlternateScriptQuery: usedAlternateQuery,
        ));
      }

      void emit({bool isComplete = false}) {
        if (controller.isClosed) return;
        if (isComplete || query.emitThrottle <= Duration.zero) {
          throttleTimer?.cancel();
          throttleTimer = null;
          pendingEmit = false;
          emitNow(isComplete: isComplete);
          return;
        }
        if (throttleTimer != null) {
          pendingEmit = true;
          return;
        }
        emitNow(isComplete: false);
        throttleTimer = Timer(query.emitThrottle, () {
          throttleTimer = null;
          if (pendingEmit && !controller.isClosed) {
            pendingEmit = false;
            emitNow(isComplete: false);
          }
        });
      }

      emitNow(isComplete: false);

      Object? explicitError;
      final providerQuery =
          query.source == null ? query.copyWith(allowVisibleFallback: false) : query;

      Future<void> runProvider(SearchProvider provider) async {
        final primary = await _searchOne(provider, providerQuery, logger);
        if (primary.error != null) {
          final err = primary.error!;
          if (err is ProviderRateLimitException) {
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.rateLimited,
              error: err,
              retryAfter: err.retryAfter,
            );
          } else if (err is NetworkError &&
              err.type == NetworkErrorType.cloudflareBlock &&
              err.blockedUrl != null) {
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.challengeRequired,
              error: err,
              blockedUrl: err.blockedUrl,
            );
          } else {
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.failed,
              error: err,
            );
          }
          failed.add(provider.displayName);
          if (query.source != null) {
            explicitError = err;
            return;
          }
          emit(isComplete: false);
          return;
        }

        if (primary.books.isEmpty && provider is WelibProvider) {
          if (provider.lastSearchBlocked) {
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.challengeRequired,
              blockedUrl: provider.lastBlockedUrl,
            );
            failed.add(provider.displayName);
            emit(isComplete: false);
            return;
          }
          if (provider.lastSearchFailed) {
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.failed,
            );
            failed.add(provider.displayName);
            emit(isComplete: false);
            return;
          }
        }
        if (primary.books.isEmpty && provider is Ixdzs8Provider) {
          if (provider.lastSearchBlocked) {
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.challengeRequired,
              blockedUrl: provider.lastBlockedUrl,
            );
            failed.add(provider.displayName);
            emit(isComplete: false);
            return;
          }
          if (provider.lastSearchFailed) {
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.failed,
            );
            failed.add(provider.displayName);
            emit(isComplete: false);
            return;
          }
        }

        if (primary.books.isNotEmpty) {
          rawBooks.addAll(primary.books);
          resultSources.add(provider.displayName);
        }
        statuses[provider.id.name] = ProviderSearchStatus(
          providerId: provider.id.name,
          displayName: provider.displayName,
          phase: ProviderSearchPhase.completed,
          resultCount: primary.books.length,
        );
        emit(isComplete: false);

        // S2T safeguard: run alternate script query only after primary succeeded
        // and only when this source is not in HTTP 429 cooldown. Haodoo matches
        // both scripts natively and KGbook normalizes to Simplified Chinese.
        // Simplified-only Chinese web-novel sites (especially dingdian888 with
        // its 15s search cooldown) only need the alternate script query when
        // the primary query returned 0 results (e.g. user typed Traditional).
        final service = _serviceForProvider(provider.id);
        final handlesScriptsNatively = provider.id == SearchProviderId.haodoo ||
            provider.id == SearchProviderId.kgbook ||
            provider.id == SearchProviderId.ixdzs8 ||
            provider.id == SearchProviderId.yabook;
        final altOnlyWhenEmpty =
            provider.id == SearchProviderId.dingdian888 ||
                provider.id == SearchProviderId.xbiqugeInfo ||
                provider.id == SearchProviderId.quanben ||
                provider.id == SearchProviderId.sudugu ||
                provider.id == SearchProviderId.shuhaige ||
                provider.id == SearchProviderId.sfacg ||
                provider.id == SearchProviderId.wenku8 ||
                provider.id == SearchProviderId.novelia;
        if (altQueryText != null &&
            !handlesScriptsNatively &&
            (!altOnlyWhenEmpty || primary.books.isEmpty) &&
            (service == null || !_breaker.isProviderRateLimited(service))) {
          final altOutcome = await _searchOne(
            provider,
            providerQuery.copyWith(text: altQueryText),
            logger,
          );
          if (altOutcome.error == null && altOutcome.books.isNotEmpty) {
            rawBooks.addAll(altOutcome.books);
            resultSources.add(provider.displayName);
            usedAlternateQuery = altQueryText;
            statuses[provider.id.name] = ProviderSearchStatus(
              providerId: provider.id.name,
              displayName: provider.displayName,
              phase: ProviderSearchPhase.completed,
              resultCount: primary.books.length + altOutcome.books.length,
            );
            emit(isComplete: false);
          }
        }
      }

      final maxConc = query.maxConcurrency;
      if (maxConc != null && maxConc > 0 && active.length > maxConc) {
        var nextIndex = 0;
        Future<void> worker() async {
          while (nextIndex < active.length) {
            final provider = active[nextIndex++];
            await runProvider(provider);
            // Yield briefly so touch events can be processed on single-core CPUs.
            await Future<void>.delayed(Duration.zero);
          }
        }

        await Future.wait([for (var i = 0; i < maxConc; i++) worker()]);
      } else {
        await Future.wait([for (final p in active) runProvider(p)]);
      }
      throttleTimer?.cancel();
      throttleTimer = null;

      if (query.source != null && explicitError != null) {
        if (!controller.isClosed) {
          controller.addError(explicitError!);
        }
        return;
      }

      logger.info('Search finished', tag: 'SearchManager', metadata: {
        'results': _dedupe(rawBooks).length,
        'failed': failed,
        'sources': resultSources.toList(),
      });
      emit(isComplete: true);
    } finally {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  }

  /// Drains [searchStream] to completion and returns the combined result.
  Future<SearchManagerResult> search(SearchQuery query) async {
    SearchStreamUpdate? finalUpdate;
    await for (final update in searchStream(query)) {
      finalUpdate = update;
    }
    if (finalUpdate == null) {
      return const SearchManagerResult(books: [], failedProviders: []);
    }
    return SearchManagerResult(
      books: finalUpdate.books,
      failedProviders: finalUpdate.failedProviders,
      resultSource: finalUpdate.resultSource,
    );
  }

  Future<_Outcome> _searchOne(
      SearchProvider provider, SearchQuery query, AppLogger logger) async {
    try {
      final books = await provider.search(query);
      logger.info('${provider.displayName} returned ${books.length} books',
          tag: 'SearchManager');
      // Stamp every result with its catalog so the UI can show where
      // each book came from.
      final language =
          query.filtersEnabled ? bookLanguageName(query.language) : null;
      final tagged = books
          .where((book) =>
              language == null || bookLanguageName(book.info) == language)
          .map((b) => b.copyWith(source: provider.displayName))
          .toList();
      return _Outcome(provider, tagged, null);
    } catch (e) {
      logger.warning('${provider.displayName} search failed',
          tag: 'SearchManager', error: e);
      return _Outcome(provider, const <BookData>[], e);
    }
  }

  /// Deduplicates by MD5, normalized (title, author, format) across sources,
  /// and link fallback; stably sorts by relevance when [queryText] is non-empty.
  List<BookData> _dedupe(
    List<BookData> books, {
    String queryText = '',
    bool convertToSimplified = false,
    Set<String> preferredSources = const {},
    String sort = '',
  }) {
    return SearchResultRanker.dedupeAndRank(
      books,
      queryText: queryText,
      convertToSimplified: convertToSimplified,
      preferredSources: preferredSources,
      sort: sort,
    );
  }
}

@immutable
class _Outcome {
  final SearchProvider provider;
  final List<BookData> books;
  final Object? error;

  const _Outcome(this.provider, this.books, this.error);
}
