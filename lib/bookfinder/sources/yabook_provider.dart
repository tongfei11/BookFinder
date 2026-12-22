// Package imports:
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';
import 'package:openlib/core/book_models.dart' show BookData, BookInfoData;
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart'
    show SearchProvider, SearchProviderId, SearchQuery;

/// Chinese e-book catalog provider backed by `yabook.blog` (雅书).
///
/// Search (`POST /e/search/index.php`) and book metadata pages are fast and
/// login-free, while the `#bdown` download links require logging into Yabook
/// in a browser (cloud-drive links). Results are tagged with `网盘` and the
/// detail page opens the original Yabook page externally for retrieval.
class YabookProvider implements SearchProvider {
  YabookProvider({
    Dio? dio,
    String baseUrl = defaultBaseUrl,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                          '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
                },
              ),
            ),
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  static const String defaultBaseUrl = 'https://yabook.blog';

  final Dio _dio;
  final String _baseUrl;
  final AppLogger _logger = AppLogger();
  final Map<String, String> _searchIdsByTerm = {};

  @override
  SearchProviderId get id => SearchProviderId.yabook;

  @override
  String get displayName => '雅书';

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    if (query.isEmpty) return const [];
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

    late final String html;
    if (query.page <= 1) {
      html = await _postAndFollowSearch(term);
    } else {
      final searchId = _searchIdsByTerm[term];
      if (searchId == null || searchId.isEmpty) return const [];
      final pageUrl =
          '$_baseUrl/e/search/result/index.php?page=${query.page - 1}&searchid=$searchId';
      final response = await _dio.get<String>(pageUrl);
      html = response.data ?? '';
    }

    if (html.isEmpty) return const [];
    return parseSearchResults(html);
  }

  Future<String> _postAndFollowSearch(String term) async {
    final searchEndpoint = '$_baseUrl/e/search/index.php';
    final postResponse = await _dio.post<String>(
      searchEndpoint,
      data: {
        'keyboard': term,
        'show': 'title',
        'tempid': '1',
      },
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: {'Referer': '$_baseUrl/'},
        followRedirects: false,
        validateStatus: (status) => status != null && status < 400,
      ),
    );

    final status = postResponse.statusCode ?? 200;
    if (status >= 300 && status < 400) {
      final location = postResponse.headers.value('location')?.trim() ?? '';
      if (location.isEmpty) return '';
      final resolved = Uri.parse(searchEndpoint).resolve(location);
      final searchId = resolved.queryParameters['searchid'];
      if (searchId != null && searchId.isNotEmpty) {
        _searchIdsByTerm[term] = searchId;
      }
      final getResponse = await _dio.get<String>(
        resolved.toString(),
        options: Options(headers: {'Referer': '$_baseUrl/'}),
      );
      return getResponse.data ?? '';
    }

    return postResponse.data ?? '';
  }

  @visibleForTesting
  List<BookData> parseSearchResults(String html) {
    final document = html_parser.parse(html);
    final results = <BookData>[];
    final seen = <String>{};

    final headings = document.querySelectorAll('h2.posttitle');
    for (final heading in headings) {
      final anchor = heading.querySelector('a[href*="/post/"]');
      final rawHref = anchor?.attributes['href']?.trim() ?? '';
      if (rawHref.isEmpty) continue;

      final fullUrl = Uri.parse('$_baseUrl/').resolve(rawHref).toString();
      if (!seen.add(fullUrl)) continue;

      final rawTitle =
          (anchor?.attributes['title'] ?? anchor?.text ?? '').trim();
      if (rawTitle.isEmpty) continue;

      final parsed = _parseYabookTitle(rawTitle);
      final idMatch = RegExp(r'/post/(\d+)\.html').firstMatch(rawHref);
      final md5 = idMatch != null
          ? 'yabook_${idMatch.group(1)}'
          : 'yabook_${fullUrl.hashCode.abs()}';

      final container = heading.parent;
      final img = container?.querySelector('figure img, img.titleimg, img');
      final rawCover =
          img?.attributes['data-original']?.trim() ??
              img?.attributes['src']?.trim();
      final cover = (rawCover != null &&
              rawCover.isNotEmpty &&
              !rawCover.endsWith('grey.gif'))
          ? Uri.parse('$_baseUrl/').resolve(rawCover).toString()
          : null;

      final infoParts = <String>[
        'Chinese',
        if (parsed.format != null) parsed.format!.toUpperCase(),
        '网盘',
      ];

      results.add(BookData(
        title: parsed.title,
        author: parsed.author,
        thumbnail: cover,
        link: fullUrl,
        md5: md5,
        publisher: '雅书',
        info: infoParts.join(', '),
      ));
    }

    return results;
  }

  Future<BookInfoData?> bookInfo(String url) async {
    try {
      final response = await _dio.get<String>(
        url,
        options: Options(headers: {'Referer': '$_baseUrl/'}),
      );
      final html = response.data ?? '';
      if (html.isEmpty) return null;
      return parseBookPage(html, url);
    } catch (e) {
      _logger.warning('Yabook detail fetch failed',
          tag: 'YabookProvider', error: e, metadata: {'url': url});
      return null;
    }
  }

  @visibleForTesting
  BookInfoData? parseBookPage(String html, String pageUrl) {
    final document = html_parser.parse(html);
    final rawTitle = document.querySelector('h2.posttitle')?.text.trim() ??
        document.querySelector('h1')?.text.trim() ??
        '';
    if (rawTitle.isEmpty) return null;

    final parsed = _parseYabookTitle(rawTitle);
    final idMatch = RegExp(r'/post/(\d+)\.html').firstMatch(pageUrl);
    final md5 = idMatch != null
        ? 'yabook_${idMatch.group(1)}'
        : 'yabook_${pageUrl.hashCode.abs()}';

    final img = document.querySelector('#postimg') ??
        document.querySelector('.postintro img');
    final rawCover = img?.attributes['data-original']?.trim() ??
        img?.attributes['src']?.trim();
    final cover = (rawCover != null &&
            rawCover.isNotEmpty &&
            !rawCover.endsWith('grey.gif'))
        ? Uri.parse('$_baseUrl/').resolve(rawCover).toString()
        : null;

    final introNode = document.querySelector('.postintro');
    String? description;
    if (introNode != null) {
      final paragraphs = introNode
          .querySelectorAll('p')
          .map((p) => p.text.replaceAll(RegExp(r'\s+'), ' ').trim())
          .where((t) => t.isNotEmpty)
          .take(4)
          .toList();
      if (paragraphs.isNotEmpty) {
        description = paragraphs.join('\n\n');
      }
    }
    description ??= document
        .querySelector('meta[name="description"]')
        ?.attributes['content']
        ?.trim();

    final format = (parsed.format ?? 'pdf').toLowerCase();
    final info = ['Chinese', format.toUpperCase(), '网盘'].join(', ');

    return BookInfoData(
      title: parsed.title,
      author: parsed.author ?? 'Unknown',
      thumbnail: cover,
      publisher: '雅书',
      info: info,
      link: pageUrl,
      md5: md5,
      format: format,
      description: description,
      mirror: pageUrl,
      isFastDownload: false,
    );
  }

  /// Parses Yabook's standard title format, e.g.
  /// `《许三观卖血记》（2024新版）余华【文字版_PDF电子书_雅书】`.
  static ({String title, String? author, String? format}) _parseYabookTitle(
    String raw,
  ) {
    final lower = raw.toLowerCase();
    String? format;
    if (lower.contains('epub')) {
      format = 'epub';
    } else if (lower.contains('azw3')) {
      format = 'azw3';
    } else if (lower.contains('mobi')) {
      format = 'mobi';
    } else if (lower.contains('pdf')) {
      format = 'pdf';
    }

    final bookMatch = RegExp(r'《([^》]+)》').firstMatch(raw);
    if (bookMatch != null) {
      final title = bookMatch.group(1)!.trim();
      var trailing = raw.substring(bookMatch.end);
      trailing = trailing.replaceAll(RegExp(r'【[^】]*】'), '');
      trailing = trailing.replaceAll(RegExp(r'\[[^\]]*\]'), '');
      trailing = trailing.replaceAll(RegExp(r'（[^）]*）'), '');
      trailing = trailing.replaceAll(RegExp(r'\([^)]*\)'), '');
      trailing = trailing.replaceAll(RegExp(r'[_｜|].*$'), '').trim();
      return (
        title: title.isEmpty ? raw : title,
        author: trailing.isEmpty ? null : trailing,
        format: format,
      );
    }

    final cleaned = raw
        .replaceAll(RegExp(r'【[^】]*】'), '')
        .replaceAll(RegExp(r'\[[^\]]*\]'), '')
        .trim();
    return (
      title: cleaned.isEmpty ? raw : cleaned,
      author: null,
      format: format,
    );
  }
}
