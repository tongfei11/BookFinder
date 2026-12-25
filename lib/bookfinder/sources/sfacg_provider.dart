// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/core/book_models.dart';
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
}
