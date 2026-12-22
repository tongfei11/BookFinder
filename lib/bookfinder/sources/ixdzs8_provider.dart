// Package imports:
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';
import 'package:openlib/core/book_models.dart' show BookData, BookInfoData;
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart'
    show SearchProvider, SearchProviderId, SearchQuery;
import 'package:openlib/services/webview_challenge_solver.dart';

/// Whole-book Chinese web-novel provider backed by `ixdzs8.com` (爱下电子书).
///
/// Downloads full `.zip` novel archives (e.g. `https://down7.ixdzs8.com/<id>.zip`),
/// which [DownloadManager] automatically unzips into clean `.txt` files.
class Ixdzs8Provider implements SearchProvider {
  Ixdzs8Provider({
    Dio? dio,
    String baseUrl = defaultBaseUrl,
    String downloadBaseUrl = defaultDownloadBaseUrl,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 18),
                headers: _defaultHeaders,
              ),
            ),
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _downloadBaseUrl = downloadBaseUrl.endsWith('/')
            ? downloadBaseUrl.substring(0, downloadBaseUrl.length - 1)
            : downloadBaseUrl;

  static const String defaultBaseUrl = 'https://ixdzs8.com';
  static const String defaultDownloadBaseUrl = 'https://down7.ixdzs8.com';
  static const String _visitorCookie = '__cn_v=ix26_k7m9p3w8';

  static const Map<String, String> _defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36',
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
    'Cookie': _visitorCookie,
  };

  static final RegExp _bookIdRe = RegExp(r'/read/(\d+)');
  static final RegExp _challengeTokenRe =
      RegExp(r'''(?:let|var|const)\s+token\s*=\s*["']([^"']+)["']''',
          caseSensitive: false);
  static final RegExp _zipUrlRe = RegExp(
    r'https?://down\d*\.ixdzs8\.com/\d+\.zip',
    caseSensitive: false,
  );

  final Dio _dio;
  final String _baseUrl;
  final String _downloadBaseUrl;
  final AppLogger _logger = AppLogger();

  bool lastSearchBlocked = false;
  bool lastSearchFailed = false;
  String? lastBlockedUrl;

  @override
  SearchProviderId get id => SearchProviderId.ixdzs8;

  @override
  String get displayName => '爱下电子书';

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    lastSearchBlocked = false;
    lastSearchFailed = false;
    lastBlockedUrl = null;

    if (query.isEmpty || query.page > 1) return const [];
    if (query.filtersEnabled &&
        query.language.isNotEmpty &&
        query.language.toLowerCase() != 'zh') {
      return const [];
    }

    final rawTerm = [
      if (query.text.trim().isNotEmpty) query.text.trim(),
      if (query.author.trim().isNotEmpty) query.author.trim(),
    ].join(' ').trim();
    if (rawTerm.isEmpty) return const [];

    final term = ChineseScriptConverter.toSimplified(rawTerm);
    final searchUrl = '$_baseUrl/bsearch?q=${Uri.encodeQueryComponent(term)}';
    final fetched = await _fetchPage(
      searchUrl,
      allowVisibleFallback: query.allowVisibleFallback,
    );
    if (fetched.blocked) {
      lastSearchBlocked = true;
      lastBlockedUrl = searchUrl;
      return const [];
    }
    final html = fetched.html;
    if (html == null || html.isEmpty) {
      lastSearchFailed = true;
      return const [];
    }
    return parseSearchResults(html);
  }

  Future<({String? html, bool blocked})> _fetchPage(
    String url, {
    bool allowVisibleFallback = true,
  }) async {
    final cached = ChallengeHtmlCache.get(url);
    if (cached != null && cached.isNotEmpty) {
      return (html: cached, blocked: false);
    }

    String? cookies = _visitorCookie;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _dio.get<String>(
          url,
          options: Options(
            validateStatus: (_) => true,
            headers: {
              ..._defaultHeaders,
              if (cookies != null) 'Cookie': cookies,
              'Referer': '$_baseUrl/',
            },
          ),
        );
        final status = response.statusCode ?? 0;
        final body = response.data ?? '';

        if (status == 200 && !_isChallengeMarkup(body)) {
          return (html: body, blocked: false);
        }

        if (status == 200 && _isChallengeMarkup(body)) {
          final token = _challengeTokenRe.firstMatch(body)?.group(1);
          if (token != null && token.isNotEmpty && attempt == 0) {
            final uri = Uri.parse(url);
            final challengeUri = uri.replace(
              queryParameters: {
                ...uri.queryParameters,
                'challenge': token,
              },
            );
            final setCookies = response.headers['set-cookie'] ?? const [];
            cookies = _mergeCookies(cookies, setCookies);
            final challengeRes = await _dio.get<String>(
              challengeUri.toString(),
              options: Options(
                validateStatus: (_) => true,
                headers: {
                  ..._defaultHeaders,
                  if (cookies != null) 'Cookie': cookies,
                  'Referer': url,
                },
              ),
            );
            final moreCookies = challengeRes.headers['set-cookie'] ?? const [];
            cookies = _mergeCookies(cookies, moreCookies);
            continue;
          }
        }

        if (status == 403 || status == 503 || _isChallengeMarkup(body)) {
          if (!WebviewChallengeSolver.isSupported) {
            return (html: null, blocked: true);
          }
          final html = await WebviewChallengeSolver.fetchHtmlAfterChallenge(
            url,
            allowVisibleFallback: allowVisibleFallback,
          );
          if (WebviewChallengeSolver.isUsableHtml(html)) {
            return (html: html, blocked: false);
          }
          return (html: null, blocked: true);
        }

        return (html: null, blocked: false);
      } catch (e) {
        _logger.warning('Ixdzs8 request failed',
            tag: 'Ixdzs8Provider', error: e, metadata: {'url': url});
        return (html: null, blocked: false);
      }
    }
    return (html: null, blocked: true);
  }

  static bool _isChallengeMarkup(String html) {
    if (!_challengeTokenRe.hasMatch(html)) return false;
    return html.contains('challenge=') ||
        html.contains('正在进行安全验证') ||
        html.contains('正在進行安全驗證');
  }

  static String? _mergeCookies(String? existing, List<String> setCookies) {
    final map = <String, String>{};
    if (existing != null) {
      for (final part in existing.split(';')) {
        final eq = part.indexOf('=');
        if (eq > 0) {
          map[part.substring(0, eq).trim()] = part.substring(eq + 1).trim();
        }
      }
    }
    for (final header in setCookies) {
      final pair = header.split(';').first;
      final eq = pair.indexOf('=');
      if (eq > 0) {
        map[pair.substring(0, eq).trim()] = pair.substring(eq + 1).trim();
      }
    }
    if (map.isEmpty) return null;
    return map.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }

  @visibleForTesting
  List<BookData> parseSearchResults(String html) {
    final document = html_parser.parse(html);
    final results = <BookData>[];
    final seen = <String>{};

    for (final item in document.querySelectorAll('li.burl')) {
      final titleAnchor = item.querySelector('.bname a[href]') ??
          item.querySelector('a[href*="/read/"]');
      final rawHref = titleAnchor?.attributes['href']?.trim() ??
          item.attributes['data-url']?.trim() ??
          '';
      final bookId = extractBookId(rawHref);
      if (bookId == null || !seen.add(bookId)) continue;

      final title = titleAnchor?.text.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
      if (title.isEmpty) continue;

      final author = item
          .querySelector('.bauthor a, .bauthor')
          ?.text
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final coverRaw = item.querySelector('img')?.attributes['src']?.trim();
      final cover = (coverRaw != null && coverRaw.isNotEmpty)
          ? Uri.parse('$_baseUrl/').resolve(coverRaw).toString()
          : null;

      results.add(BookData(
        title: title,
        author: (author == null || author.isEmpty) ? null : author,
        thumbnail: cover,
        link: '$_baseUrl/read/$bookId/',
        md5: 'ixdzs8_$bookId',
        publisher: '爱下电子书',
        info: 'Chinese, TXT',
      ));
    }
    return results;
  }

  static String? extractBookId(String urlOrPath) =>
      _bookIdRe.firstMatch(urlOrPath)?.group(1);

  Future<BookInfoData?> bookInfo(String url) async {
    final bookId = extractBookId(url);
    if (bookId == null) return null;

    final pageUrl = '$_baseUrl/read/$bookId/';
    final fetched = await _fetchPage(pageUrl, allowVisibleFallback: true);
    if (fetched.html != null && fetched.html!.isNotEmpty) {
      final parsed = parseBookPage(fetched.html!, pageUrl, bookId);
      if (parsed != null) return parsed;
    }

    // Fallback: verify direct ZIP archive availability even if the HTML page
    // was blocked by WAF.
    final fallbackZip = '$_downloadBaseUrl/$bookId.zip';
    try {
      final head = await _dio.head<void>(
        fallbackZip,
        options: Options(validateStatus: (_) => true),
      );
      if (head.statusCode == 200) {
        return BookInfoData(
          title: '爱下小说 #$bookId',
          author: 'Unknown',
          thumbnail: null,
          publisher: '爱下电子书',
          info: 'Chinese, TXT',
          link: pageUrl,
          md5: 'ixdzs8_$bookId',
          format: 'txt',
          description: null,
          mirror: fallbackZip,
          isFastDownload: true,
        );
      }
    } catch (_) {
      // Ignore fallback probe failure.
    }
    return null;
  }

  @visibleForTesting
  BookInfoData? parseBookPage(String html, String pageUrl, String bookId) {
    final document = html_parser.parse(html);

    String? metaProp(String property) => document
        .querySelector('meta[property="$property"]')
        ?.attributes['content']
        ?.trim();

    final title = _firstNonEmpty([
      metaProp('og:novel:book_name'),
      document.querySelector('.n-text h1')?.text,
      document.querySelector('h1')?.text,
    ]);
    if (title == null) return null;

    final author = _firstNonEmpty([
          metaProp('og:novel:author'),
          document.querySelector('.bauthor')?.text,
        ]) ??
        'Unknown';

    final coverRaw = _firstNonEmpty([
      metaProp('og:image'),
      document.querySelector('.n-img img')?.attributes['src'],
    ]);
    final cover = (coverRaw != null && coverRaw.isNotEmpty)
        ? Uri.parse('$_baseUrl/').resolve(coverRaw).toString()
        : null;

    final description = _firstNonEmpty([
      metaProp('og:description'),
      document.querySelector('.pintro, #intro')?.text,
    ])?.replaceAll('&nbsp;', ' ').trim();

    final explicitZip = _zipUrlRe.firstMatch(html)?.group(0) ??
        document
            .querySelector('a[href\$=".zip"]')
            ?.attributes['href']
            ?.trim();
    final zipUrl = (explicitZip != null && explicitZip.isNotEmpty)
        ? Uri.parse('$_baseUrl/').resolve(explicitZip).toString()
        : '$_downloadBaseUrl/$bookId.zip';

    return BookInfoData(
      title: title,
      author: author,
      thumbnail: cover,
      publisher: '爱下电子书',
      info: 'Chinese, TXT',
      link: pageUrl,
      md5: 'ixdzs8_$bookId',
      format: 'txt',
      description: description,
      mirror: zipUrl,
      isFastDownload: true,
    );
  }

  static String? _firstNonEmpty(List<String?> values) {
    for (final v in values) {
      final trimmed = v?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }
}
