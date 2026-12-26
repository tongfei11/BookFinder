// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart';

/// SF Light Novel (`book.sfacg.com`) search provider.
class SfacgProvider implements SearchProvider {
  SfacgProvider({
    Dio? dio,
    String baseUrl = defaultBaseUrl,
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
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  static const String defaultBaseUrl = 'https://book.sfacg.com';

  final Dio _dio;
  final String _baseUrl;
  final Map<String, String> _cookies = <String, String>{};

  void _absorbCookies(Headers headers) {
    final setCookies = headers['set-cookie'];
    if (setCookies == null) return;
    for (final raw in setCookies) {
      final pair = raw.split(';').first.trim();
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      _cookies[pair.substring(0, eq).trim()] = pair.substring(eq + 1).trim();
    }
  }

  String _cookieHeader() =>
      _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  /// Performs a GET request while preserving `Set-Cookie` headers across
  /// 302 redirects (required by SFACG's `__readingProbe` / `sf_reading_book`
  /// cookie handshake on free chapter pages).
  Future<Response<String>> _getWithCookies(
    String url, {
    String? referer,
    int maxRedirects = 5,
  }) async {
    var currentUrl = url;
    late Response<String> resp;
    for (var hop = 0; hop <= maxRedirects; hop++) {
      final headers = <String, dynamic>{
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'zh-CN,zh;q=0.9',
        if (referer != null) 'Referer': referer,
        if (_cookies.isNotEmpty) 'Cookie': _cookieHeader(),
      };
      resp = await _dio.get<String>(
        currentUrl,
        options: Options(
          headers: headers,
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
      _absorbCookies(resp.headers);
      final status = resp.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        final loc = resp.headers.value('location')?.trim();
        if (loc == null || loc.isEmpty) break;
        final baseUri = Uri.tryParse(currentUrl);
        currentUrl = baseUri != null ? baseUri.resolve(loc).toString() : loc;
        continue;
      }
      break;
    }
    return resp;
  }

  @override
  SearchProviderId get id => SearchProviderId.sfacg;

  @override
  String get displayName => 'SF轻小说';

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    final q = query.text.trim();
    if (q.isEmpty) return const [];
    final resp = await _dio.get<String>(
      'https://s.sfacg.com/',
      queryParameters: {'Key': q, 'S': 1, 'SS': 0},
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    return parseSearchHtml(resp.data!, _baseUrl);
  }

  static List<BookData> parseSearchHtml(String html, String baseUrl) {
    final doc = html_parser.parse(html);
    final rows = doc.querySelectorAll('table.comic_cover ul, ul.Comic_Pic_List');
    final out = <BookData>[];
    for (final row in rows) {
      final titleLink = row.querySelector(
        'a[id*="ResultList_LinkInfo"], li.Conjunction a',
      );
      final href = titleLink?.attributes['href']?.trim() ?? '';
      final title = titleLink?.text.trim() ?? '';
      if (href.isEmpty || title.isEmpty) continue;
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//') ? 'https:$href' : '$baseUrl$href');
      final img = row.querySelector('img')?.attributes['src']?.trim();
      final thumb = (img != null && img.isNotEmpty)
          ? (img.startsWith('//') ? 'https:$img' : img)
          : null;
      final idMatch = RegExp(r'/Novel/(\d+)').firstMatch(fullUrl);
      final rowText = row.text;
      final authorMatch = RegExp(r'综合信息：\s*([^\s/]+)').firstMatch(rowText);
      out.add(BookData(
        title: title,
        author: authorMatch?.group(1) ?? 'Unknown',
        thumbnail: thumb,
        link: fullUrl,
        md5: idMatch != null ? 'sfacg:${idMatch.group(1)}' : '',
        info: '中文, 轻小说, 分章',
        source: 'SF轻小说',
      ));
    }
    return out;
  }

  /// Fetches metadata for an SF Light Novel detail page (`book.sfacg.com/Novel/<id>/`).
  Future<BookInfoData?> bookInfo(String url) async {
    final resp = await _dio.get<String>(
      url,
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) return null;
    final doc = html_parser.parse(resp.data!);
    final title = doc.querySelector('h1.title, .title')?.text.trim() ??
        doc.querySelector('title')?.text.split('-').first.trim() ??
        '';
    if (title.isEmpty) return null;
    final author =
        doc.querySelector('.author-name span, .author-name')?.text.trim() ??
            'SF轻小说';
    final img =
        doc.querySelector('img[src*="NovelCover"]')?.attributes['src']?.trim();
    final cover = (img != null && img.isNotEmpty)
        ? (img.startsWith('//')
            ? 'https:$img'
            : img.replaceFirst('http://', 'https://'))
        : null;
    final desc = doc.querySelector('.introduce')?.text.trim();
    final idMatch = RegExp(r'/Novel/(\d+)').firstMatch(url);
    final novelId = idMatch?.group(1) ?? url.hashCode.toRadixString(16);

    return BookInfoData(
      title: title,
      author: author.isEmpty ? 'SF轻小说' : author,
      thumbnail: cover,
      link: url,
      md5: 'sfacg:$novelId',
      publisher: 'SF轻小说',
      info: '中文, 轻小说, 分章',
      description: (desc != null && desc.isNotEmpty) ? desc : null,
      format: 'epub',
      mirror: 'chapter://sfacg/$novelId',
    );
  }

  /// Fetches the chapter table of contents from `book.sfacg.com/Novel/<id>/MainIndex/`.
  Future<List<ChapterRef>> fetchToc(String bookUrl) async {
    final clean = bookUrl.replaceAll(RegExp(r'/+$'), '');
    final resp = await _dio.get<String>(
      '$clean/MainIndex/',
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final doc = html_parser.parse(resp.data!);
    final baseUri = Uri.tryParse(clean);
    final seen = <String>{};
    final out = <ChapterRef>[];
    for (final a in doc.querySelectorAll('a[href*="/Novel/"]')) {
      final href = a.attributes['href']?.trim() ?? '';
      if (!RegExp(r'/Novel/\d+/\d+/\d+/?$').hasMatch(href)) continue;
      final title = (a.attributes['title'] ?? a.text).trim();
      if (title.isEmpty) continue;
      final resolved = baseUri != null ? baseUri.resolve(href).toString() : href;
      if (!seen.add(resolved)) continue;
      out.add(ChapterRef(title: title, url: resolved));
    }
    return out;
  }

  /// Fetches chapter text for a free SFACG chapter.
  Future<String> fetchChapterText(String chapterUrl) async {
    final resp = await _getWithCookies(
      chapterUrl,
      referer: '$_baseUrl/',
    );
    if (resp.statusCode == 403) {
      throw Exception('SF轻小说正文页拦截 (HTTP 403)');
    }
    if (resp.statusCode != 200 || resp.data == null) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final doc = html_parser.parse(resp.data!);
    final body = doc.querySelector(
      '#ChapterBody, .ChapterBody, div.yuedu.Content_Frame, .yuedu_content',
    );
    if (body == null) {
      final rawHtml = resp.data!;
      if (rawHtml.contains('vip') ||
          rawHtml.contains('VIP') ||
          rawHtml.contains('订阅') ||
          rawHtml.contains('购买')) {
        throw Exception('该章节为 SF 轻小说 VIP 收费章节，无法免费抓取');
      }
      throw Exception('未匹配到章节正文');
    }
    final lines = body
        .querySelectorAll('p')
        .map((p) => p.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return lines.isNotEmpty ? lines.join('\n') : body.text.trim();
  }
}
