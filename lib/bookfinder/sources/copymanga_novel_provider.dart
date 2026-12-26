// Dart imports:
import 'dart:convert';
import 'dart:typed_data';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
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

  List<String> _candidateUrlsFor(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.path.isEmpty) return [rawUrl];
    final pathAndQuery = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    final out = <String>[rawUrl];
    for (final host in [_baseUrl, ...presetApiUrls]) {
      final cleanHost =
          host.endsWith('/') ? host.substring(0, host.length - 1) : host;
      final candidate = '$cleanHost$pathAndQuery';
      if (!out.contains(candidate)) out.add(candidate);
    }
    return out;
  }

  /// Fetches all volume entries for a CopyManga light novel.
  Future<List<ChapterRef>> fetchVolumes(String bookUrl) async {
    final clean = bookUrl.replaceAll(RegExp(r'/+$'), '');
    for (final candidate in _candidateUrlsFor('$clean/volumes')) {
      try {
        final resp = await _dio.get<dynamic>(
          candidate,
          options: Options(validateStatus: (_) => true),
        );
        if (resp.statusCode != 200 || resp.data == null) continue;
        final decoded = resp.data is String ? jsonDecode(resp.data) : resp.data;
        if (decoded is! Map) continue;
        final list =
            (decoded['results'] is Map) ? decoded['results']['list'] : null;
        if (list is! List || list.isEmpty) continue;
        final baseBookUrl = candidate.replaceFirst(RegExp(r'/volumes$'), '');
        final out = <ChapterRef>[];
        for (final raw in list) {
          if (raw is! Map) continue;
          final vid = raw['id']?.toString().trim() ?? '';
          final name = raw['name']?.toString().trim() ?? '';
          if (vid.isEmpty) continue;
          out.add(ChapterRef(
            title: name.isEmpty ? '第 ${out.length + 1} 卷' : name,
            url: '$baseBookUrl/volume/$vid',
          ));
        }
        if (out.isNotEmpty) return out;
      } catch (_) {
        // Try next CopyManga API mirror.
      }
    }
    return const [];
  }

  /// Fetches and decodes one CopyManga volume's full TXT content.
  Future<String> fetchVolumeText(String volumeApiUrl) async {
    Map<dynamic, dynamic>? volume;
    Object? lastError;
    for (final candidate in _candidateUrlsFor(volumeApiUrl)) {
      try {
        final resp = await _dio.get<dynamic>(
          candidate,
          options: Options(validateStatus: (_) => true),
        );
        if (resp.statusCode != 200 || resp.data == null) {
          lastError = Exception('HTTP ${resp.statusCode}');
          continue;
        }
        final decoded = resp.data is String ? jsonDecode(resp.data) : resp.data;
        final v = (decoded is Map && decoded['results'] is Map)
            ? decoded['results']['volume']
            : null;
        if (v is Map) {
          volume = v;
          break;
        }
      } catch (e) {
        lastError = e;
      }
    }
    if (volume == null) throw lastError ?? Exception('未返回卷内容');
    final txtAddr = volume['txt_addr']?.toString().trim() ?? '';
    if (txtAddr.isEmpty) throw Exception('该卷暂无可下载正文');
    final encoding = (volume['txt_encoding']?.toString().trim() ?? 'GB18030');

    final txtResp = await _dio.get<List<int>>(
      txtAddr,
      options: Options(
        responseType: ResponseType.bytes,
        validateStatus: (_) => true,
      ),
    );
    if (txtResp.statusCode != 200 || txtResp.data == null) {
      throw Exception('正文下载失败 HTTP ${txtResp.statusCode}');
    }
    final bytes = Uint8List.fromList(txtResp.data!);
    if (encoding.toUpperCase().contains('UTF')) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    return AndroidPlatformBridge.decodeCharset(bytes, charset: 'GB18030');
  }
}
