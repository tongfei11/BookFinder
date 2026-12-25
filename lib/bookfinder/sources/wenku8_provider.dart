// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart';

/// Public Wenku8 EPUB Library (`wenku8.ywy.moe`) provider.
///
/// Serves illustrated Chinese light-novel EPUBs without requiring a Wenku8
/// login or bypassing geo-blocks.
class Wenku8Provider implements SearchProvider {
  Wenku8Provider({
    Dio? dio,
    String baseUrl = defaultBaseUrl,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json',
                  'Referer': '$defaultBaseUrl/',
                  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                      'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36',
                },
              ),
            ),
        _baseUrl = (baseUrl.trim().isEmpty ? defaultBaseUrl : baseUrl.trim())
            .replaceAll(RegExp(r'/+$'), '');

  static const String defaultBaseUrl = 'https://wenku8.ywy.moe';

  final Dio _dio;
  final String _baseUrl;

  @override
  SearchProviderId get id => SearchProviderId.wenku8;

  @override
  String get displayName => '轻小说文库';

  String? _resolveCover(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('//')) return 'https:$trimmed';
    return '$_baseUrl${trimmed.startsWith('/') ? '' : '/'}$trimmed';
  }

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '';
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    final q = query.text.trim();
    if (q.isEmpty) return const [];
    final resp = await _dio.get<dynamic>(
      '$_baseUrl/api/books',
      queryParameters: {'q': q, 'page': 1, 'limit': 24},
      options: Options(
        headers: {'Referer': '$_baseUrl/'},
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data is! Map) return const [];
    final items = (resp.data as Map)['items'];
    if (items is! List) return const [];
    final out = <BookData>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final bookId = raw['id']?.toString().trim() ?? '';
      final title = raw['title']?.toString().trim() ?? '';
      if (bookId.isEmpty || title.isEmpty) continue;
      final author = raw['author']?.toString().trim();
      final bytes = (raw['epubBytes'] as num?)?.toInt() ?? 0;
      final sizeLabel = _formatBytes(bytes);
      final vols = (raw['volumeCount'] as num?)?.toInt() ?? 0;
      out.add(BookData(
        title: title,
        author: (author != null && author.isNotEmpty) ? author : '轻小说文库',
        thumbnail: _resolveCover(raw['coverUrl']?.toString()),
        link: '$_baseUrl/books/$bookId',
        md5: 'wenku8:$bookId',
        info: [
          '中文',
          'epub',
          if (sizeLabel.isNotEmpty) sizeLabel,
          if (vols > 0) '$vols 卷',
        ].join(', '),
        source: displayName,
      ));
    }
    return out;
  }

  /// Fetches full metadata and direct illustrated EPUB download link for a
  /// Wenku8 Library book (`https://wenku8.ywy.moe/books/<id>`).
  Future<BookInfoData?> bookInfo(String url) async {
    final match = RegExp(r'/books/(\d+)').firstMatch(url);
    final bookId = match?.group(1);
    if (bookId == null) return null;

    final resp = await _dio.get<dynamic>(
      '$_baseUrl/api/books/$bookId',
      options: Options(
        headers: {'Referer': '$_baseUrl/'},
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data is! Map) return null;
    final data = resp.data as Map;
    final title = data['title']?.toString().trim() ?? '';
    if (title.isEmpty) return null;
    final author = data['author']?.toString().trim() ?? '轻小说文库';
    final publisher = data['publisher']?.toString().trim() ?? '轻小说文库';
    final rawIntro = data['synopsis']?.toString() ?? '';
    final cleanIntro = html_parser.parse(rawIntro).body?.text.trim() ?? rawIntro;
    final bytes = (data['epubBytes'] as num?)?.toInt() ?? 0;
    final vols = (data['volumeCount'] as num?)?.toInt() ?? 0;
    final status = data['status']?.toString() == 'completed'
        ? '已完结'
        : (data['status']?.toString() == 'ongoing' ? '连载中' : '');
    final updated = data['updatedAt']?.toString().trim() ?? '';

    final metaHeader = [
      if (vols > 0) '收录 $vols 卷',
      if (status.isNotEmpty) status,
      if (updated.isNotEmpty) '更新 $updated',
      '含插图 EPUB',
    ].join(' · ');
    final description = [
      if (metaHeader.isNotEmpty) metaHeader,
      if (cleanIntro.isNotEmpty) cleanIntro,
    ].join('\n\n');

    final sizeLabel = _formatBytes(bytes);
    return BookInfoData(
      title: title,
      author: author.isEmpty ? '轻小说文库' : author,
      thumbnail: _resolveCover(data['coverUrl']?.toString()),
      link: '$_baseUrl/books/$bookId',
      md5: 'wenku8:$bookId',
      publisher: publisher.isEmpty ? '轻小说文库' : publisher,
      info: [
        '中文',
        'epub',
        if (sizeLabel.isNotEmpty) sizeLabel,
        if (vols > 0) '$vols 卷',
      ].join(', '),
      description: description.isNotEmpty ? description : null,
      format: 'epub',
      mirror: '$_baseUrl/api/books/$bookId/download',
      isFastDownload: true,
    );
  }
}
