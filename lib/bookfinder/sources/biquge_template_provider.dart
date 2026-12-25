// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/core/book_models.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart';

/// Reusable HTML search provider for Biquge-family / chaptered web-novel sites
/// (`xbiquge.info`, `d8zw.com`, `fsshu.com`, `quanben.io`, `linovelib.com`).
class WebNovelHtmlProvider implements SearchProvider {
  WebNovelHtmlProvider({
    required this.id,
    required this.displayName,
    required this.defaultBaseUrl,
    required this.searchPath,
    required this.queryParam,
    this.usePost = false,
    this.isLightNovel = false,
    Dio? dio,
    String? baseUrl,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                      'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
                },
              ),
            ),
        _baseUrl = ((baseUrl == null || baseUrl.trim().isEmpty)
                ? defaultBaseUrl
                : baseUrl.trim())
            .replaceAll(RegExp(r'/+$'), '');

  @override
  final SearchProviderId id;

  @override
  final String displayName;

  final String defaultBaseUrl;
  final String searchPath;
  final String queryParam;
  final bool usePost;
  final bool isLightNovel;
  final Dio _dio;
  final String _baseUrl;

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    final q = query.text.trim();
    if (q.isEmpty) return const [];
    final url = '$_baseUrl$searchPath';
    final Response<String> resp;
    if (usePost) {
      resp = await _dio.post<String>(
        url,
        data: {queryParam: q},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          validateStatus: (_) => true,
        ),
      );
    } else {
      resp = await _dio.get<String>(
        url,
        queryParameters: {queryParam: q},
        options: Options(validateStatus: (_) => true),
      );
    }
    if (resp.statusCode != 200 || resp.data == null) return const [];
    return parseSearchHtml(resp.data!, _baseUrl);
  }

  List<BookData> parseSearchHtml(String html, String baseUrl) {
    final doc = html_parser.parse(html);
    final seen = <String>{};
    final out = <BookData>[];

    // Primary layout: .box.hot dl (d8zw / fsshu / xbiquge.info)
    final dlItems = doc.querySelectorAll('.box.hot dl');
    for (final dl in dlItems) {
      final a = dl.querySelector('dd > h3 > a');
      if (a == null) continue;
      final href = a.attributes['href']?.trim() ?? '';
      final rawTitle = a.text.trim();
      final title = rawTitle.replaceFirst(RegExp(r'^\[[^\]]*\]\s*'), '').trim();
      if (href.isEmpty || title.isEmpty || href.startsWith('javascript:')) {
        continue;
      }
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//')
              ? 'https:$href'
              : '$baseUrl${href.startsWith('/') ? '' : '/'}$href');
      if (!seen.add(fullUrl)) continue;
      final author = dl.querySelector('dd.book_other > span')?.text.trim();
      out.add(BookData(
        title: title,
        author: (author != null && author.isNotEmpty) ? author : 'Unknown',
        link: fullUrl,
        md5: '${id.name}:${fullUrl.hashCode.toRadixString(16)}',
        info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
        source: displayName,
      ));
      if (out.length >= 25) return out;
    }

    final anchors = doc.querySelectorAll(
      'table.grid td a, .result-item-title a, .book-info h4 a, .list2 h3 a, .novelslist2 a, .s2 a, h4.bookname a',
    );
    for (final a in anchors) {
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (href.isEmpty || title.isEmpty || title.length > 60) continue;
      if (href.startsWith('javascript:')) continue;
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//')
              ? 'https:$href'
              : '$baseUrl${href.startsWith('/') ? '' : '/'}$href');
      if (!seen.add(fullUrl)) continue;
      out.add(BookData(
        title: title,
        author: 'Unknown',
        link: fullUrl,
        md5: '${id.name}:${fullUrl.hashCode.toRadixString(16)}',
        info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
        source: displayName,
      ));
      if (out.length >= 25) break;
    }
    return out;
  }
}
