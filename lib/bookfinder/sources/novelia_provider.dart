// Dart imports:
import 'dart:convert';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/core/book_models.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart';

/// Japanese web-novel (Chinese machine-translated) source backed by `n.novelia.cc`.
class NoveliaProvider implements SearchProvider {
  NoveliaProvider({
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
                  'Accept': 'application/json',
                },
              ),
            ),
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  static const String defaultBaseUrl = 'https://n.novelia.cc';

  final Dio _dio;
  final String _baseUrl;

  @override
  SearchProviderId get id => SearchProviderId.novelia;

  @override
  String get displayName => '轻小说机翻机器人';

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    final q = query.text.trim();
    if (q.isEmpty) return const [];
    final resp = await _dio.get<dynamic>(
      '$_baseUrl/api/novel',
      queryParameters: {
        'query': q,
        'page': (query.page - 1).clamp(0, 100),
        'pageSize': 20,
      },
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    return parseSearchJson(resp.data, _baseUrl);
  }

  static List<BookData> parseSearchJson(dynamic payload, String baseUrl) {
    final decoded = payload is String ? jsonDecode(payload) : payload;
    if (decoded is! Map) return const [];
    final items = decoded['items'];
    if (items is! List) return const [];
    final out = <BookData>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final providerId = raw['providerId']?.toString().trim() ?? '';
      final novelId = raw['novelId']?.toString().trim() ?? '';
      final title = (raw['titleZh'] ?? raw['titleJp'] ?? '').toString().trim();
      if (providerId.isEmpty || novelId.isEmpty || title.isEmpty) continue;
      final authors = raw['authors'];
      final author = authors is List && authors.isNotEmpty
          ? authors
              .map((a) => a is Map ? (a['name']?.toString() ?? '') : '$a')
              .where((s) => s.isNotEmpty)
              .join(' / ')
          : 'Unknown';
      out.add(BookData(
        title: title,
        author: author.isEmpty ? 'Unknown' : author,
        link: '$baseUrl/novel/$providerId/$novelId',
        md5: 'novelia:$providerId:$novelId',
        info: '轻小说, 机翻中文, 分章',
        source: '轻小说机翻机器人',
      ));
    }
    return out;
  }
}
