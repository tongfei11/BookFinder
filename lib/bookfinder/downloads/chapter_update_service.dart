// Dart imports:
import 'dart:convert';

// Package imports:
import 'package:flutter/foundation.dart';

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/bookfinder/sources/biquge_template_provider.dart';
import 'package:openlib/bookfinder/sources/copymanga_novel_provider.dart';
import 'package:openlib/bookfinder/sources/novelia_provider.dart';
import 'package:openlib/bookfinder/sources/sfacg_provider.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/logger.dart';

typedef ResolvedChapterSource = ({
  List<ChapterRef> toc,
  Future<String> Function(ChapterRef) fetcher,
});

@immutable
class ChapterUpdateCheckResult {
  const ChapterUpdateCheckResult({
    required this.bookId,
    required this.latestCount,
    required this.previousCount,
    required this.latestTitle,
    required this.previousTitle,
    this.error,
  });

  final String bookId;
  final int latestCount;
  final int previousCount;
  final String latestTitle;
  final String previousTitle;
  final String? error;

  bool get hasError => error != null && error!.isNotEmpty;
  int get newChapterCount =>
      !hasError && latestCount > previousCount ? latestCount - previousCount : 0;
  bool get hasUpdate => newChapterCount > 0;

  String get summaryText {
    if (hasError) return '检测更新失败：$error';
    if (hasUpdate) return '发现 $newChapterCount 个新章节（最新：$latestTitle）';
    if (previousTitle.isNotEmpty) return '已是最新（已下载至：$previousTitle）';
    return '已是最新（共 $latestCount 章）';
  }
}

/// Returns true when a saved [MyBook] is a chaptered web novel / light novel
/// that supports incremental chapter update checks and re-export.
bool isChapterDownloadedBook(MyBook book) {
  if (!book.link.startsWith('http')) return false;
  final info = book.info ?? '';
  if (info.contains('已下载至：') || info.contains('分章')) return true;
  final lowerId = book.id.toLowerCase();
  const prefixes = [
    'copymanga:',
    'sfacg:',
    'novelia:',
    'webnovel:',
    'xbiqugeinfo:',
    'd8zw:',
    'fsshu:',
    'quanben:',
    'dingdian888:',
    'sudugu:',
    'shuhaige:',
  ];
  for (final prefix in prefixes) {
    if (lowerId.startsWith(prefix)) return true;
  }
  return false;
}

/// Resolves the chapter TOC + chapter fetcher for a chaptered book given its
/// [id], [link], and optional [mirror] (`chapter://...`).
Future<ResolvedChapterSource> resolveChapterSource({
  required String id,
  required String link,
  String? mirror,
}) async {
  var effectiveMirror = (mirror ?? '').trim();
  if (effectiveMirror.isEmpty) {
    try {
      final savedRaw =
          await MyLibraryDb.instance.getPreference('chapter_sync_$id');
      if (savedRaw is String && savedRaw.isNotEmpty) {
        final map = jsonDecode(savedRaw);
        if (map is Map) {
          effectiveMirror = map['mirror']?.toString().trim() ?? '';
        }
      }
    } catch (_) {}
  }

  final lowerId = id.toLowerCase();
  final lowerLink = link.toLowerCase();

  if (effectiveMirror.startsWith('chapter://copymanga/') ||
      lowerId.startsWith('copymanga:') ||
      lowerLink.contains('mangacopy.com') ||
      lowerLink.contains('copy202601.com') ||
      lowerLink.contains('2026copy.com')) {
    final provider = CopyMangaNovelProvider();
    final toc = await provider.fetchVolumes(link);
    return (toc: toc, fetcher: (ref) => provider.fetchVolumeText(ref.url));
  }

  if (effectiveMirror.startsWith('chapter://novelia/') ||
      lowerId.startsWith('novelia:') ||
      lowerLink.contains('novelia.cc')) {
    final provider = NoveliaProvider();
    var webId = effectiveMirror.startsWith('chapter://novelia/')
        ? effectiveMirror.substring('chapter://novelia/'.length)
        : '';
    if (webId.isEmpty) {
      final info = await provider.bookInfo(link);
      final resolvedMirror = info?.mirror ?? '';
      if (resolvedMirror.startsWith('chapter://novelia/')) {
        webId = resolvedMirror.substring('chapter://novelia/'.length);
      }
    }
    if (webId.isEmpty) {
      throw Exception('未找到 Novelia 分章目录 ID');
    }
    final toc = await provider.fetchWebToc(webId);
    return (toc: toc, fetcher: (ref) => provider.fetchWebChapterText(ref.url));
  }

  if (effectiveMirror.startsWith('chapter://sfacg/') ||
      lowerId.startsWith('sfacg:') ||
      lowerLink.contains('sfacg.com')) {
    final provider = SfacgProvider();
    final toc = await provider.fetchToc(link);
    return (toc: toc, fetcher: (ref) => provider.fetchChapterText(ref.url));
  }

  final dio = createDioWithLogging();
  final toc = await WebNovelHtmlProvider.fetchFullToc(
    link,
    dio: dio,
  );
  return (
    toc: toc,
    fetcher: (ref) => WebNovelHtmlProvider.fetchChapterText(ref.url, dio: dio),
  );
}

/// Checks whether a chaptered book has newer chapters on its source site than
/// what was recorded in `chapter_sync_<id>`.
Future<ChapterUpdateCheckResult> checkChapterBookUpdate({
  required String id,
  required String link,
  String? mirror,
}) async {
  try {
    final resolved = await resolveChapterSource(
      id: id,
      link: link,
      mirror: mirror,
    );
    final latestCount = resolved.toc.length;
    final latestTitle = resolved.toc.isNotEmpty ? resolved.toc.last.title : '';
    final savedRaw =
        await MyLibraryDb.instance.getPreference('chapter_sync_$id');
    var prevCount = 0;
    var prevTitle = '';
    if (savedRaw is String && savedRaw.isNotEmpty) {
      final map = jsonDecode(savedRaw);
      if (map is Map) {
        prevCount = (map['chapterCount'] as num?)?.toInt() ?? 0;
        prevTitle = map['lastChapterTitle']?.toString() ?? '';
      }
    }
    return ChapterUpdateCheckResult(
      bookId: id,
      latestCount: latestCount,
      previousCount: prevCount,
      latestTitle: latestTitle,
      previousTitle: prevTitle,
    );
  } catch (e) {
    return ChapterUpdateCheckResult(
      bookId: id,
      latestCount: 0,
      previousCount: 0,
      latestTitle: '',
      previousTitle: '',
      error: '$e',
    );
  }
}

/// Starts a background chapter update download for a previously downloaded
/// [MyBook], reusing its saved export format and simplified-Chinese preference.
Future<bool> startChapterUpdateDownload({
  required MyBook book,
  required DownloadManager downloadManager,
}) async {
  var convertToSimplified = false;
  var savedMirror = '';
  try {
    final rawConvert = await MyLibraryDb.instance
        .getPreference('chapterConvertToSimplified');
    convertToSimplified =
        rawConvert == true || rawConvert == 1 || rawConvert == 'true';
    final savedRaw =
        await MyLibraryDb.instance.getPreference('chapter_sync_${book.id}');
    if (savedRaw is String && savedRaw.isNotEmpty) {
      final map = jsonDecode(savedRaw);
      if (map is Map) {
        savedMirror = map['mirror']?.toString().trim() ?? '';
      }
    }
  } catch (_) {}

  final isTxt = (book.format ?? '').toLowerCase() == 'txt';
  final exportFormat =
      isTxt ? ChapterExportFormat.txt : ChapterExportFormat.epub;
  final ext = isTxt ? 'txt' : 'epub';

  // Strip any previous " · 已下载至：..." suffix so re-downloads don't stack it.
  final baseInfo = (book.info ?? '')
      .replaceAll(RegExp(r'\s*·?\s*已下载至：.*$'), '')
      .trim();

  final task = DownloadTask(
    id: '${book.id}_${DateTime.now().millisecondsSinceEpoch}',
    md5: book.id,
    title: book.title,
    author: book.author,
    thumbnail: book.thumbnail,
    publisher: book.publisher,
    info: baseInfo,
    format: ext,
    description: book.description,
    link: book.link,
    mirrors: const [],
    mirrorUrl: savedMirror.isNotEmpty ? savedMirror : null,
  );

  return downloadManager.startChapterDownload(
    task: task,
    format: exportFormat,
    convertToSimplified: convertToSimplified,
    resolveSource: () => resolveChapterSource(
      id: book.id,
      link: book.link,
      mirror: savedMirror,
    ),
  );
}
