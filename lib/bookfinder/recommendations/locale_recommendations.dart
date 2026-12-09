// Locale-aware trending recommendations & genre listings:
// - Chinese locales (`zh*`) use fast direct domestic sources (WeRead + Douban)
//   that work cleanly from mainland China without VPN timeouts.
// - Non-Chinese locales use OpenLibrary JSON + GoodReads + PRH + BookDigits
//   with short timeouts so one unreachable site never stalls the feed.

// Dart imports:
import 'dart:convert';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:dio/dio.dart';

// Project imports:
import 'package:openlib/services/goodreads.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/open_library.dart';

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
  });

  final String title;
  final String subtitle;
  final String tag;
  final IconData icon;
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
    final coverUrl = coverMap is Map
        ? _normalizeCoverUrl(coverMap['url']?.toString())
        : '';
    final infoStr = item['info']?.toString().trim() ?? '';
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
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 8),
      sendTimeout: const Duration(seconds: 6),
      headers: _browserHeaders,
    ),
  );
}

Future<List<TrendingBookData>> fetchWeReadCategory(
  String slug, {
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  final cleanSlug = slug.trim();
  if (cleanSlug.isEmpty) return const [];
  try {
    final response = await client.get<dynamic>(
      'https://weread.qq.com/web/bookListInCategory/$cleanSlug?rank=1',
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
  int count = 24,
  Dio? dio,
}) async {
  final client = dio ?? _defaultRecommendationsDio();
  final cleanSlug = slug.trim();
  if (cleanSlug.isEmpty) return const [];
  try {
    final response = await client.get<dynamic>(
      'https://m.douban.com/rexxar/api/v2/subject_collection/$cleanSlug/items?start=0&count=$count',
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

/// Fetches locale-appropriate trending books (`zh*` -> WeRead + Douban; other
/// locales -> OpenLibrary + GoodReads + PenguinRandomHouse + BookDigits).
Future<List<TrendingBookData>> fetchTrendingForLanguage(
  String languageCode, {
  Dio? dio,
}) async {
  final isChinese = languageCode.toLowerCase().startsWith('zh');
  final List<List<TrendingBookData>> batches;

  if (isChinese) {
    batches = await Future.wait<List<TrendingBookData>>([
      fetchWeReadCategory('all', dio: dio),
      fetchWeReadCategory('rising', dio: dio),
      fetchDoubanCollection('book_bestseller', dio: dio),
    ]);
  } else {
    batches = await Future.wait<List<TrendingBookData>>([
      fetchOpenLibraryTrending(dio: dio),
      GoodReads().trendingBooks(),
      PenguinRandomHouse().trendingBooks(),
      BookDigits().trendingBooks(),
    ]);
  }

  final merged = _interleaveAndDedupe(batches);
  if (merged.isEmpty) {
    throw Exception('No trending recommendations available');
  }
  return merged;
}

Future<List<CategoryBookData>> fetchCategoryForTag(
  String tag, {
  Dio? dio,
}) async {
  if (tag.startsWith('weread:')) {
    final slug = tag.substring('weread:'.length);
    final items = await fetchWeReadCategory(slug, dio: dio);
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
  if (tag.startsWith('douban:')) {
    final slug = tag.substring('douban:'.length);
    final items = await fetchDoubanCollection(slug, count: 30, dio: dio);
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
  return SubCategoriesTypeList().categoriesBooks(url: tag);
}
