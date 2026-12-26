// Locale-aware trending recommendations & genre listings:
// - Chinese locales (`zh*`) use fast direct domestic sources (WeRead + Douban)
//   that work cleanly from mainland China without VPN timeouts.
// - Non-Chinese locales use OpenLibrary JSON + GoodReads + PRH with short
//   timeouts and automatically fall back across regions + persistent cache
//   so one unreachable network never blanks out Home.

// Dart imports:
import 'dart:convert';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/goodreads.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/open_library.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/search_manager.dart';

const String _browserUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/125.0 Safari/537.36';

const Map<String, String> _doubanCoverHeaders = {
  'Referer': 'https://book.douban.com/',
  'User-Agent': _browserUserAgent,
};

const Map<String, String> _browserHeaders = {
  'User-Agent': _browserUserAgent,
};

String _normalizeCoverUrl(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return '';
  if (trimmed.startsWith('http://')) {
    return 'https://${trimmed.substring('http://'.length)}';
  }
  return trimmed;
}

/// Descriptive category item for Chinese (`zh*`) home genre listings.
@immutable
class ChineseGenreItem {
  const ChineseGenreItem({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.icon,
    this.iconAsset,
    this.providerId,
  });

  final String title;
  final String subtitle;
  final String tag;
  final IconData icon;
  final String? iconAsset;

  /// When non-null, this recommendation entry is tied to a specific search
  /// provider and automatically hidden when that provider is disabled.
  final SearchProviderId? providerId;
}

const List<ChineseGenreItem> chineseCategories = [
  ChineseGenreItem(
    title: '微信读书 · 总榜',
    subtitle: '微信读书全站热门畅销好书总榜，直连秒开',
    tag: 'weread:all',
    icon: Icons.auto_stories_rounded,
  ),
  ChineseGenreItem(
    title: '微信读书 · 飙升榜',
    subtitle: '近期阅读热度上升最快的人气图书',
    tag: 'weread:rising',
    icon: Icons.trending_up_rounded,
  ),
  ChineseGenreItem(
    title: '微信读书 · 热搜榜',
    subtitle: '读者近期主动搜索与讨论最多的热门书目',
    tag: 'weread:hot_search',
    icon: Icons.local_fire_department_rounded,
  ),
  ChineseGenreItem(
    title: '微信读书 · 新书榜',
    subtitle: '近期上线上架的优质中文新书推荐',
    tag: 'weread:newbook',
    icon: Icons.fiber_new_rounded,
  ),
  ChineseGenreItem(
    title: '豆瓣读书 · 畅销榜',
    subtitle: '豆瓣近期热销与热门关注的代表书单',
    tag: 'douban:book_bestseller',
    icon: Icons.menu_book_rounded,
  ),
  ChineseGenreItem(
    title: '豆瓣 · 虚构类热门',
    subtitle: '豆瓣热门小说、科幻悬疑与文学虚构佳作',
    tag: 'douban:book_fiction',
    icon: Icons.psychology_alt_rounded,
  ),
  ChineseGenreItem(
    title: '豆瓣 · 非虚构类热门',
    subtitle: '历史传记、社科人文与科普经管高分非虚构',
    tag: 'douban:book_nonfiction',
    icon: Icons.history_edu_rounded,
  ),
  ChineseGenreItem(
    title: '豆瓣 · 新书速递',
    subtitle: '豆瓣近期新出版中文口碑新书速览',
    tag: 'douban:book_latest',
    icon: Icons.bookmarks_rounded,
  ),
  ChineseGenreItem(
    title: '番茄小说 · 男频热榜',
    subtitle: '番茄小说男频高人气热门网文排行',
    tag: 'fanqie:male_hot',
    icon: Icons.whatshot_rounded,
  ),
  ChineseGenreItem(
    title: '番茄小说 · 女频热榜',
    subtitle: '番茄小说女频热门言情与口碑榜单',
    tag: 'fanqie:female_hot',
    icon: Icons.favorite_outline_rounded,
  ),
  ChineseGenreItem(
    title: '番茄小说 · 完结热榜',
    subtitle: '番茄小说已完结高人气作品，更易检索完整版',
    tag: 'fanqie:finished_hot',
    icon: Icons.task_alt_rounded,
  ),
  ChineseGenreItem(
    title: '豆瓣读书 · Top250',
    subtitle: '豆瓣高分经典出版图书总榜（250 本口碑佳作）',
    tag: 'douban:book_top250',
    icon: Icons.workspace_premium_rounded,
  ),
  ChineseGenreItem(
    title: '轻小说文库 · 热门榜',
    subtitle: '轻小说文库热门日轻排行（免登录直下插图 EPUB）',
    tag: 'wenku8:heat',
    icon: Icons.auto_stories_rounded,
    iconAsset: 'assets/icons/sources/wenku8.png',
    providerId: SearchProviderId.wenku8,
  ),
  ChineseGenreItem(
    title: 'SF轻小说 · 排行榜',
    subtitle: 'SF轻小说月票榜 / 打赏榜 / 热销榜，直连可用',
    tag: 'sfacg:month',
    icon: Icons.auto_awesome_rounded,
    iconAsset: 'assets/icons/sources/sfacg.png',
    providerId: SearchProviderId.sfacg,
  ),
  ChineseGenreItem(
    title: 'CopyManga · 轻小说热门',
    subtitle: 'CopyManga 轻小说高人气排行（含日轻与繁中）',
    tag: 'copymanga:popular',
    icon: Icons.menu_book_rounded,
    iconAsset: 'assets/icons/sources/copymanga.png',
    providerId: SearchProviderId.copymanga,
  ),
  ChineseGenreItem(
    title: '轻小说机翻机器人 · 热门榜',
    subtitle: 'Novelia 网络轻小说热门点击排行（支持切换更新与文库）',
    tag: 'novelia:hot',
    icon: Icons.translate_rounded,
    iconAsset: 'assets/icons/sources/novelia.png',
    providerId: SearchProviderId.novelia,
  ),
  ChineseGenreItem(
    title: '苦瓜书盘 · 首页推荐',
    subtitle: '苦瓜书盘近期精选中文电子书推荐',
    tag: 'home:kgbook',
    icon: Icons.library_books_outlined,
    iconAsset: 'assets/icons/sources/kgbook.png',
    providerId: SearchProviderId.kgbook,
  ),
  ChineseGenreItem(
    title: '笔趣阁 · 首页推荐',
    subtitle: '笔趣阁多镜像首页精选热门网文',
    tag: 'home:xbiqugeInfo',
    icon: Icons.auto_stories_outlined,
    iconAsset: 'assets/icons/sources/xbiqugeInfo.png',
    providerId: SearchProviderId.xbiqugeInfo,
  ),
  ChineseGenreItem(
    title: '全本小说网 · 首页推荐',
    subtitle: '全本小说网完结精品首页推荐',
    tag: 'home:quanben',
    icon: Icons.task_alt_outlined,
    iconAsset: 'assets/icons/sources/quanben.png',
    providerId: SearchProviderId.quanben,
  ),
  ChineseGenreItem(
    title: '顶点小说 · 首页推荐',
    subtitle: '顶点小说首页强推热门网文',
    tag: 'home:dingdian888',
    icon: Icons.star_outline_rounded,
    iconAsset: 'assets/icons/sources/dingdian888.png',
    providerId: SearchProviderId.dingdian888,
  ),
  ChineseGenreItem(
    title: '速读谷 · 首页推荐',
    subtitle: '速读谷首页精选连载与完结网文',
    tag: 'home:sudugu',
    icon: Icons.flash_on_outlined,
    iconAsset: 'assets/icons/sources/sudugu.png',
    providerId: SearchProviderId.sudugu,
  ),
  ChineseGenreItem(
    title: '书海阁 · 首页推荐',
    subtitle: '书海阁小说网首页热门与强推作品',
    tag: 'home:shuhaige',
    icon: Icons.import_contacts_outlined,
    iconAsset: 'assets/icons/sources/shuhaige.png',
    providerId: SearchProviderId.shuhaige,
  ),
  ChineseGenreItem(
    title: '17K小说网 · 热门榜',
    subtitle: '老牌男频都市、玄幻与仙侠网文榜单',
    tag: 'n17k:rank',
    icon: Icons.local_fire_department_outlined,
    iconAsset: 'assets/icons/sources/n17k.png',
  ),
  ChineseGenreItem(
    title: '七猫中文网 · 热门榜',
    subtitle: '免费网文高频阅读人气榜单',
    tag: 'qimao:rank',
    icon: Icons.bolt_rounded,
    iconAsset: 'assets/icons/sources/qimao.png',
  ),
  ChineseGenreItem(
    title: '纵横中文网 · 热门榜',
    subtitle: '玄幻、仙侠与历史网文热门排行',
    tag: 'zongheng:rank',
    icon: Icons.emoji_events_rounded,
    iconAsset: 'assets/icons/sources/zongheng.png',
  ),
];

/// Strips promotional parenthetical edition/adaptation notes from chart titles
/// so tapping a recommended book searches the core title cleanly.
String cleanBookSearchTitle(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';

  var cleaned = trimmed.replaceAll(
    RegExp(
      r'\s*[（(][^）)]*(?:影视原著|原著|电视剧|电影|全[一二三四五六七八九十\d]+[册卷部集]|精校|精装|珍藏|典藏|纪念|修订|增订|完整|未删节|周年|作品系列|系列|套装|版)[^）)]*[）)]\s*$',
    ),
    '',
  );
  cleaned = cleaned.replaceAll(RegExp(r'\s*[（(]\s*[）)]\s*$'), '').trim();
  return cleaned.isEmpty ? trimmed : cleaned;
}

Map<String, dynamic>? _decodeJsonObject(dynamic payload) {
  if (payload is Map<String, dynamic>) return payload;
  if (payload is Map) {
    return payload.map((k, v) => MapEntry(k.toString(), v));
  }
  if (payload is String && payload.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {
      return null;
    }
  }
  return null;
}

List<TrendingBookData> parseWeReadBookList(dynamic jsonPayload) {
  final decoded = _decodeJsonObject(jsonPayload);
  if (decoded == null) return const [];
  final rawBooks = decoded['books'];
  if (rawBooks is! List) return const [];

  final results = <TrendingBookData>[];
  for (final item in rawBooks) {
    if (item is! Map) continue;
    final info = item['bookInfo'] is Map ? item['bookInfo'] as Map : item;
    final title = info['title']?.toString().trim() ?? '';
    if (title.isEmpty) continue;
    final author = info['author']?.toString().trim();
    final cover = _normalizeCoverUrl(info['cover']?.toString());
    results.add(TrendingBookData(
      title: title,
      thumbnail: cover,
      author: (author == null || author.isEmpty) ? null : author,
      searchQuery: cleanBookSearchTitle(title),
      coverHeaders: _browserHeaders,
    ));
  }
  return results;
}

List<TrendingBookData> parseDoubanCollection(dynamic jsonPayload) {
  final decoded = _decodeJsonObject(jsonPayload);
  if (decoded == null) return const [];
  final items = decoded['subject_collection_items'];
  if (items is! List) return const [];

  final results = <TrendingBookData>[];
  for (final item in items) {
    if (item is! Map) continue;
    final title = item['title']?.toString().trim() ?? '';
    if (title.isEmpty) continue;
    final coverMap = item['cover'];
    final picMap = item['pic'];
    var coverUrl = coverMap is Map
        ? _normalizeCoverUrl(coverMap['url']?.toString())
        : '';
    if (coverUrl.isEmpty) {
      coverUrl = _normalizeCoverUrl(item['cover_url']?.toString());
    }
    if (coverUrl.isEmpty && picMap is Map) {
      coverUrl = _normalizeCoverUrl(
        (picMap['large'] ?? picMap['normal'])?.toString(),
      );
    }
    final infoStr = (item['info']?.toString().trim().isNotEmpty ?? false)
        ? item['info'].toString().trim()
        : (item['card_subtitle']?.toString().trim() ?? '');
    final author = infoStr.isNotEmpty
        ? infoStr.split('/').first.trim()
        : null;
    results.add(TrendingBookData(
      title: title,
      thumbnail: coverUrl,
      author: (author == null || author.isEmpty) ? null : author,
      searchQuery: cleanBookSearchTitle(title),
      coverHeaders: _doubanCoverHeaders,
    ));
  }
  return results;
}

List<TrendingBookData> parseOpenLibraryTrendingJson(dynamic jsonPayload) {
  final decoded = _decodeJsonObject(jsonPayload);
  if (decoded == null) return const [];
  final works = decoded['works'];
  if (works is! List) return const [];

  final results = <TrendingBookData>[];
  for (final work in works) {
    if (work is! Map) continue;
    final title = work['title']?.toString().trim() ?? '';
    if (title.isEmpty) continue;
    final authors = work['author_name'];
    final author = authors is List && authors.isNotEmpty
        ? authors.first.toString().trim()
        : null;
    final coverId = work['cover_i'];
    final thumbnail = coverId != null && coverId.toString().trim().isNotEmpty
        ? 'https://covers.openlibrary.org/b/id/${coverId.toString().trim()}-M.jpg'
        : '';
    results.add(TrendingBookData(
      title: title,
      thumbnail: thumbnail,
      author: (author == null || author.isEmpty) ? null : author,
      searchQuery: cleanBookSearchTitle(title),
    ));
  }
  return results;
}

Dio _defaultRecommendationsDio() {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 6),
      sendTimeout: const Duration(seconds: 5),
      headers: _browserHeaders,
    ),
  );
  NetworkConfigService.instance.configureDio(dio);
  return dio;
}

Future<List<TrendingBookData>> fetchWeReadCategory(
  String slug, {
  int maxIndex = 0,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  final cleanSlug = slug.trim();
  if (cleanSlug.isEmpty) return const [];
  try {
    final suffix = maxIndex > 0 ? '&maxIndex=$maxIndex' : '';
    final response = await client.get<dynamic>(
      'https://weread.qq.com/web/bookListInCategory/$cleanSlug?rank=1$suffix',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (response.statusCode != 200 || response.data == null) {
      return const [];
    }
    return parseWeReadBookList(response.data);
  } catch (e) {
    AppLogger().warning(
      'WeRead recommendation fetch failed',
      tag: 'Recommendations',
      metadata: {'slug': cleanSlug, 'error': '$e'},
    );
    return const [];
  }
}

Future<List<TrendingBookData>> fetchDoubanCollection(
  String slug, {
  int start = 0,
  int count = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  final cleanSlug = slug.trim();
  if (cleanSlug.isEmpty) return const [];
  try {
    final response = await client.get<dynamic>(
      'https://m.douban.com/rexxar/api/v2/subject_collection/$cleanSlug/items?start=$start&count=$count',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
        headers: const {
          'Referer': 'https://m.douban.com/book/',
          'User-Agent':
              'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
                  'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 '
                  'Mobile/15E148 Safari/604.1',
        },
      ),
    );
    if (response.statusCode != 200 || response.data == null) {
      return const [];
    }
    return parseDoubanCollection(response.data);
  } catch (e) {
    AppLogger().warning(
      'Douban recommendation fetch failed',
      tag: 'Recommendations',
      metadata: {'slug': cleanSlug, 'error': '$e'},
    );
    return const [];
  }
}

Future<List<TrendingBookData>> fetchOpenLibraryTrending({
  int limit = 30,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final response = await client.get<dynamic>(
      'https://openlibrary.org/trending/daily.json?limit=$limit',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (response.statusCode != 200 || response.data == null) {
      return const [];
    }
    return parseOpenLibraryTrendingJson(response.data);
  } catch (e) {
    AppLogger().warning(
      'OpenLibrary trending JSON fetch failed',
      tag: 'Recommendations',
      metadata: {'error': '$e'},
    );
    return const [];
  }
}

List<TrendingBookData> _interleaveAndDedupe(List<List<TrendingBookData>> lists) {
  final merged = <TrendingBookData>[];
  final seen = <String>{};
  var maxLen = 0;
  for (final l in lists) {
    if (l.length > maxLen) maxLen = l.length;
  }
  for (var i = 0; i < maxLen; i++) {
    for (final list in lists) {
      if (i >= list.length) continue;
      final item = list[i];
      final key = (item.searchQuery ?? item.title ?? '').trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      merged.add(item);
    }
  }
  return merged;
}

String _encodeTrendingCache(List<TrendingBookData> items) {
  final payload = [
    for (final item in items.take(30))
      <String, dynamic>{
        'title': item.title,
        'thumbnail': item.thumbnail,
        if (item.author != null) 'author': item.author,
        if (item.searchQuery != null) 'searchQuery': item.searchQuery,
        if (item.coverHeaders != null) 'coverHeaders': item.coverHeaders,
      },
  ];
  return jsonEncode(payload);
}

List<TrendingBookData> _decodeTrendingCache(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    final items = <TrendingBookData>[];
    for (final entry in decoded) {
      if (entry is! Map) continue;
      final title = entry['title']?.toString().trim() ?? '';
      if (title.isEmpty) continue;
      final rawHeaders = entry['coverHeaders'];
      Map<String, String>? coverHeaders;
      if (rawHeaders is Map) {
        coverHeaders = rawHeaders.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      }
      final author = entry['author']?.toString().trim();
      final query = entry['searchQuery']?.toString().trim();
      items.add(TrendingBookData(
        title: title,
        thumbnail: entry['thumbnail']?.toString() ?? '',
        author: (author == null || author.isEmpty) ? null : author,
        searchQuery: (query == null || query.isEmpty) ? null : query,
        coverHeaders: coverHeaders,
      ));
    }
    return items;
  } catch (_) {
    return const [];
  }
}

/// Fetches locale-appropriate trending books (`zh*` -> WeRead + Douban; other
/// locales -> OpenLibrary JSON + GoodReads + PenguinRandomHouse), falling back
/// to the opposite region's feeds and then a persistent last-good cache.
Future<List<TrendingBookData>> fetchTrendingForLanguage(
  String languageCode, {
  Dio? dio,
  PreferenceStore? cacheStore,
}) async {
  final isChinese = languageCode.toLowerCase().startsWith('zh');
  final cacheKey = 'trending_cache_v1_${isChinese ? 'zh' : 'en'}';
  final store = cacheStore ??
      (dio == null ? DbPreferenceStore(database: MyLibraryDb.instance) : null);

  Future<List<List<TrendingBookData>>> fetchDomestic() =>
      Future.wait<List<TrendingBookData>>([
        fetchWeReadCategory('all', dio: dio),
        fetchWeReadCategory('rising', dio: dio),
        fetchDoubanCollection('book_bestseller', dio: dio),
      ]);

  Future<List<List<TrendingBookData>>> fetchOverseas() =>
      Future.wait<List<TrendingBookData>>([
        fetchOpenLibraryTrending(dio: dio),
        GoodReads().trendingBooks(dio: dio),
        PenguinRandomHouse().trendingBooks(dio: dio),
      ]);

  final primary = await (isChinese ? fetchDomestic() : fetchOverseas());
  final primaryMerged = _interleaveAndDedupe(primary);

  if (primaryMerged.isNotEmpty) {
    if (store != null) {
      try {
        await store.write(cacheKey, _encodeTrendingCache(primaryMerged));
      } catch (_) {
        // Best-effort cache write must never break trending display.
      }
    }
    return primaryMerged;
  }

  // Primary region feed failed/empty: prefer same-language cache BEFORE falling
  // back to the opposite region so Chinese users don't get English books on a
  // brief Wi-Fi hiccup (and never pollute the Chinese cache with English books).
  if (store != null) {
    try {
      final cached = _decodeTrendingCache(await store.read(cacheKey));
      if (cached.isNotEmpty) return cached;
    } catch (_) {
      // Fall through to opposite-region fallback below.
    }
  }

  final fallback = await (isChinese ? fetchOverseas() : fetchDomestic());
  final fallbackMerged = _interleaveAndDedupe(fallback);
  if (fallbackMerged.isNotEmpty) {
    return fallbackMerged;
  }

  throw Exception('No trending recommendations available');
}

const Duration _fanqieCacheTtl = Duration(minutes: 15);
final Map<String, ({String title, String? author})> _fanqiePageMetaCache = {};
final Map<String, ({DateTime fetchedAt, List<TrendingBookData> items})>
    _fanqieCategoryCache = {};

const Map<String, String> _fanqieSlugQueries = {
  'male_hot':
      'gender=1&category_id=-1&creation_status=-1&word_count=-1&book_type=-1&sort=0',
  'female_hot':
      'gender=0&category_id=-1&creation_status=-1&word_count=-1&book_type=-1&sort=0',
  'finished_hot':
      'gender=-1&category_id=-1&creation_status=0&word_count=-1&book_type=-1&sort=0',
  'light_novel':
      'gender=1&category_id=718&creation_status=-1&word_count=-1&book_type=-1&sort=0',
};

String _decodeBasicHtmlEntities(String text) {
  return text
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
}

bool _hasPuaChars(String text) => RegExp(r'[\uE000-\uF8FF]').hasMatch(text);

/// Extracts `(bookId, cover)` pairs from Fanqie's library JSON endpoint.
/// Note: `book_name` and `author` in that JSON carry PUA font obfuscation, so
/// plaintext metadata is resolved separately from `/page/<bookId>`.
List<({String bookId, String cover})> parseFanqieLibraryBookIds(
    dynamic jsonPayload) {
  final decoded = _decodeJsonObject(jsonPayload);
  if (decoded == null) return const [];
  final data = _decodeJsonObject(decoded['data']);
  final rawBooks = data?['book_list'];
  if (rawBooks is! List) return const [];

  final items = <({String bookId, String cover})>[];
  for (final raw in rawBooks) {
    if (raw is! Map) continue;
    final bookId = (raw['book_id'] ?? raw['bookId'])?.toString().trim() ?? '';
    if (bookId.isEmpty) continue;
    final cover =
        _normalizeCoverUrl((raw['thumb_url'] ?? raw['thumbUrl'])?.toString());
    items.add((bookId: bookId, cover: cover));
  }
  return items;
}

/// Extracts plaintext title and optional author from a Fanqie `/page/<bookId>`
/// HTML page, rejecting obfuscated (PUA) or generic site titles.
({String title, String? author})? parseFanqieBookPageMeta(String html) {
  final titleMatch =
      RegExp(r'<title>(.*?)</title>', caseSensitive: false, dotAll: true)
          .firstMatch(html);
  if (titleMatch == null) return null;

  var title = _decodeBasicHtmlEntities(titleMatch.group(1) ?? '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  title = title
      .replaceFirst(RegExp(r'完整版在线免费阅读.*$'), '')
      .replaceFirst(RegExp(r'在线免费阅读.*$'), '')
      .replaceFirst(RegExp(r'最新章节.*$'), '')
      .replaceFirst(RegExp(r'_[^_]*番茄小说官网$'), '')
      .replaceFirst(RegExp(r'_番茄小说官网$'), '')
      .trim();

  if (title.isEmpty ||
      title == '番茄小说官网' ||
      title == '小说排行榜' ||
      _hasPuaChars(title)) {
    return null;
  }

  String? author;
  final authorMatch = RegExp(
    r'<span[^>]*class="[^"]*author-name-text[^"]*"[^>]*>([^<]+)<',
    caseSensitive: false,
  ).firstMatch(html);
  if (authorMatch != null) {
    final cleanedAuthor = _decodeBasicHtmlEntities(authorMatch.group(1) ?? '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleanedAuthor.isNotEmpty && !_hasPuaChars(cleanedAuthor)) {
      author = cleanedAuthor;
    }
  }

  return (title: title, author: author);
}

Future<({String title, String? author})?> _fetchFanqieBookMeta(
  Dio client,
  String bookId, {
  required bool useCache,
}) async {
  if (useCache) {
    final cached = _fanqiePageMetaCache[bookId];
    if (cached != null) return cached;
  }
  try {
    final response = await client.get<dynamic>(
      'https://fanqienovel.com/page/$bookId',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (response.statusCode != 200 || response.data == null) {
      return null;
    }
    final meta = parseFanqieBookPageMeta(response.data.toString());
    if (meta != null && useCache) {
      _fanqiePageMetaCache[bookId] = meta;
    }
    return meta;
  } catch (_) {
    return null;
  }
}

/// Fetches a Fanqie Novel chart (`male_hot`, `female_hot`, `finished_hot`),
/// resolving plaintext metadata from `/page/<bookId>` in bounded concurrency.
Future<List<TrendingBookData>> fetchFanqieRanking(
  String slug, {
  int pageIndex = 0,
  int count = 20,
  Dio? dio,
  bool bypassCache = false,
}) async {
  final cleanSlug = slug.trim();
  final query = _fanqieSlugQueries[cleanSlug];
  if (query == null) return const [];

  final cacheKey = '$cleanSlug:$pageIndex';
  final useCache = dio == null && !bypassCache;
  if (useCache) {
    final cached = _fanqieCategoryCache[cacheKey];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _fanqieCacheTtl) {
      return cached.items;
    }
  }

  final client = dio ?? _defaultRecommendationsDio();
  try {
    final listResp = await client.get<dynamic>(
      'https://fanqienovel.com/api/author/library/book_list/v0/?page_count=$count&page_index=$pageIndex&$query',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (listResp.statusCode != 200 || listResp.data == null) {
      return const [];
    }

    final entries = parseFanqieLibraryBookIds(listResp.data);
    if (entries.isEmpty) return const [];

    const chunkSize = 4;
    final metas =
        List<({String title, String? author})?>.filled(entries.length, null);
    for (var start = 0; start < entries.length; start += chunkSize) {
      final end = (start + chunkSize > entries.length)
          ? entries.length
          : start + chunkSize;
      await Future.wait([
        for (var i = start; i < end; i++)
          () async {
            metas[i] = await _fetchFanqieBookMeta(
              client,
              entries[i].bookId,
              useCache: useCache,
            );
          }(),
      ]);
    }

    final results = <TrendingBookData>[];
    for (var i = 0; i < entries.length; i++) {
      final meta = metas[i];
      if (meta == null) continue;
      results.add(TrendingBookData(
        title: meta.title,
        thumbnail: entries[i].cover,
        author: meta.author,
        searchQuery: cleanBookSearchTitle(meta.title),
        coverHeaders: _browserHeaders,
      ));
    }

    if (useCache && results.isNotEmpty) {
      _fanqieCategoryCache[cacheKey] =
          (fetchedAt: DateTime.now(), items: results);
    }
    return results;
  } catch (e) {
    AppLogger().warning(
      'Fanqie recommendation fetch failed',
      tag: 'Recommendations',
      metadata: {'slug': cleanSlug, 'error': '$e'},
    );
    return const [];
  }
}

List<CategoryBookData> _toCategoryBooks(List<TrendingBookData> items) {
  return [
    for (final b in items)
      CategoryBookData(
        title: b.title,
        thumbnail: b.thumbnail,
        link: '',
        author: b.author,
        searchQuery: b.searchQuery,
        coverHeaders: b.coverHeaders,
      ),
  ];
}

/// Maximum number of entries to load for a ranking/category tag.
/// Douban Top 250 loads the full 250; other rankings default to 100.
int maxItemsForCategoryTag(String tag) {
  if (tag == 'douban:book_top250') return 250;
  return 100;
}

/// Paginated fetch for any ranking/category tag (20 items per page by default).
Future<({List<CategoryBookData> items, bool hasMore})> fetchCategoryPageForTag(
  String tag, {
  int page = 0,
  int pageSize = 20,
  Dio? dio,
}) async {
  final maxItems = maxItemsForCategoryTag(tag);
  final offset = page * pageSize;
  if (offset >= maxItems) {
    return (items: const <CategoryBookData>[], hasMore: false);
  }
  final remaining = maxItems - offset;
  final requestCount = remaining < pageSize ? remaining : pageSize;

  if (tag.startsWith('weread:')) {
    final slug = tag.substring('weread:'.length);
    final raw = await fetchWeReadCategory(slug, maxIndex: offset, dio: dio);
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= 15 && offset + items.length < maxItems,
    );
  }
  if (tag.startsWith('douban:')) {
    final slug = tag.substring('douban:'.length);
    final raw = await fetchDoubanCollection(
      slug,
      start: offset,
      count: requestCount,
      dio: dio,
    );
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= requestCount && offset + items.length < maxItems,
    );
  }
  if (tag.startsWith('fanqie:')) {
    final slug = tag.substring('fanqie:'.length);
    final raw = await fetchFanqieRanking(
      slug,
      pageIndex: page,
      count: requestCount,
      dio: dio,
    );
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= 12 && offset + items.length < maxItems,
    );
  }
  if (tag == 'wenku8:heat') {
    final raw = await fetchWenku8HeatRanking(
      page: page + 1,
      limit: requestCount,
      dio: dio,
    );
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= requestCount && offset + items.length < maxItems,
    );
  }
  if (tag == 'sfacg:rank' ||
      tag == 'sfacg:month' ||
      tag == 'sfacg:reward' ||
      tag == 'sfacg:sales') {
    if (page > 0) {
      return (items: const <CategoryBookData>[], hasMore: false);
    }
    final board = tag == 'sfacg:reward'
        ? 'reward'
        : (tag == 'sfacg:sales' ? 'sales' : 'month');
    final raw = await fetchSfacgRankBoard(board: board, dio: dio);
    return (items: _toCategoryBooks(raw), hasMore: false);
  }
  if (tag == 'copymanga:popular') {
    final raw = await fetchCopyMangaNovelRanking(
      offset: offset,
      limit: requestCount,
      dio: dio,
    );
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= requestCount && offset + items.length < maxItems,
    );
  }
  if (tag == 'novelia:hot') {
    final raw = await fetchNoveliaWebRanking(
      sort: 1,
      page: page,
      limit: requestCount,
      dio: dio,
    );
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= requestCount && offset + items.length < maxItems,
    );
  }
  if (tag == 'novelia:recent') {
    final raw = await fetchNoveliaWebRanking(
      sort: 0,
      page: page,
      limit: requestCount,
      dio: dio,
    );
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= requestCount && offset + items.length < maxItems,
    );
  }
  if (tag == 'novelia:wenku') {
    final raw = await fetchNoveliaWenkuRanking(
      page: page,
      limit: requestCount,
      dio: dio,
    );
    final items = _toCategoryBooks(raw);
    return (
      items: items,
      hasMore: items.length >= requestCount && offset + items.length < maxItems,
    );
  }

  // Single-page HTML / JSON sources: fetch up to 100 items on page 0.
  if (page > 0) {
    return (items: const <CategoryBookData>[], hasMore: false);
  }
  final all = await fetchCategoryForTag(tag, dio: dio);
  return (items: all, hasMore: false);
}

Future<List<CategoryBookData>> fetchCategoryForTag(
  String tag, {
  Dio? dio,
}) async {
  if (tag.startsWith('weread:')) {
    final slug = tag.substring('weread:'.length);
    return _toCategoryBooks(await fetchWeReadCategory(slug, dio: dio));
  }
  if (tag.startsWith('douban:')) {
    final slug = tag.substring('douban:'.length);
    return _toCategoryBooks(
      await fetchDoubanCollection(slug, count: 20, dio: dio),
    );
  }
  if (tag.startsWith('fanqie:')) {
    final slug = tag.substring('fanqie:'.length);
    return _toCategoryBooks(await fetchFanqieRanking(slug, dio: dio));
  }
  if (tag == 'wenku8:heat') {
    return _toCategoryBooks(await fetchWenku8HeatRanking(dio: dio));
  }
  if (tag == 'sfacg:rank' ||
      tag == 'sfacg:month' ||
      tag == 'sfacg:reward' ||
      tag == 'sfacg:sales') {
    final board = tag == 'sfacg:reward'
        ? 'reward'
        : (tag == 'sfacg:sales' ? 'sales' : 'month');
    return _toCategoryBooks(await fetchSfacgRankBoard(board: board, dio: dio));
  }
  if (tag == 'copymanga:popular') {
    return _toCategoryBooks(await fetchCopyMangaNovelRanking(dio: dio));
  }
  if (tag == 'novelia:hot') {
    return _toCategoryBooks(await fetchNoveliaWebRanking(sort: 1, dio: dio));
  }
  if (tag == 'novelia:recent') {
    return _toCategoryBooks(await fetchNoveliaWebRanking(sort: 0, dio: dio));
  }
  if (tag == 'novelia:wenku') {
    return _toCategoryBooks(await fetchNoveliaWenkuRanking(dio: dio));
  }
  if (tag.startsWith('home:')) {
    final siteKey = tag.substring('home:'.length);
    return _toCategoryBooks(
      await fetchSourceHomeRecommendations(siteKey, limit: 100, dio: dio),
    );
  }
  if (tag == 'ciweimao:rank') {
    return _toCategoryBooks(await fetchHtmlRanking(
      url: 'https://www.ciweimao.com/rank-index',
      pattern: RegExp(r'href="https?://www\.ciweimao\.com/book/\d+"[^>]*>([^<]{1,40})</a>'),
      authorLabel: '刺猬猫',
      limit: 100,
      dio: dio,
    ));
  }
  if (tag == 'jjwxc:rank') {
    return _toCategoryBooks(await fetchJjwxcRanking(limit: 100, dio: dio));
  }
  if (tag == 'n17k:rank') {
    return _toCategoryBooks(await fetch17kRanking(limit: 100, dio: dio));
  }
  if (tag == 'qimao:rank') {
    return _toCategoryBooks(await fetchQimaoRanking(limit: 100, dio: dio));
  }
  if (tag == 'zongheng:rank') {
    return _toCategoryBooks(await fetchZonghengRanking(limit: 100, dio: dio));
  }
  return SubCategoriesTypeList().categoriesBooks(url: tag);
}

/// Fetches homepage recommended books for direct book sources that do not
/// publish a dedicated JSON ranking API.
Future<List<TrendingBookData>> fetchSourceHomeRecommendations(
  String siteKey, {
  int limit = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  final baseUrl = InstanceManager().effectiveDirectSiteUrl(siteKey);
  if (baseUrl.isEmpty) return const [];
  final origin = baseUrl.replaceAll(RegExp(r'/+$'), '');
  final targetUrl = siteKey == 'ixdzs8' ? '$origin/hot/' : '$origin/';

  try {
    final resp = await client.get<String>(
      targetUrl,
      options: Options(
        headers: siteKey == 'shuhaige'
            ? const {
                'User-Agent': _browserUserAgent,
                'Cookie': "waf_sc=''; HMACCOUNT=''",
              }
            : _browserHeaders,
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final doc = html_parser.parse(resp.data!);
    final baseUri = Uri.tryParse(targetUrl);
    final seen = <String>{};
    final out = <TrendingBookData>[];

    String? resolveImg(String? raw) {
      final s = raw?.trim() ?? '';
      final lower = s.toLowerCase();
      if (s.isEmpty ||
          lower.contains('nocover') ||
          lower.contains('logo') ||
          lower.endsWith('000.jpg')) {
        return null;
      }
      if (s.startsWith('http://') || s.startsWith('https://')) {
        return _normalizeCoverUrl(s);
      }
      if (s.startsWith('//')) return 'https:$s';
      return baseUri != null ? baseUri.resolve(s).toString() : null;
    }

    void addItem(String title, {String author = '', String? cover}) {
      final clean = title
          .replaceFirst(RegExp(r'^\[[^\]]*\]\s*'), '')
          .replaceFirst(RegExp(r'(?:最新章节|章节列表|文章列表)$'), '')
          .replaceAll(RegExp(r'[《》]'), '')
          .trim();
      if (clean.length < 2 || clean.length > 42) return;
      if (RegExp(r'^(首页|排行|分类|书架|登录|注册|更多|全部|完本|连载|热门|推荐|新书|玄幻|都市|言情|仙侠|科幻|历史|游戏|灵异|武侠|其他|好讀首頁)$')
          .hasMatch(clean)) {
        return;
      }
      if (!seen.add(clean)) return;
      out.add(TrendingBookData(
        title: clean,
        author: author.trim(),
        thumbnail: cover,
      ));
    }

    // 0. Haodoo homepage: pair `<a href="?M=book&P=<id>">书名</a>` with
    // `covers/<id>.jpg` when available in `<div class="covers">`.
    if (siteKey == 'haodoo') {
      final coverByP = <String, String>{};
      for (final a in doc.querySelectorAll('a[href*="M=book"]')) {
        final img = a.querySelector('img[src*="covers/"]');
        if (img == null) continue;
        final href = a.attributes['href'] ?? '';
        final p = RegExp(r'P=([A-Za-z0-9_]+)').firstMatch(href)?.group(1);
        final cover = resolveImg(img.attributes['src']);
        if (p != null && cover != null) coverByP[p] = cover;
      }
      for (final a in doc.querySelectorAll('a[href*="M=book"]')) {
        final text = a.text.trim();
        if (text.length < 2) continue;
        final href = a.attributes['href'] ?? '';
        final p = RegExp(r'P=([A-Za-z0-9_]+)').firstMatch(href)?.group(1);
        final cover = p != null ? coverByP[p] : null;
        addItem(text, author: '好读网', cover: cover);
        if (out.length >= limit) return out;
      }
      if (out.isNotEmpty) return out;
    }

    // 0.5 Kgbook homepage: `ul[class*="block-grid"] li a[title]` wraps `<img>`
    if (siteKey == 'kgbook') {
      for (final a in doc.querySelectorAll('li a[title]')) {
        final imgEl = a.querySelector('img');
        if (imgEl == null) continue;
        final cover = resolveImg(imgEl.attributes['src']);
        final title = (a.attributes['title'] ?? '').trim();
        if (title.isNotEmpty) {
          addItem(title, author: '苦瓜书盘', cover: cover);
          if (out.length >= limit) return out;
        }
      }
    }

    // 0.6 Dingdian888: homepage only carries 7 cover cards; pull featured
    // cover cards concurrently across homepage + key category pages so all
    // returned entries carry real covers.
    if (siteKey == 'dingdian888') {
      void extractDingdianCovers(String pageHtml) {
        final pageDoc = html_parser.parse(pageHtml);
        for (final img in pageDoc.querySelectorAll('img[src*="/files/article/image/"]')) {
          final cover = resolveImg(img.attributes['src']);
          if (cover == null) continue;
          final rawTitle = (img.attributes['alt'] ?? img.parent?.attributes['title'] ?? '').trim();
          if (rawTitle.isEmpty) continue;
          addItem(rawTitle, author: '顶点小说', cover: cover);
          if (out.length >= limit) return;
        }
      }

      extractDingdianCovers(resp.data!);
      if (out.length < limit) {
        const extraPaths = [
          '/sort/9_1/',
          '/sort/1_1/',
          '/sort/2_1/',
          '/sort/3_1/',
          '/sort/5_1/',
        ];
        final pages = await Future.wait(
          extraPaths.map((p) async {
            try {
              final r = await client.get<String>(
                '$origin$p',
                options: Options(
                  headers: _browserHeaders,
                  responseType: ResponseType.plain,
                  validateStatus: (_) => true,
                ),
              );
              return r.statusCode == 200 ? r.data : null;
            } catch (_) {
              return null;
            }
          }),
        );
        for (final pageHtml in pages) {
          if (pageHtml == null) continue;
          extractDingdianCovers(pageHtml);
          if (out.length >= limit) return out;
        }
      }
      if (out.isNotEmpty) return out;
    }

    // 1. Rich card containers with covers (xbiqugeInfo / shuhaige / quanben / sudugu / kgbook / dingdian888)
    for (final card in doc.querySelectorAll(
      '.item, .list2, .box.hot dl, .hot dl, dl, .novelslist .top, .u-list li, .channel-item, .list-item, .list-group-item, .bookbox, .media, article',
    )) {
      final imgEl = card.querySelector('img');
      final rawImg = imgEl?.attributes['data-original'] ??
          imgEl?.attributes['data-src'] ??
          imgEl?.attributes['src'];
      final cover = resolveImg(rawImg);
      final a = card.querySelector(
        'dd h3 a, h3 a, h2 a, h4 a, .bname a, .name a, a[title]',
      ) ??
          card.querySelectorAll('a').where((el) => el.text.trim().length >= 2).firstOrNull;
      final title = (a?.attributes['title'] ??
              (a?.text.trim().isNotEmpty == true ? a!.text : null) ??
              imgEl?.attributes['alt'] ??
              '')
          .trim();
      if (title.isEmpty) continue;
      final author = card
              .querySelector(
                '.author, .zuo, span[itemprop="author"], .bauthor, dd.book_other span, dd span',
              )
              ?.text
              .replaceFirst(RegExp(r'^作者[：:]\s*'), '')
              .trim() ??
          '';
      addItem(title, author: author, cover: cover);
      if (out.length >= limit) return out;
    }

    // 1.5 Cover-bearing image links directly on homepage (e.g. dingdian888 / kgbook / xbiquge)
    if (out.length < limit) {
      for (final a in doc.querySelectorAll('a')) {
        final imgEl = a.querySelector('img');
        if (imgEl == null) continue;
        final rawImg = imgEl.attributes['data-original'] ??
            imgEl.attributes['data-src'] ??
            imgEl.attributes['src'];
        final cover = resolveImg(rawImg);
        if (cover == null) continue;
        final title = (a.attributes['title'] ??
                imgEl.attributes['alt'] ??
                a.text)
            .trim();
        if (title.isNotEmpty) {
          addItem(title, cover: cover);
          if (out.length >= limit) return out;
        }
      }
    }

    // 2. Fallback link lists (text-only homepage blocks)
    for (final a in doc.querySelectorAll(
      '.fen_4 a, .r a, .l a, ul.list3 a, li a[href*="/book/"], li a[href*="/xiaoshuo/"], li a[href*="/n/"], li a[href*="/read/"], a[href*="M=book"]',
    )) {
      final href = a.attributes['href']?.trim() ?? '';
      if (href.isEmpty || href.startsWith('javascript:') || href == '#') {
        continue;
      }
      addItem((a.attributes['title'] ?? a.text).trim());
      if (out.length >= limit) break;
    }

    return out;
  } catch (_) {
    return const [];
  }
}

/// Fetches Wenku8 Library (`wenku8.ywy.moe`) heat-sorted light novels.
Future<List<TrendingBookData>> fetchWenku8HeatRanking({
  int page = 1,
  int limit = 20,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      'https://wenku8.ywy.moe/api/books',
      queryParameters: {'sort': 'heat', 'page': page, 'limit': limit},
      options: Options(
        headers: const {'Referer': 'https://wenku8.ywy.moe/'},
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final decoded = jsonDecode(resp.data.toString());
    if (decoded is! Map) return const [];
    final items = decoded['items'];
    if (items is! List) return const [];
    final out = <TrendingBookData>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final title = raw['title']?.toString().trim() ?? '';
      if (title.isEmpty) continue;
      final author = raw['author']?.toString().trim() ?? '轻小说文库';
      final rawCover = raw['coverUrl']?.toString().trim() ?? '';
      final cover = rawCover.isEmpty
          ? null
          : (rawCover.startsWith('http')
              ? rawCover
              : 'https://wenku8.ywy.moe${rawCover.startsWith('/') ? '' : '/'}$rawCover');
      out.add(TrendingBookData(
        title: title,
        author: author.isEmpty ? '轻小说文库' : author,
        thumbnail: cover,
      ));
      if (out.length >= limit) break;
    }
    return out;
  } catch (_) {
    return const [];
  }
}

/// Fetches Novelia public web-novel ranking (`n.novelia.cc/api/novel`).
/// [sort] = 1 for hot/clicks (`点击`), 0 for recently updated (`更新`).
Future<List<TrendingBookData>> fetchNoveliaWebRanking({
  int sort = 1,
  int page = 0,
  int limit = 20,
  Dio? dio,
}) async {
  final baseUrl = InstanceManager()
      .effectiveDirectSiteUrl('novelia')
      .replaceAll(RegExp(r'/+$'), '');
  final origin = baseUrl.isEmpty ? 'https://n.novelia.cc' : baseUrl;
  final decoded = await NoveliaProvider.getJsonShared(
    '$origin/api/novel',
    queryParameters: {
      'page': page,
      'pageSize': limit,
      'query': '',
      'provider': NoveliaProvider.defaultWebProviders,
      'type': 0,
      'level': 1,
      'translate': 0,
      'sort': sort,
    },
    dio: dio,
  );
  final items = decoded is Map ? decoded['items'] : null;
  if (items is! List) return const [];
  final out = <TrendingBookData>[];
  for (final raw in items) {
    if (raw is! Map) continue;
    final title = (raw['titleZh'] ?? raw['titleJp'] ?? '').toString().trim();
    if (title.isEmpty) continue;
    final providerId = raw['providerId']?.toString().trim() ?? '';
    final novelId = raw['novelId']?.toString().trim() ?? '';
    final total = raw['total'];
    final sub = [
      if (providerId.isNotEmpty && novelId.isNotEmpty) '$providerId.$novelId',
      if (total is num && total > 0) '$total 章',
    ].join(' · ');
    out.add(TrendingBookData(
      title: title,
      author: sub.isNotEmpty ? sub : '轻小说机翻机器人',
      thumbnail: '',
      searchQuery: cleanBookSearchTitle(title),
    ));
  }
  return out;
}

/// Fetches Novelia public wenku light-novel listing (`n.novelia.cc/api/wenku`).
Future<List<TrendingBookData>> fetchNoveliaWenkuRanking({
  int page = 0,
  int limit = 20,
  Dio? dio,
}) async {
  final baseUrl = InstanceManager()
      .effectiveDirectSiteUrl('novelia')
      .replaceAll(RegExp(r'/+$'), '');
  final origin = baseUrl.isEmpty ? 'https://n.novelia.cc' : baseUrl;
  final decoded = await NoveliaProvider.getJsonShared(
    '$origin/api/wenku',
    queryParameters: {'page': page, 'pageSize': limit, 'level': 0},
    dio: dio,
  );
  final items = decoded is Map ? decoded['items'] : null;
  if (items is! List) return const [];
  final out = <TrendingBookData>[];
  for (final raw in items) {
    if (raw is! Map) continue;
    final title = (raw['titleZh'] ?? raw['title'] ?? '').toString().trim();
    if (title.isEmpty) continue;
    final cover = raw['cover']?.toString().trim() ?? '';
    out.add(TrendingBookData(
      title: title,
      author: '轻小说机翻机器人',
      thumbnail: cover,
      searchQuery: cleanBookSearchTitle(title),
    ));
  }
  return out;
}

/// Fetches 17K top rankings with deterministic CDN cover URLs.
Future<List<TrendingBookData>> fetch17kRanking({
  int limit = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      'https://www.17k.com/top/',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final html = resp.data.toString();
    final matches = RegExp(
      r'href="//?www\.17k\.com/book/(\d+)\.html"[^>]*>([^<]{1,40})</a>',
    ).allMatches(html);
    final seen = <String>{};
    final out = <TrendingBookData>[];
    for (final m in matches) {
      final bookId = m.group(1) ?? '';
      final rawTitle = _decodeBasicHtmlEntities(m.group(2)?.trim() ?? '');
      if (bookId.length < 4 || rawTitle.isEmpty || !seen.add(rawTitle)) continue;
      final d1 = bookId.substring(bookId.length - 2);
      final d2 = bookId.substring(bookId.length - 4, bookId.length - 2);
      final cover =
          'https://cdn.static.17k.com/book/189x272/$d1/$d2/$bookId.jpg-189x272';
      out.add(TrendingBookData(
        title: rawTitle,
        author: '17K小说网',
        thumbnail: cover,
        searchQuery: cleanBookSearchTitle(rawTitle),
      ));
      if (out.length >= limit) break;
    }
    return out;
  } catch (e) {
    AppLogger().warning(
      '17K ranking fetch failed',
      tag: 'Recommendations',
      metadata: {'error': '$e'},
    );
    return const [];
  }
}

/// Fetches Qimao rankings with paired cover images.
Future<List<TrendingBookData>> fetchQimaoRanking({
  int limit = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      'https://www.qimao.com/paihang/',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final html = resp.data.toString();
    // Map bookId -> cover from `<a href=".../shuku/<id>/"><img ... src="...">`
    final coverById = <String, String>{};
    for (final m in RegExp(
      r'href="[^"]*/shuku/(\d+)/?"[^>]*>\s*<img[^>]+src="([^"]+)"',
      caseSensitive: false,
    ).allMatches(html)) {
      final id = m.group(1) ?? '';
      final src = (m.group(2) ?? '').trim();
      if (id.isNotEmpty && src.startsWith('http')) {
        coverById[id] = src;
      }
    }
    final seen = <String>{};
    final out = <TrendingBookData>[];
    for (final m in RegExp(
      r'href="[^"]*/shuku/(\d+)/?"[^>]*>([^<]{2,30})</a>',
    ).allMatches(html)) {
      final id = m.group(1) ?? '';
      final rawTitle = _decodeBasicHtmlEntities(m.group(2)?.trim() ?? '');
      if (rawTitle.isEmpty || !seen.add(rawTitle)) continue;
      out.add(TrendingBookData(
        title: rawTitle,
        author: '七猫中文网',
        thumbnail: coverById[id] ?? '',
        searchQuery: cleanBookSearchTitle(rawTitle),
      ));
      if (out.length >= limit) break;
    }
    return out;
  } catch (e) {
    AppLogger().warning(
      'Qimao ranking fetch failed',
      tag: 'Recommendations',
      metadata: {'error': '$e'},
    );
    return const [];
  }
}

/// Fetches Zongheng rankings with paired cover images.
Future<List<TrendingBookData>> fetchZonghengRanking({
  int limit = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      'https://www.zongheng.com/rank',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final html = resp.data.toString();
    final seen = <String>{};
    final out = <TrendingBookData>[];

    // Primary: Zongheng embeds full ranked books with covers in its Vue SSR state
    // (`bookName:"...",authorName:"...",imageUrl:"https:\u002F\u002F..."`).
    for (final m in RegExp(
      r'bookName:"([^"]+)"[^{}]*?authorName:"([^"]*)"[^{}]*?imageUrl:"([^"]+)"',
    ).allMatches(html)) {
      final title = _decodeBasicHtmlEntities(m.group(1)?.trim() ?? '');
      final author = _decodeBasicHtmlEntities(m.group(2)?.trim() ?? '');
      final cover = (m.group(3) ?? '').replaceAll(r'\u002F', '/').trim();
      if (title.isEmpty || !seen.add(title)) continue;
      out.add(TrendingBookData(
        title: title,
        author: author.isNotEmpty ? author : '纵横中文网',
        thumbnail: _normalizeCoverUrl(cover),
        searchQuery: cleanBookSearchTitle(title),
      ));
      if (out.length >= limit) return out;
    }

    final coverByTitle = <String, String>{};
    for (final m in RegExp(
      r'<img[^>]+src="(https?://static\.zongheng\.com/upload/[^"]+)"[^>]*alt="([^"]+)"',
      caseSensitive: false,
    ).allMatches(html)) {
      final src = (m.group(1) ?? '').trim();
      final alt = _decodeBasicHtmlEntities(m.group(2)?.trim() ?? '');
      if (alt.isNotEmpty && src.isNotEmpty) {
        coverByTitle[alt] = src;
      }
    }
    for (final entry in coverByTitle.entries) {
      if (!seen.add(entry.key)) continue;
      out.add(TrendingBookData(
        title: entry.key,
        author: '纵横中文网',
        thumbnail: entry.value,
        searchQuery: cleanBookSearchTitle(entry.key),
      ));
      if (out.length >= limit) return out;
    }
    // Avoid padding the tail with cover-less text-only links when SSR + cover
    // images already yielded a full ranking list.
    if (out.isNotEmpty) return out;
    for (final m in RegExp(
      r'href="[^"]*/detail/\d+[^"]*"[^>]*>([^<]{2,30})</a>',
    ).allMatches(html)) {
      final rawTitle = _decodeBasicHtmlEntities(m.group(1)?.trim() ?? '');
      if (rawTitle.isEmpty || !seen.add(rawTitle)) continue;
      out.add(TrendingBookData(
        title: rawTitle,
        author: '纵横中文网',
        thumbnail: coverByTitle[rawTitle] ?? '',
        searchQuery: cleanBookSearchTitle(rawTitle),
      ));
      if (out.length >= limit) break;
    }
    return out;
  } catch (e) {
    AppLogger().warning(
      'Zongheng ranking fetch failed',
      tag: 'Recommendations',
      metadata: {'error': '$e'},
    );
    return const [];
  }
}

/// Fetches JJWXC VIP Gold ranking from its UTF-8 JSON endpoint (zero GBK mojibake).
Future<List<TrendingBookData>> fetchJjwxcRanking({
  int limit = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      'https://app-cdn.jjwxc.net/bookstore/getFullPage?channel=yq&versionCode=200',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final decoded = jsonDecode(resp.data.toString());
    if (decoded is! List) return const [];
    final seen = <String>{};
    final out = <TrendingBookData>[];
    for (final section in decoded) {
      if (section is! Map) continue;
      final data = section['data'];
      if (data is! List) continue;
      for (final raw in data) {
        if (raw is! Map) continue;
        final title = (raw['novelName'] ?? raw['novelname'] ?? '').toString().trim();
        if (title.isEmpty || !seen.add(title)) continue;
        final author = (raw['authorName'] ?? raw['authorname'] ?? '晋江文学城').toString().trim();
        final cover = (raw['cover'] ?? raw['novelCover'] ?? '').toString().trim();
        out.add(TrendingBookData(
          title: title,
          author: author.isEmpty ? '晋江文学城' : author,
          thumbnail: cover,
          searchQuery: cleanBookSearchTitle(title),
        ));
        if (out.length >= limit) return out;
      }
    }
    return out;
  } catch (e) {
    AppLogger().warning(
      'JJWXC ranking fetch failed',
      tag: 'Recommendations',
      metadata: {'error': '$e'},
    );
    return const [];
  }
}

/// Generic HTML ranking fetcher for direct Chinese novel ranking pages.
Future<List<TrendingBookData>> fetchHtmlRanking({
  required String url,
  required RegExp pattern,
  required String authorLabel,
  int limit = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      url,
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final html = resp.data.toString();
    final seen = <String>{};
    final out = <TrendingBookData>[];
    for (final m in pattern.allMatches(html)) {
      final rawTitle = _decodeBasicHtmlEntities(m.group(1)?.trim() ?? '');
      if (rawTitle.isEmpty ||
          rawTitle.contains('<') ||
          rawTitle == '隐私协议' ||
          rawTitle == '营业执照' ||
          !seen.add(rawTitle)) {
        continue;
      }
      out.add(TrendingBookData(
        title: rawTitle,
        author: authorLabel,
        thumbnail: '',
        searchQuery: cleanBookSearchTitle(rawTitle),
      ));
      if (out.length >= limit) break;
    }
    return out;
  } catch (e) {
    AppLogger().warning(
      'HTML ranking fetch failed',
      tag: 'Recommendations',
      metadata: {'url': url, 'error': '$e'},
    );
    return const [];
  }
}

final Map<String, String> _sfacgCoverCache = {};

/// Fetches SF Light Novel official rank boards (`https://book.sfacg.com/rank/`):
/// `month` (月票榜), `reward` (打赏榜), `sales` (热销榜), resolving each novel's
/// cover from `/Novel/<id>/` in bounded concurrency with in-memory caching.
Future<List<TrendingBookData>> fetchSfacgRankBoard({
  String board = 'month',
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      'https://book.sfacg.com/rank/',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final doc = html_parser.parse(resp.data.toString());
    final keyword = switch (board) {
      'reward' => '打赏',
      'sales' => '热销',
      _ => '月票',
    };
    final unit = switch (board) {
      'reward' => '打赏',
      'sales' => '热销',
      _ => '月票',
    };

    for (final ul in doc.querySelectorAll('ul.bd_PHB')) {
      final header = ul.querySelector('li.bd_PHB_li1')?.text.trim() ?? '';
      if (!header.contains(keyword)) continue;
      final entries = <({String id, String title, String subtitle})>[];
      final seen = <String>{};
      for (final li in ul.querySelectorAll('li.bd_PHB_list')) {
        final a = li.querySelector('a[href*="/Novel/"]');
        if (a == null) continue;
        final title = a.text.trim();
        if (title.isEmpty || !seen.add(title)) continue;
        final href = a.attributes['href'] ?? '';
        final id = RegExp(r'/Novel/(\d+)').firstMatch(href)?.group(1) ?? '';
        // Extract trailing metric text outside <span> elements (e.g. "1389")
        final spansText =
            li.querySelectorAll('span').map((s) => s.text).join('');
        final fullText = li.text.trim();
        final metric = fullText.replaceFirst(spansText, '').trim();
        final subtitle = metric.isNotEmpty
            ? 'SF轻小说 · $unit $metric'
            : 'SF轻小说 · $unit榜';
        entries.add((id: id, title: title, subtitle: subtitle));
      }
      if (entries.isEmpty) return const [];

      // Fetch covers in bounded concurrent batches (skipping cached IDs).
      const batchSize = 6;
      final missingIds = [
        for (final e in entries)
          if (e.id.isNotEmpty && !_sfacgCoverCache.containsKey(e.id)) e.id,
      ];
      for (var i = 0; i < missingIds.length; i += batchSize) {
        final batch = missingIds.sublist(
          i,
          (i + batchSize > missingIds.length)
              ? missingIds.length
              : i + batchSize,
        );
        await Future.wait(
          batch.map((nid) async {
            try {
              final r = await client.get<dynamic>(
                'https://book.sfacg.com/Novel/$nid/',
                options: Options(
                  responseType: ResponseType.plain,
                  sendTimeout: const Duration(seconds: 6),
                  receiveTimeout: const Duration(seconds: 6),
                  validateStatus: (_) => true,
                ),
              );
              if (r.statusCode == 200 && r.data != null) {
                final m = RegExp(
                  r'https?://[^"\s]+NovelCover[^"\s]+',
                  caseSensitive: false,
                ).firstMatch(r.data.toString());
                if (m != null) {
                  _sfacgCoverCache[nid] =
                      m.group(0)!.replaceFirst('http://', 'https://');
                }
              }
            } catch (_) {}
          }),
        );
      }

      return [
        for (final e in entries)
          TrendingBookData(
            title: e.title,
            author: e.subtitle,
            thumbnail: _sfacgCoverCache[e.id] ?? '',
            searchQuery: cleanBookSearchTitle(e.title),
          ),
      ];
    }
    return const [];
  } catch (e) {
    AppLogger().warning(
      'SFACG rank board fetch failed',
      tag: 'Recommendations',
      metadata: {'board': board, 'error': '$e'},
    );
    return const [];
  }
}

/// Fetches SF Light Novel popular rankings with covers (`book.sfacg.com/List/?ud=7`).
Future<List<TrendingBookData>> fetchSfacgRanking({
  int page = 1,
  int limit = 20,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  try {
    final resp = await client.get<dynamic>(
      page <= 1
          ? 'https://book.sfacg.com/List/?ud=7'
          : 'https://book.sfacg.com/List/?ud=7&PageIndex=$page',
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
      ),
    );
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final html = resp.data.toString();
    final matches = RegExp(
      r'<img[^>]+src="([^"]*NovelCover[^"]*)"[^>]*alt="([^"]+)"',
      caseSensitive: false,
    ).allMatches(html);
    final seen = <String>{};
    final out = <TrendingBookData>[];
    for (final m in matches) {
      final rawCover = (m.group(1) ?? '').trim();
      final rawTitle = _decodeBasicHtmlEntities(m.group(2)?.trim() ?? '');
      if (rawTitle.isEmpty || !seen.add(rawTitle)) continue;
      final cover = rawCover.startsWith('//')
          ? 'https:$rawCover'
          : rawCover.replaceFirst('http://', 'https://');
      out.add(TrendingBookData(
        title: rawTitle,
        author: 'SF轻小说',
        thumbnail: cover,
        searchQuery: cleanBookSearchTitle(rawTitle),
      ));
      if (out.length >= limit) break;
    }
    return out;
  } catch (e) {
    AppLogger().warning(
      'SFACG ranking fetch failed',
      tag: 'Recommendations',
      metadata: {'error': '$e'},
    );
    return const [];
  }
}

/// Fetches CopyManga light-novel popular ranking (`api.mangacopy.com`).
Future<List<TrendingBookData>> fetchCopyMangaNovelRanking({
  int offset = 0,
  int limit = 20,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  for (final host in const [
    'https://api.mangacopy.com',
    'https://api.copy202601.com',
    'https://api.2026copy.com',
  ]) {
    try {
      final resp = await client.get<dynamic>(
        '$host/api/v3/books',
        queryParameters: {
          'limit': limit,
          'offset': offset,
          'ordering': '-popular',
        },
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          headers: const {
            'User-Agent': 'COPY/3.1.1',
            'platform': '3',
            'version': '3.1.1',
            'source': 'copyApp',
            'Accept': 'application/json',
          },
        ),
      );
      if (resp.statusCode != 200 || resp.data == null) continue;
      final decoded = _decodeJsonObject(resp.data);
      final results = _decodeJsonObject(decoded?['results']);
      final list = results?['list'];
      if (list is! List) continue;
      final out = <TrendingBookData>[];
      for (final raw in list) {
        if (raw is! Map) continue;
        final title = raw['name']?.toString().trim() ?? '';
        if (title.isEmpty) continue;
        final authors = raw['author'];
        final author = authors is List && authors.isNotEmpty
            ? authors
                .map((a) => a is Map ? a['name']?.toString() ?? '' : '')
                .where((s) => s.isNotEmpty)
                .join(' / ')
            : 'CopyManga 轻小说';
        final cover = raw['cover']?.toString().trim() ?? '';
        out.add(TrendingBookData(
          title: title,
          author: author,
          thumbnail: cover,
          searchQuery: cleanBookSearchTitle(title),
        ));
      }
      if (out.isNotEmpty) return out;
    } catch (_) {
      // Try next CopyManga API node.
    }
  }
  return const [];
}
