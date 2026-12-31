// Dart headless entrypoint & MethodChannel bridge for native Android LiteActivity.
// Reuses 100% of BookFinder's search, book detail, download, and DB logic
// without attaching a FlutterView or invoking SwiftShader 3D software rendering.

import 'dart:async';

import 'package:openlib/bookfinder/transfer/wifi_transfer.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:openlib/bookfinder/account/lite_password_login.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/bookfinder/downloads/chapter_update_service.dart';
import 'package:openlib/bookfinder/mirrors/provider_mirror_summary.dart';
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/bookfinder/recommendations/locale_recommendations.dart';
import 'package:openlib/bookfinder/update/automatic_update.dart';
import 'package:openlib/core/book_description.dart';
import 'package:openlib/services/book_detail_routing.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/download_target.dart';
import 'package:openlib/services/files.dart'
    show deleteLibraryBook, generateBookFileName, getFilePath;
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/libgen_service.dart';
import 'package:openlib/services/reader_apps.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/webview_challenge_solver.dart';

const MethodChannel _liteChannel = MethodChannel('bookfinder/lite');

StreamSubscription<SearchStreamUpdate>? _activeSearchSub;
StreamSubscription<Map<String, DownloadTask>>? _downloadsSub;
int _activeSearchSeq = 0;

const Map<SearchProviderId, String> _providerDisplayNames = {
  SearchProviderId.zlibrary: 'Z-Library',
  SearchProviderId.libgen: 'Library Genesis',
  SearchProviderId.welib: 'WeLib',
  SearchProviderId.haodoo: '好读网',
  SearchProviderId.kgbook: '苦瓜书盘',
  SearchProviderId.ixdzs8: '爱下电子书',
  SearchProviderId.yabook: '雅书',
  SearchProviderId.copymanga: 'CopyManga 轻小说',
  SearchProviderId.novelia: '轻小说机翻机器人',
  SearchProviderId.wenku8: '轻小说文库',
  SearchProviderId.sfacg: 'SF轻小说',
  SearchProviderId.linovelib: '哔哩轻小说',
  SearchProviderId.xbiqugeInfo: '笔趣阁',
  SearchProviderId.quanben: '全本小说网',
  SearchProviderId.dingdian888: '顶点小说',
  SearchProviderId.sudugu: '速读谷',
  SearchProviderId.shuhaige: '书海阁',
};

Future<void> runLiteBridge() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('[LiteBridge] liteMain started');

  _liteChannel.setMethodCallHandler(_handleCall);

  try {
    await NetworkConfigService.instance.load();
  } catch (e) {
    debugPrint('[LiteBridge] NetworkConfig load failed: $e');
  }
  try {
    await InstanceManager().loadDirectSiteOverrides();
  } catch (e) {
    debugPrint('[LiteBridge] DirectSiteOverrides load failed: $e');
  }
  try {
    DownloadManager().chapterSourceResolver = resolveChapterSource;
    DownloadManager().einkThrottleEnabled = true;
    await DownloadManager().initialize();
  } catch (e) {
    debugPrint('[LiteBridge] DownloadManager init failed: $e');
  }
  WebviewChallengeSolver.headlessEnabled = false;

  _downloadsSub?.cancel();
  _downloadsSub = DownloadManager().downloadsStream.listen((tasks) {
    _sendEvent({
      'type': 'downloads_update',
      'tasks': [for (final t in tasks.values) _taskToMap(t)],
    });
  });

  try {
    debugPrint('[LiteBridge] sending ready signal');
    await _liteChannel.invokeMethod<void>('ready');
  } catch (e) {
    debugPrint('[LiteBridge] ready signal failed: $e');
  }
}

void _sendEvent(Map<String, dynamic> payload) {
  _liteChannel.invokeMethod<void>('event', payload).catchError((_) {});
}

Future<dynamic> _handleCall(MethodCall call) async {
  switch (call.method) {
    case 'wifiTransfer':
      await WifiTransfer.show();
      return true;
    case 'ping':
      return true;
    case 'getTrending':
      return _handleGetTrending(call.arguments as Map?);
    case 'getRankings':
      return _handleGetRankings();
    case 'getRankingBooks':
      return _handleGetRankingBooks(call.arguments as Map?);
    case 'search':
      return _handleSearch(call.arguments as Map?);
    case 'cancelSearch':
      await _activeSearchSub?.cancel();
      _activeSearchSub = null;
      return true;
    case 'getBookInfo':
      return _handleGetBookInfo(call.arguments as Map?);
    case 'downloadBook':
      return _handleDownloadBook(call.arguments as Map?);
    case 'cancelDownload':
      final taskId = (call.arguments as Map?)?['taskId'] as String?;
      if (taskId != null && taskId.isNotEmpty) {
        DownloadManager().cancelDownload(taskId);
      }
      return true;
    case 'getLibrary':
      return _handleGetLibrary();
    case 'openBook':
      return _handleOpenBook(call.arguments as Map?);
    case 'deleteBook':
      return _handleDeleteBook(call.arguments as Map?);
    case 'getSources':
      return _handleGetSources();
    case 'setSourceEnabled':
      return _handleSetSourceEnabled(call.arguments as Map?);
    case 'refreshMirrors':
      final refreshed = await InstanceManager().refresh();
      if (!refreshed.hasMirrorList) {
        await InstanceManager().probeAll();
      }
      return refreshed.hasMirrorList;
    case 'probeAll':
      await InstanceManager().probeAll();
      return true;
    case 'getZlibAccount':
      return _handleGetZlibAccount();
    case 'loginZlibPassword':
      return _handleLoginZlibPassword(call.arguments as Map?);
    case 'loginZlibToken':
      return _handleLoginZlibToken(call.arguments as Map?);
    case 'logoutZlib':
      await ZlibraryAccountService.instance.logout();
      return true;
    case 'refreshZlibQuota':
      return _handleRefreshZlibQuota();
    case 'getAutoUpdate':
      return AutomaticUpdate.instance.enabled();
    case 'setAutoUpdate':
      await AutomaticUpdate.instance.setEnabled(call.arguments as bool);
      return null;
    case 'skipUpdate':
      await AutomaticUpdate.instance.skip(call.arguments as String);
      return null;
    case 'autoCheckUpdate':
      return _handleCheckUpdate(automatic: true);
    case 'checkUpdate':
      return _handleCheckUpdate();
    default:
      throw MissingPluginException('Unknown lite method: ${call.method}');
  }
}

Future<List<Map<String, dynamic>>> _handleGetTrending(Map? args) async {
  final lang = (args?['lang'] as String?) ?? 'zh';
  debugPrint('[LiteBridge] getTrending(lang=$lang)');
  final items = await fetchTrendingForLanguage(lang);
  debugPrint('[LiteBridge] getTrending returned ${items.length} items');
  return [
    for (final item in items)
      {
        'title': item.title ?? '',
        'author': item.author ?? '',
        'query': (item.searchQuery?.isNotEmpty == true)
            ? item.searchQuery!
            : (item.title ?? ''),
      },
  ];
}

Future<List<Map<String, dynamic>>> _handleGetRankings() async {
  final enabled = await SearchManager().enabledProviders();
  final groups = <Map<String, dynamic>>[];

  List<Map<String, dynamic>> itemsFor(
    bool Function(ChineseGenreItem) test, {
    required bool useSiteName,
  }) {
    return [
      for (final item in chineseCategories)
        if (test(item) &&
            (item.providerId == null || enabled.contains(item.providerId)))
          () {
            final baseName = item.title.split('·').first.trim();
            final shortPart = item.title.contains('·')
                ? item.title.split('·').last.trim()
                : item.title;
            final isRec = item.tag.startsWith('home:') ||
                item.tag == 'wenku8:heat';
            final label = useSiteName ? baseName : shortPart;
            final pageTitle = isRec
                ? '$baseName · 推荐'
                : (useSiteName ? baseName : item.title);
            return {
              'title': pageTitle,
              'label': label,
              'subtitle': item.subtitle,
              'tag': item.tag,
            };
          }(),
    ];
  }

  final weread = itemsFor((c) => c.tag.startsWith('weread:'), useSiteName: false);
  if (weread.isNotEmpty) groups.add({'group': '微信读书', 'items': weread});

  final douban = itemsFor((c) => c.tag.startsWith('douban:'), useSiteName: false);
  if (douban.isNotEmpty) groups.add({'group': '豆瓣读书', 'items': douban});

  final fanqie = itemsFor((c) => c.tag.startsWith('fanqie:'), useSiteName: false);
  if (fanqie.isNotEmpty) groups.add({'group': '番茄小说', 'items': fanqie});

  final lightNovels = itemsFor(
    (c) =>
        c.tag.startsWith('wenku8:') ||
        c.tag.startsWith('sfacg:') ||
        c.tag.startsWith('copymanga:') ||
        c.tag.startsWith('novelia:'),
    useSiteName: true,
  );
  if (lightNovels.isNotEmpty) {
    groups.add({'group': '轻小说', 'items': lightNovels});
  }

  final moreWeb = itemsFor(
    (c) =>
        c.tag.startsWith('jjwxc:') ||
        c.tag.startsWith('n17k:') ||
        c.tag.startsWith('qimao:') ||
        c.tag.startsWith('zongheng:'),
    useSiteName: true,
  );
  if (moreWeb.isNotEmpty) {
    groups.add({'group': '更多网文', 'items': moreWeb});
  }

  final sourceRecs = itemsFor(
    (c) => c.tag.startsWith('home:'),
    useSiteName: true,
  );
  if (sourceRecs.isNotEmpty) {
    groups.add({'group': '书源推荐', 'items': sourceRecs});
  }

  return groups;
}

Future<Map<String, dynamic>> _handleGetRankingBooks(Map? args) async {
  final tag = (args?['tag'] as String? ?? '').trim();
  final page = (args?['page'] as num?)?.toInt() ?? 0;
  if (tag.isEmpty) return {'items': const <Map<String, dynamic>>[], 'hasMore': false};
  final pageSize = (args?['pageSize'] as int? ?? 20).clamp(1, 50);
  final res = await fetchCategoryPageForTag(tag, page: page, pageSize: pageSize);
  return {
    'items': [
      for (final b in res.items)
        {
          'title': b.title ?? '',
          'author': b.author ?? '',
          'query': (b.searchQuery?.isNotEmpty == true)
              ? b.searchQuery!
              : (b.title ?? ''),
        },
    ],
    'hasMore': res.hasMore,
  };
}

Future<int> _handleSearch(Map? args) async {
  final text = (args?['query'] as String? ?? '').trim();
  final sourceName = args?['source'] as String?;
  await _activeSearchSub?.cancel();
  _activeSearchSub = null;

  final seq = ++_activeSearchSeq;
  if (text.isEmpty) {
    _sendEvent({
      'type': 'search_update',
      'seq': seq,
      'books': const <Map<String, dynamic>>[],
      'statuses': const <Map<String, dynamic>>[],
      'isComplete': true,
    });
    return seq;
  }

  SearchProviderId? sourceId;
  if (sourceName != null && sourceName.isNotEmpty) {
    for (final id in SearchProviderId.values) {
      if (id.name == sourceName) {
        sourceId = id;
        break;
      }
    }
  }

  final query = SearchQuery(
    text: text,
    source: sourceId,
    syncTraditionalSimplified: false,
    allowVisibleFallback: false,
    maxConcurrency: 2,
    emitThrottle: const Duration(milliseconds: 450),
  );

  _activeSearchSub = SearchManager().searchStream(query).listen(
    (update) {
      if (seq != _activeSearchSeq) return;
      _sendEvent({
        'type': 'search_update',
        'seq': seq,
        'books': [for (final b in update.books) _bookDataToMap(b)],
        'statuses': [
          for (final st in update.providerStatuses.values)
            {
              'id': st.providerId,
              'name': st.displayName,
              'phase': st.phase.name,
              'count': st.resultCount,
            },
        ],
        'isComplete': update.isComplete,
      });
    },
    onError: (Object err) {
      if (seq != _activeSearchSeq) return;
      _sendEvent({
        'type': 'search_error',
        'seq': seq,
        'message': err.toString(),
      });
    },
  );
  return seq;
}

Future<Map<String, dynamic>> _handleGetBookInfo(Map? args) async {
  final url = (args?['link'] as String? ?? '').trim();
  if (url.isEmpty) {
    throw ArgumentError('Missing book link');
  }
  final info = await _fetchBookInfoByUrl(url);
  final exists = await MyLibraryDb.instance.checkIdExists(info.md5);
  final existingBook = exists
      ? (await MyLibraryDb.instance.getAll())
          .where((b) => b.id == info.md5)
          .firstOrNull
      : null;

  return {
    'md5': info.md5,
    'title': info.title,
    'author': info.author ?? '',
    'publisher': info.publisher ?? '',
    'info': info.info ?? '',
    'format': info.format ?? 'epub',
    'description': normalizedBookDescription(info.description) ?? '',
    'link': info.link,
    'mirror': info.mirror ?? '',
    'isFastDownload': info.isFastDownload,
    'mirrors': (info.mirror != null && info.mirror!.isNotEmpty)
        ? <String>[info.mirror!]
        : const <String>[],
    'isChapterSource': (info.mirror ?? '').startsWith('chapter://'),
    'isDownloaded': exists,
    'fileName': existingBook?.fileName ?? '',
  };
}

Future<BookInfoData> _fetchBookInfoByUrl(String url) async {
  final route = await routeBookDetail(url);
  switch (route) {
    case BookDetailRoute.libgen:
      final data = await LibgenService().bookInfo(url);
      if (data == null) throw Exception('无法读取 LibGen 书籍详情');
      return data;
    case BookDetailRoute.zlibrary:
      final result = await ZlibraryProvider().fetchBookInfoWithDiagnostics(url);
      if (result.data != null) return result.data!;
      throw result.error ?? Exception('无法读取 Z-Library 书籍详情');
    case BookDetailRoute.haodoo:
      final data = await HaodooProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('haodoo'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取好读网书籍详情');
      return data;
    case BookDetailRoute.kgbook:
      final data = await KgbookProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('kgbook'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取苦瓜书盘书籍详情');
      return data;
    case BookDetailRoute.welib:
      final data = await WelibProvider().bookInfo(url);
      if (data == null) throw Exception('无法读取 WeLib 书籍详情');
      return data;
    case BookDetailRoute.ixdzs8:
      final data = await Ixdzs8Provider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('ixdzs8'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取爱下电子书详情');
      return data;
    case BookDetailRoute.yabook:
      final data = await YabookProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('yabook'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取雅书详情');
      return data;
    case BookDetailRoute.copymanga:
      final data = await CopyMangaNovelProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('copymanga'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取 CopyManga 轻小说详情');
      return data;
    case BookDetailRoute.novelia:
      final data = await NoveliaProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('novelia'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取轻小说机翻机器人详情');
      return data;
    case BookDetailRoute.wenku8:
      final data = await Wenku8Provider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('wenku8'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取轻小说文库详情');
      return data;
    case BookDetailRoute.sfacg:
      final data = await SfacgProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('sfacg'),
      ).bookInfo(url);
      if (data == null) throw Exception('无法读取 SF轻小说详情');
      return data;
    case BookDetailRoute.webNovel:
      final data = await WebNovelHtmlProvider.fetchBookInfo(url);
      if (data == null) throw Exception('无法读取网文详情');
      return data;
    case null:
      throw Exception('不支持的书籍链接');
  }
}

Future<Map<String, dynamic>> _handleDownloadBook(Map? args) async {
  final md5 = (args?['md5'] as String? ?? '').trim();
  final title = (args?['title'] as String? ?? '').trim();
  final author = args?['author'] as String?;
  final publisher = args?['publisher'] as String?;
  final info = args?['info'] as String?;
  final description = args?['description'] as String?;
  final link = (args?['link'] as String? ?? '').trim();
  final format = (args?['format'] as String? ?? 'epub').trim().toLowerCase();
  final rawMirror = (args?['mirror'] as String? ?? '').trim();
  bool isFastDownload = args?['isFastDownload'] == true;

  if (md5.isEmpty || title.isEmpty) {
    throw ArgumentError('Missing md5 or title');
  }

  final dm = DownloadManager();
  if (rawMirror.startsWith('chapter://')) {
    final taskId = '${md5}_${DateTime.now().millisecondsSinceEpoch}';
    final task = DownloadTask(
      id: taskId,
      md5: md5,
      title: title,
      author: author,
      publisher: publisher,
      info: info,
      description: description,
      link: link,
      format: format == 'txt' ? 'txt' : 'epub',
      mirrors: const [],
      mirrorUrl: rawMirror,
    );
    final started = await dm.startChapterDownload(
      task: task,
      format: format == 'txt'
          ? ChapterExportFormat.txt
          : ChapterExportFormat.epub,
      convertToSimplified: false,
      resolveSource: () async {
        final resolved = await resolveChapterSource(
          id: md5,
          link: link,
          mirror: rawMirror,
        );
        return (toc: resolved.toc, fetcher: resolved.fetcher);
      },
    );
    return {'started': started, 'taskId': taskId};
  }

  String? downloadUrl = rawMirror.isNotEmpty ? rawMirror : null;
  var isDirectLink = isDirectFileUrl(downloadUrl);
  if (isDirectLink) {
    isFastDownload = true;
  }

  final isZlib = downloadUrl != null && downloadUrl.contains('/dl/');
  String? zlibRefusal;
  if (isZlib && !isDirectLink) {
    final resolved = await ZlibraryProvider().resolveBookDownload(link);
    if (resolved.url != null && resolved.url!.isNotEmpty) {
      downloadUrl = resolved.url;
      isDirectLink = true;
      isFastDownload = true;
    } else {
      zlibRefusal = resolved.refusal ?? 'Z-Library 拒绝下载（请检查登录状态或今日额度）';
    }
  }

  final welibPageUrl = isWelibUrl(downloadUrl) ? downloadUrl : null;
  String? welibRefusal;
  if (welibPageUrl != null && !isDirectLink) {
    final resolved = await WelibProvider().resolveDownload(welibPageUrl);
    if (resolved.url != null && resolved.url!.isNotEmpty) {
      downloadUrl = resolved.url;
      isDirectLink = true;
      isFastDownload = true;
    } else {
      welibRefusal = resolved.refusal ?? 'WeLib 未返回有效下载地址';
    }
  }

  final target = chooseDownloadTarget(
    url: downloadUrl,
    fast: isDirectLink,
    refusal: zlibRefusal ?? welibRefusal,
  );
  if (!target.hasUrl) {
    throw Exception(target.refusal ?? '没有可用的下载地址');
  }

  final effectiveUrl = target.url!;
  final taskId = '${md5}_${DateTime.now().millisecondsSinceEpoch}';
  final task = DownloadTask(
    id: taskId,
    md5: md5,
    title: title,
    author: author,
    publisher: publisher,
    info: info,
    description: description,
    link: link,
    format: format.isEmpty ? 'epub' : format,
    mirrors: const [],
    mirrorUrl: effectiveUrl,
    isDirectLink: isFastDownload,
    linkRefresher: isZlib
        ? (pageUrl) async =>
            (await ZlibraryProvider().resolveBookDownload(pageUrl)).url
        : welibPageUrl != null
            ? (_) async =>
                (await WelibProvider().resolveDownload(welibPageUrl)).url
            : null,
  );

  final started = await dm.addDownloadWithMirrorUrl(task, effectiveUrl);
  if (isZlib && started) {
    ZlibraryAccountService.instance.refreshQuota().catchError((_) => null);
  }
  return {'started': started, 'taskId': taskId};
}

String _inferBookSource(MyBook b) {
  final lowerId = b.id.toLowerCase();
  final lowerLink = b.link.toLowerCase();
  if (lowerId.startsWith('copymanga:') ||
      lowerLink.contains('mangacopy.com') ||
      lowerLink.contains('copy202601.com') ||
      lowerLink.contains('2026copy.com')) {
    return 'CopyManga 轻小说';
  }
  if (lowerId.startsWith('novelia:') || lowerLink.contains('novelia.cc')) {
    return '轻小说机翻机器人';
  }
  if (lowerId.startsWith('wenku8:') || lowerLink.contains('wenku8.')) {
    return '轻小说文库';
  }
  if (lowerId.startsWith('sfacg:') || lowerLink.contains('sfacg.com')) {
    return 'SF轻小说';
  }
  if (lowerId.startsWith('linovelib:') || lowerLink.contains('linovelib.com')) {
    return '哔哩轻小说';
  }
  if (lowerId.startsWith('xbiqugeinfo:') ||
      lowerId.startsWith('d8zw:') ||
      lowerId.startsWith('fsshu:') ||
      lowerLink.contains('xbiquge.info') ||
      lowerLink.contains('d8zw.com') ||
      lowerLink.contains('fsshu.com')) {
    return '笔趣阁';
  }
  if (lowerId.startsWith('quanben:') || lowerLink.contains('quanben.io')) {
    return '全本小说网';
  }
  if (lowerId.startsWith('dingdian888:') ||
      lowerLink.contains('dingdian888.com')) {
    return '顶点小说';
  }
  if (lowerId.startsWith('sudugu:') || lowerLink.contains('sudugu.cc')) {
    return '速读谷';
  }
  if (lowerId.startsWith('shuhaige:') || lowerLink.contains('shuhaige.net')) {
    return '书海阁';
  }
  if (lowerLink.contains('haodoo.net')) return '好读网';
  if (lowerLink.contains('kgbook.com')) return '苦瓜书盘';
  if (lowerLink.contains('ixdzs8.com')) return '爱下电子书';
  if (lowerLink.contains('yabook.')) return '雅书';
  if (lowerLink.contains('welib')) return 'WeLib';
  if (lowerLink.contains('ads.php?md5=') || lowerLink.contains('libgen')) {
    return 'Library Genesis';
  }
  if (lowerLink.contains('/book/') ||
      lowerLink.contains('z-lib') ||
      lowerLink.contains('zlibrary') ||
      lowerLink.contains('1lib')) {
    return 'Z-Library';
  }
  return '';
}

Future<Map<String, dynamic>> _handleGetLibrary() async {
  final books = await MyLibraryDb.instance.getAll();
  final tasks = DownloadManager().activeDownloads.values;
  return {
    'books': [
      for (final b in books)
        {
          'id': b.id,
          'title': b.title,
          'author': b.author ?? '',
          'format': b.format ?? 'epub',
          'fileName': b.fileName ?? '',
          'publisher': b.publisher ?? '',
          'source': _inferBookSource(b),
          'link': b.link,
        },
    ],
    'tasks': [for (final t in tasks) _taskToMap(t)],
  };
}

Future<bool> _handleOpenBook(Map? args) async {
  final title = (args?['title'] as String? ?? '').trim();
  final format = (args?['format'] as String? ?? 'epub').trim().toLowerCase();
  final fileName = (args?['fileName'] as String? ?? '').trim();
  final id = (args?['id'] as String? ?? '').trim();

  final resolvedName = fileName.isNotEmpty
      ? fileName
      : generateBookFileName(
          title: title.isNotEmpty ? title : id,
          md5: id,
          format: format,
        );
  final path = await getFilePath(resolvedName);
  final reader = await ReaderPreferences().read(format);
  await const ReaderApps().openBook(
    path: path,
    format: format,
    reader: reader,
  );
  return true;
}

Future<bool> _handleDeleteBook(Map? args) async {
  final id = (args?['id'] as String? ?? '').trim();
  final book = await MyLibraryDb.instance.getId(id);
  if (book == null) throw StateError('书库记录不存在');
  return deleteLibraryBook(id, book.format ?? 'epub', fileName: book.fileName);
}

Future<List<Map<String, dynamic>>> _handleGetSources() async {
  final enabled = await SearchManager().enabledProviders();
  final im = InstanceManager();
  final out = <Map<String, dynamic>>[];

  for (final id in SearchProviderId.values) {
    final isEnabled = enabled.contains(id);
    ProviderMirrorSummary? summary;
    String host = '';
    if (isEnabled && (id == SearchProviderId.zlibrary ||
        id == SearchProviderId.libgen ||
        id == SearchProviderId.welib)) {
      final svc = id == SearchProviderId.zlibrary
          ? MirrorService.zlibrary
          : (id == SearchProviderId.libgen
              ? MirrorService.libgen
              : MirrorService.welib);
      final views = await im.cachedInstances(svc);
      summary = ProviderMirrorSummary.fromInstances(
        id, views, probeCompleted: im.hasCompletedProbe(svc),
      );
      final firstUp = views.where((v) => v.enabled && !v.isDown).firstOrNull;
      host = firstUp?.host ?? views.where((v) => v.enabled).firstOrNull?.host ?? '';
    } else if (isEnabled) {
      host = im.effectiveDirectSiteHost(id.name);
      final probe = im.directProbeResultFor(id.name);
      summary = ProviderMirrorSummary.fromDirectProbe(id, host, probe);
    }

    out.add({
      'id': id.name,
      'name': _providerDisplayNames[id] ?? id.name,
      'enabled': isEnabled,
      'status': summary?.level.name ?? 'disabled',
      'latency': summary?.bestLatencyMs,
      'online': summary?.onlineMirrors ?? 0,
      'host': host,
    });
  }
  return out;
}

Future<bool> _handleSetSourceEnabled(Map? args) async {
  final idName = args?['id'] as String?;
  final enabled = args?['enabled'] as bool? ?? false;
  if (idName == null) return false;
  for (final id in SearchProviderId.values) {
    if (id.name == idName) {
      await SearchManager().setProviderEnabled(id, enabled);
      return true;
    }
  }
  return false;
}

Future<Map<String, dynamic>> _handleGetZlibAccount() async {
  final svc = ZlibraryAccountService.instance;
  final creds = await svc.loadCredentials();
  if (creds == null) {
    return {'loggedIn': false};
  }
  final quota = await svc.loadCachedQuota(expectedUserId: creds.userId);
  return {
    'loggedIn': true,
    'email': creds.email ?? creds.userId,
    'userId': creds.userId,
    'remaining': quota?.remaining,
    'dailyLimit': quota?.limit,
  };
}

Future<Map<String, dynamic>> _handleLoginZlibPassword(Map? args) async {
  final email = (args?['email'] as String? ?? '').trim();
  final password = args?['password'] as String? ?? '';
  if (email.isEmpty || password.isEmpty) {
    throw ArgumentError('请输入邮箱和密码');
  }
  final manager = InstanceManager();
  const service = MirrorService.zlibrary;
  return runLitePasswordLogin(
    onWaiting: () => _sendEvent({'type': 'login_waiting_mirrors'}),
    enabled: () => manager.enabledUrls(service),
    confirmed: (args?['confirmedOrigins'] as List?)?.cast<String>(),
    probe: () async {
      final batch = await manager.probeService(service);
      final reachable = loginOrigins([
        for (final probe in batch.values)
          if (probe.reachable) probe.finalOrigin ?? probe.url,
      ]).toSet();
      return loginOrigins(await manager.enabledUrls(service))
          .where(reachable.contains)
          .toList();
    },
    authenticate: (origin) async {
      final res = await ZlibraryAccountService.instance.loginWithPassword(
        email: email,
        password: password,
        origin: origin,
      );
      return {
        'loggedIn': true,
        'email': res.credentials.email ?? res.credentials.userId,
        'userId': res.credentials.userId,
        'remaining': res.quota?.remaining,
        'dailyLimit': res.quota?.limit,
      };
    },
  );
}

Future<Map<String, dynamic>> _handleLoginZlibToken(Map? args) async {
  final userId = (args?['userId'] as String? ?? '').trim();
  final userKey = (args?['userKey'] as String? ?? '').trim();
  if (userId.isEmpty || userKey.isEmpty) {
    throw ArgumentError('请输入 remix_userid 和 remix_userkey');
  }
  final res = await ZlibraryAccountService.instance.loginWithToken(
    userId: userId,
    userKey: userKey,
  );
  return {
    'loggedIn': true,
    'email': res.credentials.email ?? res.credentials.userId,
    'userId': res.credentials.userId,
    'remaining': res.quota?.remaining,
    'dailyLimit': res.quota?.limit,
  };
}

Future<Map<String, dynamic>> _handleRefreshZlibQuota() async {
  final svc = ZlibraryAccountService.instance;
  final creds = await svc.loadCredentials();
  if (creds == null) return {'loggedIn': false};
  final quota = await svc.refreshQuota();
  return {
    'loggedIn': true,
    'email': creds.email ?? creds.userId,
    'userId': creds.userId,
    'remaining': quota?.remaining,
    'dailyLimit': quota?.limit,
  };
}

Future<Map<String, dynamic>> _handleCheckUpdate({bool automatic = false}) async {
  final updates = AutomaticUpdate.instance;
  final res = automatic ? await updates.check() : await updates.manual();
  if (res == null) return {};
  return {
    'hasUpdate': res.hasUpdate,
    'currentVersion': res.currentVersion,
    'latestVersion': res.latestVersion,
    'releaseUrl': res.releaseUrl,
    'releaseNotes': res.releaseNotes,
  };
}

Map<String, dynamic> _bookDataToMap(BookData b) => {
      'md5': b.md5,
      'title': b.title,
      'author': b.author ?? '',
      'publisher': b.publisher ?? '',
      'info': b.info ?? '',
      'link': b.link,
      'source': b.source ?? '',
    };

Map<String, dynamic> _taskToMap(DownloadTask t) => {
      'id': t.id,
      'title': t.title,
      'status': t.status.name,
      'progress': (t.progress * 100).round().clamp(0, 100),
      'error': t.errorMessage ?? '',
      'format': t.format,
    };
