// Dart imports:
import 'dart:convert';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/webview_challenge_solver.dart';

/// Light-novel catalog & downloader backed by `n.novelia.cc` (轻小说机翻机器人).
///
/// Uses the public `/api/wenku` catalog (no login required):
/// - Books with Chinese EPUB volumes (`volumeZh`) download directly from
///   `/files-wenku/<id>/<filename>`.
/// - Books with linked Web novel IDs (`webIds`) fall back to chapter-merged
///   EPUB/TXT download via `/api/novel/<provider>/<novelId>` using Sakura/GPT
///   Chinese translations.
class NoveliaProvider implements SearchProvider {
  NoveliaProvider({
    Dio? dio,
    String baseUrl = defaultBaseUrl,
  })  : _customDio = dio,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  static const String defaultBaseUrl = 'https://n.novelia.cc';
  static const String defaultWebProviders =
      'kakuyomu,syosetu,novelup,hameln,pixiv,alphapolis';
  static DateTime? _preferWebViewUntil;

  final String _baseUrl;

  static bool get _shouldUseWebViewFirst {
    final until = _preferWebViewUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  static Dio _createDefaultDio() => createDioWithLogging(
        options: BaseOptions(
          connectTimeout: WebviewChallengeSolver.isSupported
              ? const Duration(seconds: 4)
              : const Duration(seconds: 12),
          receiveTimeout: WebviewChallengeSolver.isSupported
              ? const Duration(seconds: 8)
              : const Duration(seconds: 18),
          headers: const {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
            'Accept': 'application/json',
          },
        ),
      );

  /// Shared JSON fetcher for Novelia endpoints (used by both [NoveliaProvider]
  /// and recommendation rankings so WebView fallback state is shared).
  static Future<dynamic> getJsonShared(
    String url, {
    Map<String, dynamic>? queryParameters,
    Dio? dio,
  }) async {
    final uri = Uri.parse(url).replace(
      queryParameters: queryParameters?.map(
        (k, v) => MapEntry(k, v.toString()),
      ),
    );

    if (dio == null &&
        WebviewChallengeSolver.isSupported &&
        WebviewChallengeSolver.guiEnabled &&
        _shouldUseWebViewFirst) {
      final raw = await WebviewChallengeSolver.fetchTextHeadless(
        uri.toString(),
        timeout: const Duration(seconds: 14),
      );
      if (raw != null && raw.isNotEmpty) {
        try {
          return jsonDecode(raw);
        } catch (_) {}
      }
    }

    final client = dio ?? _createDefaultDio();
    try {
      final resp = await client.get<dynamic>(
        url,
        queryParameters: queryParameters,
        options: Options(validateStatus: (_) => true),
      );
      if (resp.statusCode == 200 && resp.data != null) {
        _preferWebViewUntil = null;
        return resp.data is String ? jsonDecode(resp.data as String) : resp.data;
      }
    } catch (_) {
      // Fall through to Chromium-backed headless WebView on mobile (handles ECH/HTTP3).
    }

    if (dio != null) return null;
    final raw = await WebviewChallengeSolver.fetchTextHeadless(
      uri.toString(),
      timeout: const Duration(seconds: 14),
    );
    if (raw == null || raw.isEmpty) return null;
    try {
      final parsed = jsonDecode(raw);
      _preferWebViewUntil = DateTime.now().add(const Duration(minutes: 10));
      return parsed;
    } catch (_) {
      return null;
    }
  }

  @override
  SearchProviderId get id => SearchProviderId.novelia;

  @override
  String get displayName => '轻小说机翻机器人';

  Future<dynamic> _getJson(
    String url, {
    Map<String, dynamic>? queryParameters,
  }) =>
      getJsonShared(
        url,
        queryParameters: queryParameters,
        dio: _customDio,
      );

  final Dio? _customDio;

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    final q = query.text.trim();
    if (q.isEmpty) return const [];
    final page = (query.page - 1).clamp(0, 100);
    final results = await Future.wait<dynamic>([
      _getJson(
        '$_baseUrl/api/wenku',
        queryParameters: {
          'query': q,
          'page': page,
          'pageSize': 12,
          'level': 0,
        },
      ),
      _getJson(
        '$_baseUrl/api/novel',
        queryParameters: {
          'query': q,
          'page': page,
          'pageSize': 12,
          'provider': defaultWebProviders,
          'type': 0,
          'level': 1,
          'translate': 0,
          'sort': 1,
        },
      ),
    ]);
    final out = <BookData>[];
    final seen = <String>{};
    for (final book in [
      ...parseSearchJson(results[0], _baseUrl),
      ...parseWebSearchJson(results[1], _baseUrl),
    ]) {
      if (seen.add(book.md5)) out.add(book);
    }
    return out;
  }

  static List<BookData> parseWebSearchJson(dynamic payload, String baseUrl) {
    final decoded = payload is String ? jsonDecode(payload) : payload;
    if (decoded is! Map) return const [];
    final items = decoded['items'];
    if (items is! List) return const [];
    final out = <BookData>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final providerId = raw['providerId']?.toString().trim() ?? '';
      final novelId = raw['novelId']?.toString().trim() ?? '';
      final title =
          (raw['titleZh'] ?? raw['titleJp'] ?? '').toString().trim();
      if (providerId.isEmpty || novelId.isEmpty || title.isEmpty) continue;
      final total = raw['total'];
      final countLabel = total is num && total > 0 ? ' · $total 章' : '';
      out.add(BookData(
        title: title,
        author: '$providerId.$novelId',
        thumbnail: null,
        link: '$baseUrl/api/novel/$providerId/$novelId',
        md5: 'novelia:web:$providerId:$novelId',
        info: '中文, Web 机翻分章$countLabel',
        source: '轻小说机翻机器人',
      ));
    }
    return out;
  }

  static List<BookData> parseSearchJson(dynamic payload, String baseUrl) {
    final decoded = payload is String ? jsonDecode(payload) : payload;
    if (decoded is! Map) return const [];
    final items = decoded['items'];
    if (items is! List) return const [];
    final out = <BookData>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final id = raw['id']?.toString().trim() ?? '';
      final title =
          (raw['titleZh'] ?? raw['title'] ?? '').toString().trim();
      if (id.isEmpty || title.isEmpty) continue;
      final cover = raw['cover']?.toString().trim();
      out.add(BookData(
        title: title,
        author: '轻小说机翻机器人',
        thumbnail: (cover != null && cover.isNotEmpty) ? cover : null,
        link: '$baseUrl/api/wenku/$id',
        md5: 'novelia:$id',
        info: '中文, 轻小说, EPUB',
        source: '轻小说机翻机器人',
      ));
    }
    return out;
  }

  /// Fetches full metadata & direct EPUB (or linked Web novel) download target.
  Future<BookInfoData?> bookInfo(String url) async {
    final decoded = await _getJson(url);
    if (decoded is! Map) return null;

    // Web novel endpoint: /api/novel/<provider>/<novelId>
    final uri = Uri.tryParse(url);
    final segs = uri?.pathSegments ?? const <String>[];
    if (segs.length >= 4 && segs[0] == 'api' && segs[1] == 'novel') {
      final providerId = segs[2];
      final novelId = segs[3];
      final title =
          (decoded['titleZh'] ?? decoded['titleJp'] ?? '').toString().trim();
      if (title.isEmpty) return null;
      final authorsRaw = decoded['authors'];
      final author = authorsRaw is List && authorsRaw.isNotEmpty
          ? authorsRaw
              .map((e) => e is Map ? (e['name'] ?? '').toString() : e.toString())
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .join(' / ')
          : '$providerId.$novelId';
      final intro =
          (decoded['introductionZh'] ?? decoded['introductionJp'] ?? '')
              .toString()
              .trim();
      final toc = decoded['toc'];
      final tocCount = toc is List ? toc.length : 0;
      return BookInfoData(
        title: title,
        author: author.isEmpty ? '$providerId.$novelId' : author,
        thumbnail: null,
        link: url,
        md5: 'novelia:web:$providerId:$novelId',
        publisher: '轻小说机翻机器人',
        info: [
          '中文',
          'Web 机翻分章',
          if (tocCount > 0) '共 $tocCount 章',
        ].join(', '),
        description: intro.isNotEmpty ? intro : null,
        format: 'epub',
        mirror: 'chapter://novelia/$providerId/$novelId',
        isFastDownload: false,
      );
    }

    final title =
        (decoded['titleZh'] ?? decoded['title'] ?? '').toString().trim();
    if (title.isEmpty) return null;

    final id = uri?.pathSegments.lastOrNull ?? '';
    final authorsRaw = decoded['authors'];
    final author = authorsRaw is List && authorsRaw.isNotEmpty
        ? authorsRaw.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join(' / ')
        : 'Unknown';
    final cover = decoded['cover']?.toString().trim();
    final intro = decoded['introduction']?.toString().trim() ?? '';
    final publisher = decoded['publisher']?.toString().trim();

    final volumeZh = (decoded['volumeZh'] is List)
        ? [
            for (final v in decoded['volumeZh'] as List)
              if (v.toString().trim().isNotEmpty) v.toString().trim(),
          ]
        : const <String>[];
    final webIds = (decoded['webIds'] is List)
        ? [
            for (final w in decoded['webIds'] as List)
              if (w.toString().trim().isNotEmpty) w.toString().trim(),
          ]
        : const <String>[];

    String? mirror;
    bool isFast = false;
    String format = 'epub';
    if (volumeZh.isNotEmpty && id.isNotEmpty) {
      final firstVol = volumeZh.first;
      mirror = '$_baseUrl/files-wenku/$id/${Uri.encodeComponent(firstVol)}';
      isFast = true;
      if (firstVol.toLowerCase().endsWith('.txt')) format = 'txt';
    } else if (webIds.isNotEmpty) {
      mirror = 'chapter://novelia/${webIds.first}';
    }

    return BookInfoData(
      title: title,
      author: author.isEmpty ? 'Unknown' : author,
      thumbnail: (cover != null && cover.isNotEmpty) ? cover : null,
      link: url,
      md5: 'novelia:$id',
      publisher: (publisher != null && publisher.isNotEmpty)
          ? publisher
          : '轻小说机翻机器人',
      info: [
        '中文',
        '轻小说',
        if (volumeZh.isNotEmpty) 'EPUB (${volumeZh.length} 卷)'
        else if (webIds.isNotEmpty) 'Web 机翻分章',
      ].join(', '),
      description: intro.isNotEmpty ? intro : null,
      format: format,
      mirror: mirror,
      isFastDownload: isFast,
    );
  }

  /// Fetches Web novel chapter TOC from `/api/novel/<provider>/<novelId>`.
  Future<List<ChapterRef>> fetchWebToc(String webId) async {
    final decoded = await _getJson('$_baseUrl/api/novel/$webId');
    final toc = decoded is Map ? decoded['toc'] : null;
    if (toc is! List) return const [];
    final out = <ChapterRef>[];
    for (final raw in toc) {
      if (raw is! Map) continue;
      final cid = raw['chapterId']?.toString().trim() ?? '';
      if (cid.isEmpty) continue;
      final title =
          (raw['titleZh'] ?? raw['titleJp'] ?? '第 ${out.length + 1} 章')
              .toString()
              .trim();
      out.add(ChapterRef(
        title: title,
        url: '$_baseUrl/api/novel/$webId/chapter/$cid',
      ));
    }
    return out;
  }

  /// Fetches Chinese translated paragraphs (Sakura > GPT > Youdao > Baidu).
  Future<String> fetchWebChapterText(String chapterApiUrl) async {
    final decoded = await _getJson(chapterApiUrl);
    if (decoded is! Map) throw Exception('无效章节响应');
    for (final key in const [
      'sakuraParagraphs',
      'gptParagraphs',
      'youdaoParagraphs',
      'baiduParagraphs',
      'paragraphs',
    ]) {
      final list = decoded[key];
      if (list is List && list.isNotEmpty) {
        return list.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join('\n');
      }
    }
    throw Exception('该章节暂无可用中文译文');
  }
}
