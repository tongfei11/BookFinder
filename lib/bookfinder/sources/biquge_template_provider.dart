// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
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
      final rawImg = dl.querySelector('dt img')?.attributes['src']?.trim();
      final thumb = (rawImg != null &&
              rawImg.isNotEmpty &&
              !rawImg.toLowerCase().contains('nocover'))
          ? (rawImg.startsWith('http')
              ? rawImg
              : (rawImg.startsWith('//')
                  ? 'https:$rawImg'
                  : '$baseUrl${rawImg.startsWith('/') ? '' : '/'}$rawImg'))
          : null;
      out.add(BookData(
        title: title,
        author: (author != null && author.isNotEmpty) ? author : 'Unknown',
        thumbnail: thumb,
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

  /// Fetches metadata for a chaptered web-novel detail page (`d8zw` / `fsshu` /
  /// `xbiquge.info` / `quanben` / `linovelib`) using OpenGraph meta tags and
  /// chapter link counts.
  static Future<BookInfoData?> fetchBookInfo(String url, {Dio? dio}) async {
    final client = dio ??
        createDioWithLogging(
          options: BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 18),
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
            },
          ),
        );
    final resp = await client.get<String>(
      url,
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) return null;
    final doc = html_parser.parse(resp.data!);
    final uri = Uri.tryParse(url);
    final origin = uri != null ? '${uri.scheme}://${uri.authority}' : '';

    String? meta(String prop) => doc
        .querySelector('meta[property="$prop"], meta[name="$prop"]')
        ?.attributes['content']
        ?.trim();

    final rawTitle = meta('og:title') ??
        doc.querySelector('h1')?.text.trim() ??
        doc.querySelector('title')?.text.split('_').first.trim() ??
        '';
    final title = rawTitle
        .replaceFirst(RegExp(r'最新章节.*$'), '')
        .replaceFirst(RegExp(r'^\[[^\]]*\]\s*'), '')
        .trim();
    if (title.isEmpty) return null;

    final author = meta('og:novel:author') ?? 'Unknown';
    final category = meta('og:novel:category') ?? '';
    final desc = meta('og:description');
    final rawImg = meta('og:image');
    final cover = (rawImg != null && rawImg.isNotEmpty)
        ? (rawImg.startsWith('//')
            ? 'https:$rawImg'
            : (rawImg.startsWith('http') ? rawImg : '$origin$rawImg'))
        : null;

    final toc = parseTocFromHtml(resp.data!, url);
    final hostLabel = uri?.host ?? '网文源';

    return BookInfoData(
      title: title,
      author: author.isEmpty ? 'Unknown' : author,
      thumbnail: cover,
      link: url,
      md5: 'webnovel:${url.hashCode.toRadixString(16)}',
      publisher: hostLabel,
      info: [
        '中文',
        if (category.isNotEmpty) category else '网文',
        if (toc.isNotEmpty) '共 ${toc.length} 章',
        '分章',
      ].join(', '),
      description: (desc != null && desc.isNotEmpty) ? desc : null,
      format: 'epub',
      mirror: 'chapter://webnovel/${Uri.encodeComponent(url)}',
    );
  }

  /// Extracts ordered chapter links from a detail/TOC page.
  static List<ChapterRef> parseTocFromHtml(String html, String pageUrl) {
    final doc = html_parser.parse(html);
    final baseUri = Uri.tryParse(pageUrl);
    final links = doc.querySelectorAll(
      '#list dd a, .listmain dd a, dl#newlist dd a, .chapter-list a, ul.chapter a, dd a',
    );
    final seen = <String>{};
    final chapters = <ChapterRef>[];
    for (final a in links) {
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (href.isEmpty ||
          title.isEmpty ||
          href.startsWith('javascript:') ||
          !href.endsWith('.html')) {
        continue;
      }
      final resolved = baseUri != null
          ? baseUri.resolve(href).toString()
          : href;
      if (!seen.add(resolved)) continue;
      chapters.add(ChapterRef(title: title, url: resolved));
    }
    return chapters;
  }

  /// Fetches and extracts clean plain text from a single web-novel chapter URL.
  static Future<String> fetchChapterText(String chapterUrl, {Dio? dio}) async {
    final client = dio ??
        createDioWithLogging(
          options: BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 15),
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
            },
          ),
        );
    final resp = await client.get<String>(
      chapterUrl,
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final doc = html_parser.parse(resp.data!);
    final container = doc.querySelector(
      'article.font_max, #content, #booktxt, #chaptercontent, .content, .read-content',
    );
    if (container == null) {
      throw Exception('未匹配到章节正文容器');
    }
    for (final garbage in container.querySelectorAll('script, style, ins, .ad')) {
      garbage.remove();
    }
    final paragraphs = container.querySelectorAll('p');
    if (paragraphs.isNotEmpty) {
      final lines = paragraphs
          .map((p) => p.text.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (lines.isNotEmpty) return lines.join('\n');
    }
    return container.text
        .replaceAll('\u00a0', ' ')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join('\n');
  }
}
