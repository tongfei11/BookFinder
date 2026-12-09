// Package imports:
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';
import 'package:openlib/services/annas_archieve.dart'
    show BookData, BookInfoData;
import 'package:openlib/services/files.dart' show normalizeBookFormat;
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart'
    show SearchProvider, SearchProviderId, SearchQuery;

/// Direct-download Simplified Chinese e-book provider backed by `kgbook.com`.
///
/// KGbook uses EmpireCMS search (`POST /e/search/index.php` -> `302` to
/// `result/?searchid=<id>`) with no login wall or network drive gate and serves
/// direct EPUB/PDF/AZW3/MOBI files via `/e/DownSys/GetDown?...`.
class KgbookProvider implements SearchProvider {
  KgbookProvider({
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

  static const String defaultBaseUrl = 'https://kgbook.com';

  final Dio _dio;
  final String _baseUrl;
  final AppLogger _logger = AppLogger();
  final Map<String, String> _searchIdsByTerm = {};

  @override
  SearchProviderId get id => SearchProviderId.kgbook;

  @override
  String get displayName => '苦瓜书盘';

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
        'show': 'title,booksay,bookwriter',
        'tbname': 'download',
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
    final items = document.querySelectorAll('#slist li');
    final results = <BookData>[];

    for (final li in items) {
      final anchor =
          li.querySelector('h1 a[href]') ?? li.querySelector('a[href\$=".html"]');
      final rawHref = anchor?.attributes['href']?.trim() ?? '';
      final title = anchor?.text.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
      if (rawHref.isEmpty || title.isEmpty || rawHref.contains('/page/')) {
        continue;
      }

      final fullUrl = Uri.parse('$_baseUrl/').resolve(rawHref).toString();
      final idMatch = RegExp(r'/(\d+)\.html$').firstMatch(rawHref);
      final md5 = idMatch != null
          ? 'kgbook_${idMatch.group(1)}'
          : 'kgbook_${fullUrl.hashCode.abs()}';

      final category =
          li.querySelector('span.class a')?.text.trim() ?? '';
      final dateText = li.querySelector('span.t')?.text ?? '';
      final yearMatch = RegExp(r'\b(19|20)\d{2}\b').firstMatch(dateText);
      final infoParts = <String>[
        'Chinese',
        if (yearMatch != null) yearMatch.group(0)!,
      ];

      results.add(BookData(
        title: title,
        author: null,
        link: fullUrl,
        md5: md5,
        publisher: category.isEmpty ? '苦瓜书盘' : category,
        info: infoParts.join(', '),
      ));
    }
    return results;
  }

  /// Fetches and parses a KGbook detail page, selecting its best direct format link.
  Future<BookInfoData?> bookInfo(String url) async {
    try {
      final response = await _dio.get<String>(url);
      final html = response.data ?? '';
      if (html.isEmpty) return null;
      return parseBookPage(html, url);
    } catch (e) {
      _logger.warning('Failed to fetch KGbook page',
          tag: 'KgbookProvider', error: e, metadata: {'url': url});
      return null;
    }
  }

  @visibleForTesting
  BookInfoData? parseBookPage(String html, String pageUrl) {
    final document = html_parser.parse(html);
    final rawTitle = document.querySelector('h1.news_title')?.text.trim() ?? '';
    final title = rawTitle.isNotEmpty
        ? rawTitle
        : (document.querySelector('title')?.text.split('_').first.trim() ?? '');
    if (title.isEmpty) return null;

    final origin = Uri.tryParse(pageUrl)?.origin ?? _baseUrl;
    final imgSrc =
        document.querySelector('#news_picture img')?.attributes['src']?.trim() ??
            '';
    final thumbnail = imgSrc.isEmpty
        ? null
        : Uri.parse('$origin/').resolve(imgSrc).toString();

    String? author;
    String? rawFormat;
    String? language;
    String? size;
    String? year;
    for (final li in document.querySelectorAll('#news_details li')) {
      final text = li.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final sepIdx = text.indexOf('：');
      if (sepIdx <= 0) continue;
      final label = text.substring(0, sepIdx).trim();
      final value = text.substring(sepIdx + 1).trim();
      if (value.isEmpty) continue;
      switch (label) {
        case '作者':
          author = value;
          break;
        case '格式':
          rawFormat = value;
          break;
        case '语言':
          if (value.contains('中文')) {
            language = 'Chinese';
          } else {
            language = value;
          }
          break;
        case '大小':
          size = value;
          break;
        case '整理时间':
          final y = RegExp(r'\b(19|20)\d{2}\b').firstMatch(value);
          year = y?.group(0);
          break;
      }
    }

    final breadcrumbs = document.querySelectorAll('#location a');
    final category = breadcrumbs.length > 1 ? breadcrumbs.last.text.trim() : null;

    final paragraphs = [
      for (final p in document.querySelectorAll('#introduction p'))
        p.text.replaceAll(RegExp(r'\s+'), ' ').trim(),
    ].where((p) => p.isNotEmpty).toList();
    final description = paragraphs.isEmpty ? null : paragraphs.join('\n\n');

    final candidates = <({int priority, String format, String url})>[];
    for (final anchor in document.querySelectorAll('#introduction a.button')) {
      if (anchor.classes.contains('alert')) continue;
      final href = anchor.attributes['href']?.trim() ?? '';
      if (href.isEmpty) continue;
      final lowerHref = href.toLowerCase();
      if (lowerHref.contains('jd.com') ||
          lowerHref.contains('amazon.') ||
          lowerHref.contains('taobao.com')) {
        continue;
      }

      final isDirectEndpoint = lowerHref.contains('/e/downsys/getdown') ||
          RegExp(r'\.(epub|pdf|azw3?|mobi|txt|prc)(\?|$)')
              .hasMatch(lowerHref);
      if (!isDirectEndpoint) continue;

      final label = anchor.text.trim().toLowerCase();
      final fmt = _inferFormatFromButton(label, lowerHref, rawFormat);
      final resolvedUrl = Uri.parse('$origin/').resolve(href).toString();
      candidates.add((
        priority: _formatPriority(fmt),
        format: fmt,
        url: resolvedUrl,
      ));
    }

    candidates.sort((a, b) => a.priority.compareTo(b.priority));
    final chosen = candidates.firstOrNull;
    final effectiveFormat =
        chosen?.format ?? _inferFormatFromButton('', '', rawFormat);
    final normalizedLang = language ?? 'Chinese';

    final infoParts = <String>[
      normalizedLang,
      if (effectiveFormat.isNotEmpty) effectiveFormat.toUpperCase(),
      if (size != null && size.isNotEmpty) size,
      if (year != null && year.isNotEmpty) year,
    ];

    final idMatch = RegExp(r'/(\d+)\.html$').firstMatch(pageUrl);
    final md5 = idMatch != null
        ? 'kgbook_${idMatch.group(1)}'
        : 'kgbook_${pageUrl.hashCode.abs()}';

    return BookInfoData(
      title: title,
      author: (author == null || author.isEmpty) ? 'Unknown' : author,
      thumbnail: thumbnail,
      publisher: (category == null || category.isEmpty) ? '苦瓜书盘' : category,
      info: infoParts.join(', '),
      link: pageUrl,
      md5: md5,
      format: effectiveFormat,
      mirror: chosen?.url,
      description: description,
      isFastDownload: chosen?.url != null,
    );
  }

  static String _inferFormatFromButton(
    String buttonLabel,
    String hrefLower,
    String? rawDetailFormat,
  ) {
    final directHint = '$buttonLabel $hrefLower'.toLowerCase();
    for (final ext in ['epub', 'azw3', 'mobi', 'pdf', 'txt', 'azw', 'prc']) {
      if (directHint.contains(ext)) return ext;
    }
    final detailHint = (rawDetailFormat ?? '').toLowerCase();
    for (final ext in ['epub', 'azw3', 'mobi', 'pdf', 'txt', 'azw', 'prc']) {
      if (detailHint.contains(ext)) return ext;
    }
    final normalized = normalizeBookFormat(rawDetailFormat);
    return normalized.isNotEmpty ? normalized : 'epub';
  }

  static int _formatPriority(String format) {
    switch (format.toLowerCase()) {
      case 'epub':
        return 0;
      case 'pdf':
        return 1;
      case 'azw3':
        return 2;
      case 'mobi':
        return 3;
      case 'txt':
        return 4;
      default:
        return 5;
    }
  }
}
