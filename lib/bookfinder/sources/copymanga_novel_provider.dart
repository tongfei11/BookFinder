// Dart imports:
import 'dart:convert';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/core/book_models.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart';

/// Light-novel catalog provider backed by CopyManga JSON API (`api.copy202601.com`).
class CopyMangaNovelProvider implements SearchProvider {
  CopyMangaNovelProvider({
    Dio? dio,
    String baseUrl = defaultBaseUrl,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent': 'COPY/3.1.1',
                  'platform': '3',
                  'version': '3.1.1',
                  'source': 'copyApp',
                  'Accept': 'application/json',
                },
              ),
            ),
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  static const String defaultBaseUrl = 'https://api.mangacopy.com';
  static const List<String> presetApiUrls = [
    'https://api.mangacopy.com',
    'https://api.copy202601.com',
    'https://api.2026copy.com',
  ];

  final Dio _dio;
  final String _baseUrl;

  @override
  SearchProviderId get id => SearchProviderId.copymanga;

  @override
  String get displayName => 'CopyManga 轻小说';

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    final q = query.text.trim();
    if (q.isEmpty) return const [];
    final offset = (query.page - 1) * 20;
    final candidates = <String>[
      _baseUrl,
      for (final host in presetApiUrls)
        if (host != _baseUrl) host,
    ];
    Object? lastError;
    for (final host in candidates) {
      try {
        final resp = await _dio.get<dynamic>(
          '$host/api/v3/search/books',
          queryParameters: {'q': q, 'limit': 20, 'offset': offset},
          options: Options(validateStatus: (_) => true),
        );
        if (resp.statusCode != 200 || resp.data == null) continue;
        return parseSearchJson(resp.data, host);
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) throw lastError;
    return const [];
  }

  /// Parses CopyManga `/api/v3/search/book` JSON payload.
  static List<BookData> parseSearchJson(dynamic payload, String baseUrl) {
    final decoded = payload is String ? jsonDecode(payload) : payload;
    if (decoded is! Map) return const [];
    final results = decoded['results'];
    final list = results is Map ? results['list'] : null;
    if (list is! List) return const [];
    final books = <BookData>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final pathWord = raw['path_word']?.toString().trim() ?? '';
      final name = raw['name']?.toString().trim() ?? '';
      if (pathWord.isEmpty || name.isEmpty) continue;
      final authors = raw['author'];
      final authorName = authors is List && authors.isNotEmpty
          ? authors
              .map((a) => a is Map ? a['name']?.toString() ?? '' : '')
              .where((s) => s.isNotEmpty)
              .join(' / ')
          : 'Unknown';
      final cover = raw['cover']?.toString().trim();
      books.add(BookData(
        title: name,
        author: authorName.isEmpty ? 'Unknown' : authorName,
        thumbnail: (cover != null && cover.isNotEmpty) ? cover : null,
        link: '$baseUrl/api/v3/book/$pathWord',
        md5: 'copymanga:$pathWord',
        info: '中文, 轻小说, 分章',
        source: 'CopyManga 轻小说',
      ));
    }
    return books;
  }

  /// Fetches full metadata for a CopyManga light novel detail URL.
  Future<BookInfoData?> bookInfo(String url) async {
    final resp = await _dio.get<dynamic>(
      url,
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) return null;
    final decoded = resp.data is String ? jsonDecode(resp.data) : resp.data;
    if (decoded is! Map) return null;
    final results = decoded['results'];
    final book = results is Map ? results['book'] : null;
    if (book is! Map) return null;
    final name = book['name']?.toString().trim() ?? '';
    if (name.isEmpty) return null;
    final pathWord = book['path_word']?.toString().trim() ??
        Uri.tryParse(url)?.pathSegments.lastOrNull ??
        '';
    final authors = book['author'];
    final authorName = authors is List && authors.isNotEmpty
        ? authors
            .map((a) => a is Map ? a['name']?.toString() ?? '' : '')
            .where((s) => s.isNotEmpty)
            .join(' / ')
        : 'Unknown';
    final cover = book['cover']?.toString().trim();
    final brief = book['brief']?.toString().trim() ?? '';
    final statusObj = book['status'];
    final statusText = statusObj is Map
        ? (statusObj['display']?.toString().trim() ?? '')
        : '';

    return BookInfoData(
      title: name,
      author: authorName.isEmpty ? 'Unknown' : authorName,
      thumbnail: (cover != null && cover.isNotEmpty) ? cover : null,
      link: url,
      md5: 'copymanga:$pathWord',
      publisher: 'CopyManga 轻小说',
      info: [
        '中文',
        '轻小说',
        if (statusText.isNotEmpty) statusText,
        '分章',
      ].join(', '),
      description: brief.isNotEmpty ? brief : null,
      format: 'epub',
      mirror: 'chapter://copymanga/$pathWord',
    );
  }
}
