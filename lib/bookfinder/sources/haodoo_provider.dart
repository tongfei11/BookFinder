// Dart imports:
import 'dart:async';

// Package imports:
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';
import 'package:openlib/services/annas_archieve.dart'
    show BookData, BookInfoData;
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart'
    show SearchProvider, SearchProviderId, SearchQuery;

/// Immutable book entry indexed from a Haodoo (`haodoo.net`) catalog page.
@immutable
class HaodooCatalogEntry {
  const HaodooCatalogEntry({
    required this.mode,
    required this.bookId,
    required this.title,
    required this.author,
    required this.titleSimplified,
    required this.titleTraditional,
    required this.authorSimplified,
    required this.authorTraditional,
  });

  final String mode;
  final String bookId;
  final String title;
  final String author;
  final String titleSimplified;
  final String titleTraditional;
  final String authorSimplified;
  final String authorTraditional;

  String get cacheKey => '${mode.toLowerCase()}:$bookId';
}

class _CachedHaodooCatalog {
  const _CachedHaodooCatalog(this.entries, this.fetchedAt);

  final List<HaodooCatalogEntry> entries;
  final DateTime fetchedAt;

  bool isFreshAt(DateTime now) => now.difference(fetchedAt) < const Duration(hours: 6);
}

/// Direct-download Traditional Chinese library source backed by `haodoo.net`.
///
/// Haodoo organizes ~4,100 classic & modern Chinese books across 8 static HTML
/// catalog pages (`?M=hd&P=<slug>`) with no login wall or anti-bot challenge
/// and serves direct EPUB / MOBI / PRC / UPDB downloads from `/PDB/<prefix>/`.
class HaodooProvider implements SearchProvider {
  HaodooProvider({
    Dio? dio,
    String baseUrl = defaultBaseUrl,
    List<String>? catalogSlugs,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                          '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
                },
              ),
            ),
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _catalogSlugs = catalogSlugs ?? defaultCatalogSlugs;

  static const String defaultBaseUrl = 'https://www.haodoo.net';
  static const int pageSize = 30;
  static const List<String> defaultCatalogSlugs = [
    '100',
    'wisdom',
    'history',
    'martial',
    'mystery',
    'romance',
    'scifi',
    'fiction',
  ];

  static const Set<String> _supportedFormats = {
    'epub',
    'mobi',
    'prc',
    'updb',
    'pdb',
  };

  static final Map<String, _CachedHaodooCatalog> _catalogCache = {};
  static final Map<String, Future<List<HaodooCatalogEntry>>> _inFlightLoads =
      {};

  final Dio _dio;
  final String _baseUrl;
  final List<String> _catalogSlugs;
  final AppLogger _logger = AppLogger();

  @visibleForTesting
  static void clearCache() {
    _catalogCache.clear();
    _inFlightLoads.clear();
  }

  @override
  SearchProviderId get id => SearchProviderId.haodoo;

  @override
  String get displayName => '好读网';

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    if (query.isEmpty) return const [];
    if (query.filtersEnabled &&
        query.language.isNotEmpty &&
        query.language.toLowerCase() != 'zh') {
      return const [];
    }
    if (query.filtersEnabled &&
        query.fileType.isNotEmpty &&
        !_supportedFormats.contains(query.fileType.toLowerCase())) {
      return const [];
    }

    final catalog = await _getOrLoadCatalog();
    final textTokens = _tokenize(query.text);
    final authorTokens = _tokenize(query.author);
    if (textTokens.isEmpty && authorTokens.isEmpty) return const [];

    final scored = <({HaodooCatalogEntry entry, int score})>[];
    final joinedQuerySimp =
        ChineseScriptConverter.toSimplified(query.text.trim()).toLowerCase();
    final joinedQueryTrad =
        ChineseScriptConverter.toTraditional(query.text.trim()).toLowerCase();

    for (final entry in catalog) {
      if (!_matchesAllTokens(
        tokens: textTokens,
        matchFn: (s, t) =>
            entry.titleSimplified.contains(s) ||
            entry.titleTraditional.contains(t) ||
            entry.authorSimplified.contains(s) ||
            entry.authorTraditional.contains(t),
      )) {
        continue;
      }
      if (!_matchesAllTokens(
        tokens: authorTokens,
        matchFn: (s, t) =>
            entry.authorSimplified.contains(s) ||
            entry.authorTraditional.contains(t),
      )) {
        continue;
      }

      var score = 0;
      if (joinedQuerySimp.isNotEmpty) {
        if (entry.titleSimplified == joinedQuerySimp ||
            entry.titleTraditional == joinedQueryTrad) {
          score = 4;
        } else if (entry.titleSimplified.startsWith(joinedQuerySimp) ||
            entry.titleTraditional.startsWith(joinedQueryTrad)) {
          score = 3;
        } else if (entry.titleSimplified.contains(joinedQuerySimp) ||
            entry.titleTraditional.contains(joinedQueryTrad)) {
          score = 2;
        } else {
          score = 1;
        }
      } else {
        score = 1;
      }
      scored.add((entry: entry, score: score));
    }

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.entry.title.compareTo(b.entry.title);
    });

    final start = (query.page - 1) * pageSize;
    if (start < 0 || start >= scored.length) return const [];
    final end = (start + pageSize).clamp(0, scored.length);

    return [
      for (final item in scored.sublist(start, end))
        BookData(
          title: item.entry.title,
          author: item.entry.author.isEmpty ? null : item.entry.author,
          link: '$_baseUrl/?M=${item.entry.mode}&P=${item.entry.bookId}',
          md5:
              'haodoo_${item.entry.mode.toLowerCase()}_${item.entry.bookId}',
          publisher: '好讀書櫃',
          info: 'Chinese, EPUB',
        ),
    ];
  }

  Future<List<HaodooCatalogEntry>> _getOrLoadCatalog() async {
    final cacheKey = '$_baseUrl|${_catalogSlugs.join(",")}';
    final cached = _catalogCache[cacheKey];
    final now = DateTime.now();
    if (cached != null && cached.isFreshAt(now)) {
      return cached.entries;
    }

    final existing = _inFlightLoads[cacheKey];
    if (existing != null) return existing;

    final future = _fetchAndCacheCatalog(cacheKey);
    _inFlightLoads[cacheKey] = future;
    try {
      return await future;
    } finally {
      _inFlightLoads.remove(cacheKey);
    }
  }

  Future<List<HaodooCatalogEntry>> _fetchAndCacheCatalog(
      String cacheKey) async {
    final merged = <String, HaodooCatalogEntry>{};
    var successCount = 0;
    Object? lastError;

    const batchSize = 4;
    for (var i = 0; i < _catalogSlugs.length; i += batchSize) {
      final batch = _catalogSlugs.sublist(
        i,
        (i + batchSize).clamp(0, _catalogSlugs.length),
      );
      final outcomes = await Future.wait([
        for (final slug in batch) _fetchCatalogSlug(slug),
      ]);
      for (final outcome in outcomes) {
        if (outcome.error != null) {
          lastError = outcome.error;
          continue;
        }
        successCount++;
        for (final entry in outcome.entries) {
          merged.putIfAbsent(entry.cacheKey, () => entry);
        }
      }
    }

    if (successCount == 0) {
      throw Exception('Failed to load Haodoo catalog: $lastError');
    }

    final list = merged.values.toList(growable: false);
    _catalogCache[cacheKey] = _CachedHaodooCatalog(list, DateTime.now());
    _logger.info('Loaded Haodoo catalog (${list.length} books)',
        tag: 'HaodooProvider');
    return list;
  }

  Future<({List<HaodooCatalogEntry> entries, Object? error})> _fetchCatalogSlug(
      String slug) async {
    try {
      final response = await _dio.get<String>('$_baseUrl/?M=hd&P=$slug');
      final html = response.data ?? '';
      if (html.isEmpty) {
        return (entries: const <HaodooCatalogEntry>[], error: null);
      }
      return (entries: parseCatalogHtml(html), error: null);
    } catch (e) {
      _logger.warning('Haodoo catalog fetch failed for $slug',
          tag: 'HaodooProvider', error: e);
      return (entries: const <HaodooCatalogEntry>[], error: e);
    }
  }

  @visibleForTesting
  List<HaodooCatalogEntry> parseCatalogHtml(String html) {
    final document = html_parser.parse(html);
    final containers = document.querySelectorAll('.booklist');
    final roots = containers.isNotEmpty
        ? containers
        : <dom.Element>[if (document.body != null) document.body!];

    final entries = <String, HaodooCatalogEntry>{};
    for (final root in roots) {
      var currentAuthor = '';
      void walk(dom.Node node) {
        if (node is! dom.Element) return;
        if (node.localName == 'font') {
          final color = (node.attributes['color'] ?? '')
              .replaceFirst('#', '')
              .trim()
              .toUpperCase();
          if (color == 'CC0000') {
            final text = _cleanText(node.text);
            if (text.isNotEmpty && !RegExp(r'^\d{4}/').hasMatch(text)) {
              currentAuthor = text;
            }
          }
        } else if (node.localName == 'a') {
          final href = node.attributes['href'] ?? '';
          final parsed = Uri.tryParse(href);
          final modeRaw = parsed?.queryParameters['M']?.trim() ?? '';
          final bookId = parsed?.queryParameters['P']?.trim() ?? '';
          if ((modeRaw.toLowerCase() == 'book' ||
                  modeRaw.toLowerCase() == 'share') &&
              bookId.isNotEmpty &&
              !bookId.toLowerCase().startsWith('audio')) {
            final title = _cleanBookTitle(node.text);
            if (title.isNotEmpty) {
              final normalizedMode =
                  modeRaw.toLowerCase() == 'share' ? 'Share' : 'book';
              final entry = HaodooCatalogEntry(
                mode: normalizedMode,
                bookId: bookId,
                title: title,
                author: currentAuthor,
                titleSimplified:
                    ChineseScriptConverter.toSimplified(title).toLowerCase(),
                titleTraditional:
                    ChineseScriptConverter.toTraditional(title).toLowerCase(),
                authorSimplified:
                    ChineseScriptConverter.toSimplified(currentAuthor)
                        .toLowerCase(),
                authorTraditional:
                    ChineseScriptConverter.toTraditional(currentAuthor)
                        .toLowerCase(),
              );
              entries.putIfAbsent(entry.cacheKey, () => entry);
            }
          }
        }
        for (final child in node.nodes) {
          walk(child);
        }
      }

      walk(root);
    }
    return entries.values.toList(growable: false);
  }

  /// Fetches and parses a Haodoo book detail page (`?M=book&P=...` or
  /// `?M=Share&P=...`), resolving its direct file URL in `/PDB/`.
  Future<BookInfoData?> bookInfo(String url) async {
    try {
      final response = await _dio.get<String>(url);
      final html = response.data ?? '';
      if (html.isEmpty) return null;
      return parseBookPage(html, url);
    } catch (e) {
      _logger.warning('Failed to fetch Haodoo book page',
          tag: 'HaodooProvider', error: e, metadata: {'url': url});
      return null;
    }
  }

  @visibleForTesting
  BookInfoData? parseBookPage(String html, String pageUrl) {
    final document = html_parser.parse(html);

    String? title;
    String? author;

    final setTitleMatch =
        RegExp(r'''SetTitle\(\s*["']([^"']+)["']\s*\)''').firstMatch(html);
    if (setTitleMatch != null) {
      final raw = setTitleMatch.group(1)!.trim();
      final splitMatch =
          RegExp(r'^(.+?)\s*[【《](.+)[】》]$').firstMatch(raw);
      if (splitMatch != null) {
        author = splitMatch.group(1)!.trim();
        title = splitMatch.group(2)!.trim();
      } else {
        title = _cleanBookTitle(raw);
      }
    }

    if (author == null || author.isEmpty) {
      for (final font in document.querySelectorAll('font')) {
        final color = (font.attributes['color'] ?? '')
            .replaceFirst('#', '')
            .trim()
            .toUpperCase();
        if (color == 'CC0000') {
          final candidate = _cleanText(font.text);
          if (candidate.isNotEmpty && !RegExp(r'^\d{4}/').hasMatch(candidate)) {
            author = candidate;
            break;
          }
        }
      }
    }

    if (title == null || title.isEmpty) {
      final heading = _cleanBookTitle(document.querySelector('title')?.text ?? '');
      title = heading.replaceFirst(RegExp(r'\s*[-–]\s*好讀$'), '').trim();
    }
    if (title.isEmpty) return null;

    final baseOrigin = _originFor(pageUrl) ?? _baseUrl;
    String? coverUrl;
    for (final img in document.querySelectorAll('img[src]')) {
      final src = img.attributes['src']?.trim() ?? '';
      if (src.toLowerCase().contains('covers/')) {
        coverUrl = Uri.parse('$baseOrigin/').resolve(src).toString();
        break;
      }
    }

    final candidates = <({
      int priority,
      String format,
      String url,
      String? size,
    })>[];
    final epubButtonRegex = RegExp(
      r'''onClick\s*=\s*["'](DownloadEpub|DownloadVEpub|DownloadMobi|DownloadPrc|DownloadUpdb|gotoEpubPage)\(\s*["']([^"']+)["']\s*\)''',
      caseSensitive: false,
    );
    var epubCount = 0;
    for (final match in epubButtonRegex.allMatches(html)) {
      final fn = match.group(1)!.toLowerCase();
      final code = match.group(2)!.trim();
      if (code.length < 2) continue;

      final folder = code.substring(0, 1);
      final fileBase = code.substring(1);

      late final int priority;
      late final String ext;
      switch (fn) {
        case 'downloadepub':
        case 'gotoepubpage':
          priority = 0;
          ext = 'epub';
          epubCount++;
          break;
        case 'downloadvepub':
          priority = 1;
          ext = 'epub';
          break;
        case 'downloadmobi':
          priority = 2;
          ext = 'mobi';
          break;
        case 'downloadprc':
          priority = 3;
          ext = 'prc';
          break;
        case 'downloadupdb':
          priority = 4;
          ext = 'updb';
          break;
        default:
          continue;
      }

      final tail = html.substring(
        match.end,
        (match.end + 80).clamp(0, html.length),
      );
      final sizeMatch = RegExp(r'\((\d+(?:\.\d+)?\s*[KMGT]B?)\)',
              caseSensitive: false)
          .firstMatch(tail);
      final rawSize = sizeMatch?.group(1)?.trim();

      candidates.add((
        priority: priority,
        format: ext,
        url: '$baseOrigin/PDB/$folder/$fileBase.$ext',
        size: rawSize,
      ));
    }

    candidates.sort((a, b) => a.priority.compareTo(b.priority));
    final chosen = candidates.firstOrNull;
    final chosenFormat = chosen?.format ?? 'epub';
    final infoParts = <String>[
      'Chinese',
      chosenFormat.toUpperCase(),
      if (chosen?.size != null && chosen!.size!.isNotEmpty) chosen.size!,
    ];

    final parsedPage = Uri.tryParse(pageUrl);
    final mode = parsedPage?.queryParameters['M']?.toLowerCase() ?? 'book';
    final idParam = parsedPage?.queryParameters['P']?.trim() ?? '';
    final stableMd5 = idParam.isNotEmpty
        ? 'haodoo_${mode}_$idParam'
        : 'haodoo_${pageUrl.hashCode.abs()}';

    var description = _extractDescription(html, document);
    if (epubCount > 1) {
      final volumeHint = '共 $epubCount 冊（默認下載第 1 冊）';
      description = description == null || description.isEmpty
          ? volumeHint
          : '$volumeHint\n\n$description';
    }

    return BookInfoData(
      title: title,
      author: (author == null || author.isEmpty) ? 'Unknown' : author,
      thumbnail: coverUrl,
      publisher: '好讀書櫃',
      info: infoParts.join(', '),
      link: pageUrl,
      md5: stableMd5,
      format: chosenFormat,
      mirror: chosen?.url,
      description: description,
      isFastDownload: chosen?.url != null,
    );
  }

  String? _extractDescription(String html, dom.Document document) {
    final idx = html.indexOf('本書簡介');
    if (idx != -1) {
      final slice = html.substring(idx, (idx + 2400).clamp(0, html.length));
      final stopIdx = slice.indexOf('作者簡介');
      final trimmedHtml = stopIdx > 0 ? slice.substring(0, stopIdx) : slice;
      final normalized = html_parser
              .parseFragment(trimmedHtml
                  .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n'))
              .text
              ?.replaceFirst(RegExp(r'^本書簡介[：:]\s*'), '')
              .trim() ??
          '';
      if (normalized.isNotEmpty) return normalized;
    }
    final firstParagraph = document.querySelector('td p')?.text.trim() ?? '';
    return firstParagraph.isEmpty ? null : firstParagraph;
  }

  static List<String> _tokenize(String raw) {
    return raw
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
  }

  static bool _matchesAllTokens({
    required List<String> tokens,
    required bool Function(String simplifiedLower, String traditionalLower)
        matchFn,
  }) {
    for (final token in tokens) {
      final simp = ChineseScriptConverter.toSimplified(token).toLowerCase();
      final trad = ChineseScriptConverter.toTraditional(token).toLowerCase();
      if (!matchFn(simp, trad)) return false;
    }
    return true;
  }

  static String _cleanBookTitle(String raw) {
    var s = _cleanText(raw);
    if ((s.startsWith('【') && s.endsWith('】')) ||
        (s.startsWith('《') && s.endsWith('》'))) {
      s = s.substring(1, s.length - 1).trim();
    }
    return s;
  }

  static String _cleanText(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String? _originFor(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    return uri.origin;
  }
}
