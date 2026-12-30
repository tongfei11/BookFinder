// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io';

// Package imports:
import 'package:dio/dio.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

// Flutter imports:
import 'package:flutter/foundation.dart';

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/bookfinder/downloads/zip_txt_extractor.dart';
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/services/database.dart' show MyLibraryDb, MyBook;
import 'package:openlib/services/download_notification.dart';
import 'package:openlib/services/library_history_manifest.dart';
import 'package:openlib/services/files.dart'
    show
        generateBookFileName,
        inferFormatFromContentDisposition,
        inferFormatFromFilenameOrUrl,
        inferFormatFromMimeType,
        mimeTypeForFormat,
        normalizeBookFormat,
        sniffFormatFromFile;
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/mirror_fetcher.dart';

enum DownloadStatus {
  queued,
  fetchingMirrors,
  downloadingMirrors,
  downloading,
  paused,
  verifying,
  completed,
  failed,
  cancelled
}

/// Human label for a download mirror's host, shown in notifications
/// and the active-downloads list so users always see where a file is
/// coming from.
String mirrorSourceLabel(String url) {
  final trimmed = url.trim();
  if (trimmed.startsWith('chapter://')) {
    final rest = trimmed.substring('chapter://'.length);
    final slash = rest.indexOf('/');
    final schemeKind =
        (slash == -1 ? rest : rest.substring(0, slash)).toLowerCase();
    final payload = slash == -1 ? '' : rest.substring(slash + 1);
    if (schemeKind == 'sfacg') return 'SF轻小说';
    if (schemeKind == 'novelia') return '轻小说机翻机器人';
    if (schemeKind == 'copymanga') return 'CopyManga';
    if (schemeKind == 'webnovel' && payload.isNotEmpty) {
      final decoded = Uri.decodeComponent(payload);
      return mirrorSourceLabel(decoded);
    }
  }
  final host = Uri.tryParse(trimmed)?.host.toLowerCase() ?? '';
  if (host.isEmpty) return trimmed;
  if (host.contains('libgen') || host.contains('lgli')) {
    return 'LibGen';
  }
  if (host.contains('z-lib') ||
      host.contains('zlibrary') ||
      host.contains('1lib') ||
      host.contains('artificial')) {
    return 'Z-Library';
  }
  if (host.contains('ipfs')) return 'IPFS';
  if (host.contains('haodoo')) return '好读网';
  if (host.contains('kgbook')) return '苦瓜书盘';
  if (host.contains('ixdzs8')) return '爱下电子书';
  if (host.contains('yabook')) return '雅书';
  if (host.contains('welib')) return 'WeLib';
  if (host.contains('sfacg')) return 'SF轻小说';
  if (host.contains('novelia')) return '轻小说机翻机器人';
  if (host.contains('mangacopy') || host.contains('copymanga')) {
    return 'CopyManga';
  }
  if (host.contains('wenku8')) return '轻小说文库';
  if (host.contains('linovelib')) return '哔哩轻小说';
  if (host.contains('quanben')) return '全本小说网';
  if (host.contains('dingdian888')) return '顶点小说';
  if (host.contains('xbiquge') ||
      host.contains('d8zw') ||
      host.contains('fsshu')) {
    return '笔趣阁';
  }
  if (host.contains('sudugu')) return '速读谷';
  if (host.contains('shuhaige')) return '书海阁';
  return host;
}

class DownloadTask {
  final String id;
  final String md5;
  final String title;
  final String? author;
  final String? thumbnail;
  final String? publisher;
  final String? info;
  final String format;
  final String? description;
  final String link;
  final List<String> mirrors;
  final String? mirrorUrl; // URL to fetch mirrors from (for retry)
  final bool isDirectLink;

  /// For direct links that expire (z-lib's signed CDN URLs): called
  /// with the book page URL when every mirror has failed, expected to
  /// return a fresh direct URL or null. Kept as a plain function so
  /// the manager stays decoupled from any search provider.
  final Future<String?> Function(String bookPageUrl)? linkRefresher;

  DownloadStatus status;
  double progress;
  int downloadedBytes;
  int totalBytes;
  String? errorMessage;
  String? statusLabel;
  int? waitingSeconds;
  CancelToken? cancelToken;

  DownloadTask({
    required this.id,
    required this.md5,
    required this.title,
    required this.mirrors,
    required this.format,
    this.author,
    this.thumbnail,
    this.publisher,
    this.info,
    this.description,
    required this.link,
    this.mirrorUrl,
    this.isDirectLink = false,
    this.linkRefresher,
    this.status = DownloadStatus.queued,
    this.progress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.errorMessage,
    this.statusLabel,
    this.waitingSeconds,
    this.cancelToken,
  });

  DownloadTask copyWith({
    DownloadStatus? status,
    double? progress,
    int? downloadedBytes,
    int? totalBytes,
    String? errorMessage,
    String? statusLabel,
    int? waitingSeconds,
    CancelToken? cancelToken,
    List<String>? mirrors,
    String? mirrorUrl,
    bool? isDirectLink,
    Future<String?> Function(String bookPageUrl)? linkRefresher,
  }) {
    return DownloadTask(
      id: id,
      md5: md5,
      title: title,
      mirrors: mirrors ?? this.mirrors,
      format: format,
      author: author,
      thumbnail: thumbnail,
      publisher: publisher,
      info: info,
      description: description,
      link: link,
      mirrorUrl: mirrorUrl ?? this.mirrorUrl,
      isDirectLink: isDirectLink ?? this.isDirectLink,
      linkRefresher: linkRefresher ?? this.linkRefresher,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      errorMessage: errorMessage ?? this.errorMessage,
      statusLabel: statusLabel ?? this.statusLabel,
      waitingSeconds: waitingSeconds ?? this.waitingSeconds,
      cancelToken: cancelToken ?? this.cancelToken,
    );
  }
}

class DownloadManager {
  static final DownloadManager _instance = DownloadManager._internal();
  factory DownloadManager() => _instance;
  DownloadManager._internal();

  final MyLibraryDb _database = MyLibraryDb.instance;
  final DownloadNotificationService _notificationService =
      DownloadNotificationService();
  final AppLogger _logger = AppLogger();

  final Map<String, DownloadTask> _activeDownloads = {};
  final StreamController<Map<String, DownloadTask>> _downloadsController =
      StreamController<Map<String, DownloadTask>>.broadcast();

  bool einkThrottleEnabled = false;
  Duration einkProgressInterval = const Duration(seconds: 3);
  DateTime Function() _clock = DateTime.now;
  final Map<String, DateTime> _lastUiProgressEmitAt = {};
  final Map<String, int> _lastUiProgressPercent = {};

  @visibleForTesting
  void configureProgressThrottleForTest({
    required bool enabled,
    Duration interval = const Duration(seconds: 3),
    DateTime Function()? clock,
  }) {
    einkThrottleEnabled = enabled;
    einkProgressInterval = interval;
    _clock = clock ?? DateTime.now;
    _lastUiProgressEmitAt.clear();
    _lastUiProgressPercent.clear();
  }

  @visibleForTesting
  void putTaskForTest(DownloadTask task) {
    _activeDownloads[task.id] = task;
  }

  @visibleForTesting
  void recordProgressForTest(
    String taskId,
    double progress,
    int downloaded,
    int total,
  ) {
    _updateTaskProgress(taskId, progress, downloaded, total);
  }

  // Constants for download completion timing
  // Completed tasks briefly show in the queue (3s total) then clear automatically.
  static const Duration _notificationClearDelay = Duration(seconds: 2);
  static const Duration _totalCompletionTime = Duration(seconds: 4);
  static final Duration _taskRemovalDelay =
      _totalCompletionTime - _notificationClearDelay;

  static const String _pendingQueuePrefKey = 'pending_download_queue_v1';

  final Map<String, ({ChapterExportFormat format, bool convertToSimplified})>
      _chapterTaskOptions = {};

  /// Optional resolver wired at app startup so persisted chapter downloads can
  /// automatically resume after a crash, force-stop, or overwrite-install.
  Future<
      ({
        List<ChapterRef> toc,
        Future<String> Function(ChapterRef) fetcher,
      })> Function({
    required String id,
    required String link,
    String? mirror,
  })? chapterSourceResolver;

  /// Monotonically incremented whenever a download finishes inserting into
  /// MyLibraryDb (or library contents change), so cached Riverpod providers
  /// refresh immediately even when MyLibraryPage is not mounted.
  final ValueNotifier<int> libraryRevision = ValueNotifier<int>(0);

  void notifyLibraryChanged() {
    libraryRevision.value++;
  }

  Future<void> _persistPendingQueue() async {
    try {
      final entries = <Map<String, dynamic>>[];
      for (final task in _activeDownloads.values) {
        if (task.status == DownloadStatus.completed ||
            task.status == DownloadStatus.cancelled) {
          continue;
        }
        final chapterOpts = _chapterTaskOptions[task.id];
        entries.add({
          'id': task.id,
          'md5': task.md5,
          'title': task.title,
          'author': task.author,
          'thumbnail': task.thumbnail,
          'publisher': task.publisher,
          'info': task.info,
          'format': task.format,
          'description': task.description,
          'link': task.link,
          'mirrors': task.mirrors,
          'mirrorUrl': task.mirrorUrl,
          'isDirectLink': task.isDirectLink,
          'isChapter': chapterOpts != null,
          if (chapterOpts != null)
            'chapterFormat':
                chapterOpts.format == ChapterExportFormat.txt ? 'txt' : 'epub',
          if (chapterOpts != null)
            'convertToSimplified': chapterOpts.convertToSimplified,
        });
      }
      await _database.savePreference(_pendingQueuePrefKey, jsonEncode(entries));
    } catch (_) {}
  }

  Future<void> _restorePendingQueue() async {
    try {
      final raw = await _database
          .getPreference(_pendingQueuePrefKey)
          .catchError((_) => null);
      if (raw is! String || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List || decoded.isEmpty) return;

      _logger.info('Restoring ${decoded.length} unfinished download(s)',
          tag: 'DownloadManager');

      for (final entry in decoded) {
        if (entry is! Map) continue;
        final id = entry['id']?.toString() ?? '';
        final md5 = entry['md5']?.toString() ?? '';
        final title = entry['title']?.toString() ?? '';
        final link = entry['link']?.toString() ?? '';
        if (id.isEmpty || md5.isEmpty || title.isEmpty) continue;

        final mirrorsRaw = entry['mirrors'];
        final mirrors = mirrorsRaw is List
            ? mirrorsRaw.map((e) => e.toString()).toList()
            : <String>[];
        final mirrorUrl = entry['mirrorUrl']?.toString();
        final task = DownloadTask(
          id: id,
          md5: md5,
          title: title,
          author: entry['author']?.toString(),
          thumbnail: entry['thumbnail']?.toString(),
          publisher: entry['publisher']?.toString(),
          info: entry['info']?.toString(),
          format: entry['format']?.toString() ?? 'epub',
          description: entry['description']?.toString(),
          link: link,
          mirrors: mirrors,
          mirrorUrl: mirrorUrl,
          isDirectLink: entry['isDirectLink'] == true,
        );

        final isChapter = entry['isChapter'] == true;
        if (isChapter) {
          final resolver = chapterSourceResolver;
          if (resolver == null) continue;
          final fmt = entry['chapterFormat']?.toString() == 'txt'
              ? ChapterExportFormat.txt
              : ChapterExportFormat.epub;
          final convert = entry['convertToSimplified'] == true;
          await startChapterDownload(
            task: task,
            format: fmt,
            convertToSimplified: convert,
            resolveSource: () => resolver(
              id: task.md5,
              link: task.link,
              mirror: task.mirrorUrl,
            ),
          );
        } else if (mirrors.isNotEmpty) {
          await addDownload(task);
        } else if (mirrorUrl != null && mirrorUrl.isNotEmpty) {
          await addDownloadWithMirrorUrl(task, mirrorUrl);
        }
      }
    } catch (e) {
      _logger.warning('Failed to restore pending download queue',
          tag: 'DownloadManager', metadata: {'error': '$e'});
    }
  }

  Stream<Map<String, DownloadTask>> get downloadsStream =>
      _downloadsController.stream;

  Map<String, DownloadTask> get activeDownloads => {
        for (final entry in _activeDownloads.entries)
          entry.key: entry.value.copyWith(),
      };

  Future<void> initialize() async {
    await _notificationService.initialize();
    await _notificationService.cancelAllNotifications();
    _logger.info('DownloadManager initialized', tag: 'DownloadManager');
    await _restorePendingQueue();
  }

  Future<String> _getFilePath(String fileName, {String? taskId}) async {
    final bookStorageDirectory =
        (await _database.getPreference('bookStorageDirectory'))?.toString() ??
            '';
    if (bookStorageDirectory.startsWith('content://')) {
      final safeTask =
          (taskId ?? 'dl').replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      return '${Directory.systemTemp.path}/bf_${safeTask}_$fileName';
    }
    return '$bookStorageDirectory/$fileName';
  }

  /// Ensures the book storage directory exists (users can delete it or point
  /// the preference at a removable drive). Returns the directory path.
  Future<String> _ensureStorageDirectory() async {
    final bookStorageDirectory =
        (await _database.getPreference('bookStorageDirectory'))?.toString() ??
            '';
    if (bookStorageDirectory.startsWith('content://')) {
      return Directory.systemTemp.path;
    }
    final dir = Directory(bookStorageDirectory);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
      _logger.info('Created book storage directory',
          tag: 'DownloadManager', metadata: {'path': bookStorageDirectory});
    }
    return bookStorageDirectory;
  }

  /// Orders mirrors for throughput: partner/CDN https mirrors first,
  /// IPFS gateways last. Public IPFS gateways throttle hard (often
  /// <300 KB/s vs 1 MB/s+ from the CDNs), so they are the fallback,
  /// not the first choice. Dead domains are dropped entirely.
  List<String> _reorderMirrors(List<String> mirrors) {
    final httpsMirrors = <String>[];
    final ipfsMirrors = <String>[];

    const deadHosts = ['annas-archive.org', '1lib.sk'];
    for (final element in mirrors) {
      final host = Uri.tryParse(element)?.host.toLowerCase() ?? '';
      if (deadHosts.any((dead) => host == dead || host.endsWith('.$dead'))) {
        continue;
      }
      if (element.contains('ipfs')) {
        ipfsMirrors.add(element);
      } else {
        httpsMirrors.add(element);
      }
    }
    return [...httpsMirrors, ...ipfsMirrors];
  }

  Future<bool> _verifyFileCheckSum(
      {required String md5Hash, required String filePath}) async {
    try {
      final file = File(filePath);
      final stream = file.openRead();
      final hash = await md5.bind(stream).first;
      if (md5Hash == hash.toString()) {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Server overload or throttling: worth retrying the same mirror shortly.
  /// Expired links (403) and client errors are permanent - move to the next
  /// mirror instead.
  bool _isTransientMirrorError(Object e) {
    if (e is! DioException) return false;
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return true;
    }
    final status = e.response?.statusCode;
    return status != null && {429, 500, 502, 503, 504}.contains(status);
  }

  /// True when a task for the same book (md5) is already in flight. Downloads
  /// write to the same file path, so two concurrent tasks for one book corrupt
  /// each other and trigger mirror 500s.
  bool _hasActiveDownloadFor(String md5) {
    return _activeDownloads.values.any((t) =>
        t.md5 == md5 &&
        t.status != DownloadStatus.completed &&
        t.status != DownloadStatus.failed &&
        t.status != DownloadStatus.cancelled);
  }

  Future<bool> _canAdd(DownloadTask task, String title) async {
    if (_activeDownloads.containsKey(task.id) ||
        _hasActiveDownloadFor(task.md5)) {
      _logger.warning('Download already active: $title',
          tag: 'DownloadManager');
      if (!_activeDownloads.containsKey(task.id)) {
        await _notificationService.showDownloadNotification(
          id: task.md5.hashCode,
          title: 'Already downloading: $title',
          progress: -1,
        );
      }
      return false;
    }
    return true;
  }

  Future<bool> addDownload(DownloadTask task) async {
    if (!await _canAdd(task, task.title)) return false;

    _logger.info('Adding download: ${task.title} (${task.format})',
        tag: 'DownloadManager');
    _activeDownloads[task.id] = task;
    _notifyListeners();
    unawaited(_persistPendingQueue());

    await _notificationService.showDownloadNotification(
      id: task.id.hashCode,
      title: 'Queued: ${task.title}',
      progress: 0,
    );

    // Start download in background (fire-and-forget)
    _startDownload(task);
    return true;
  }

  Future<bool> addDownloadWithMirrorUrl(
      DownloadTask task, String mirrorUrl) async {
    if (!await _canAdd(task, task.title)) return false;

    _logger.info(
        'Adding download with mirror URL: ${task.title} (${task.format})',
        tag: 'DownloadManager');

    // Store the mirror URL in the task for potential retry
    final taskWithMirrorUrl = task.copyWith(mirrorUrl: mirrorUrl);
    _activeDownloads[task.id] = taskWithMirrorUrl;
    _notifyListeners();
    unawaited(_persistPendingQueue());

    await _notificationService.showDownloadNotification(
      id: task.id.hashCode,
      title: 'Queued: ${task.title}',
      progress: 0,
    );

    // Start download in background (fire-and-forget)
    _startDownloadWithMirrorUrl(taskWithMirrorUrl, mirrorUrl);
    return true;
  }

  Future<void> pauseDownload(String taskId) async {
    if (_activeDownloads.containsKey(taskId)) {
      final task = _activeDownloads[taskId]!;
      if (task.status == DownloadStatus.downloading ||
          task.status == DownloadStatus.downloadingMirrors ||
          task.status == DownloadStatus.queued ||
          task.status == DownloadStatus.fetchingMirrors) {
        task.cancelToken?.cancel();
        _updateTaskStatus(taskId, DownloadStatus.paused);
        await _notificationService.showDownloadNotification(
          id: task.id.hashCode,
          title: task.title,
          body: 'Paused',
          progress: (task.progress * 100).toInt(),
        );
      }
    }
  }

  Future<void> resumeDownload(String taskId) async {
    if (!_activeDownloads.containsKey(taskId)) return;
    final task = _activeDownloads[taskId]!;

    if (task.status == DownloadStatus.paused) {
      _logger.info('Resuming download: ${task.title}', tag: 'DownloadManager');
      final newToken = CancelToken();
      // Update the task in the map
      _activeDownloads[taskId] = task.copyWith(
        status: DownloadStatus.queued,
        cancelToken: newToken,
        errorMessage: null,
      );
      _notifyListeners();

      // Get the updated task to start the download
      final taskToStart = _activeDownloads[taskId]!;
      if (taskToStart.mirrors.isNotEmpty) {
        _startDownload(taskToStart);
      } else if (taskToStart.mirrorUrl != null) {
        _startDownloadWithMirrorUrl(taskToStart, taskToStart.mirrorUrl!);
      } else {
        _startDownload(taskToStart);
      }
    }
  }

  Future<void> retryDownload(String taskId) async {
    if (!_activeDownloads.containsKey(taskId)) return;
    final task = _activeDownloads[taskId]!;

    if (task.status == DownloadStatus.failed) {
      _logger.info('Retrying download from beginning: ${task.title}',
          tag: 'DownloadManager');

      // 1. Delete the existing file to force a restart
      try {
        String bookFileName = generateBookFileName(
          title: task.title,
          author: task.author,
          info: task.info,
          format: task.format,
          md5: task.md5,
        );
        String filePath = await _getFilePath(bookFileName);
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
          _logger.info('Deleted partial file at: $filePath',
              tag: 'DownloadManager');
        }
      } catch (e) {
        _logger.error('Error deleting partial file for retry: $e',
            tag: 'DownloadManager');
      }

      // 2. Reset progress and re-queue the download
      final newToken = CancelToken();
      _activeDownloads[taskId] = task.copyWith(
        status: DownloadStatus.queued,
        cancelToken: newToken,
        errorMessage: null,
        progress: 0.0,
        downloadedBytes: 0,
        totalBytes: 0,
      );
      _notifyListeners();

      // 3. Start the download process again
      final taskToStart = _activeDownloads[taskId]!;
      if (taskToStart.mirrors.isNotEmpty) {
        _startDownload(taskToStart);
      } else if (taskToStart.mirrorUrl != null) {
        _startDownloadWithMirrorUrl(taskToStart, taskToStart.mirrorUrl!);
      } else {
        _startDownload(taskToStart);
      }
    }
  }

  Future<void> restartDownloadWithMirrors(
      String taskId, List<String> mirrors) async {
    if (!_activeDownloads.containsKey(taskId)) return;
    final oldTask = _activeDownloads[taskId]!;

    _logger.info('Restarting download with new mirrors: ${oldTask.title}',
        tag: 'DownloadManager');

    // Reset and update the task in one go
    final updatedTask = oldTask.copyWith(
      status: DownloadStatus.queued,
      mirrors: mirrors,
      errorMessage: null,
      progress: 0.0,
      downloadedBytes: 0,
      totalBytes: 0,
      cancelToken: CancelToken(),
    );
    _activeDownloads[taskId] = updatedTask;
    _notifyListeners(); // Notify UI of the change

    _startDownload(updatedTask); // Start the download process
  }

  /// Resumes everything the OS suspension cut off: paused and failed
  /// tasks continue from their partial files. Called when the app comes
  /// back to the foreground - Android suspends the process shortly after
  /// the user leaves, which kills open sockets mid-transfer; the partial
  /// bytes on disk are the recovery point, so the download continues
  /// where it broke instead of dying with "connection closed".
  Future<void> resumeInterruptedDownloads() async {
    final interrupted = _activeDownloads.values
        .where((t) =>
            t.status == DownloadStatus.paused ||
            t.status == DownloadStatus.failed)
        .map((t) => t.id)
        .toList();

    if (interrupted.isEmpty) return;

    _logger.info('Resuming ${interrupted.length} interrupted downloads',
        tag: 'DownloadManager');
    for (final id in interrupted) {
      final task = _activeDownloads[id];
      if (task == null) continue;
      if (task.status == DownloadStatus.paused) {
        await resumeDownload(id);
      } else {
        // Failed tasks: retry, but keep the partial file so the Range
        // request continues instead of restarting from zero.
        await _retryDownloadKeepingPartial(id);
      }
    }
  }

  /// Retry that does NOT delete the partial file first, so the server's
  /// Range support picks up from the last byte on disk.
  Future<void> _retryDownloadKeepingPartial(String taskId) async {
    if (!_activeDownloads.containsKey(taskId)) return;
    final task = _activeDownloads[taskId]!;
    if (task.status != DownloadStatus.failed) return;

    final newToken = CancelToken();
    _activeDownloads[taskId] = task.copyWith(
      status: DownloadStatus.queued,
      cancelToken: newToken,
      errorMessage: null,
    );
    _notifyListeners();

    final taskToStart = _activeDownloads[taskId]!;
    if (taskToStart.mirrors.isNotEmpty) {
      _startDownload(taskToStart);
    } else if (taskToStart.mirrorUrl != null) {
      _startDownloadWithMirrorUrl(taskToStart, taskToStart.mirrorUrl!);
    }
  }

  Future<void> _startDownload(DownloadTask task) async {
    _logger.info('Starting download for: ${task.title} (${task.format})',
        tag: 'DownloadManager',
        metadata: {
          'taskId': task.id,
          'md5': task.md5,
          'mirrors': task.mirrors.length,
        });

    if (task.mirrors.isEmpty) {
      if (task.mirrorUrl != null) {
        _logger.info('No mirrors, using mirrorUrl: ${task.mirrorUrl}',
            tag: 'DownloadManager');
        await _startDownloadWithMirrorUrl(task, task.mirrorUrl!);
        return;
      }
      _logger.warning('No mirrors available for: ${task.title}',
          tag: 'DownloadManager');
      _handleDownloadFailure(task.id, 'No mirrors available!');
      return;
    }

    String bookFileName = generateBookFileName(
      title: task.title,
      author: task.author,
      info: task.info,
      format: task.format,
      md5: task.md5,
    );
    String path = await _getFilePath(bookFileName, taskId: task.id);
    List<String> orderedMirrors = _reorderMirrors(task.mirrors);

    _logger.debug('Reordered mirrors for: ${task.title}',
        tag: 'DownloadManager',
        metadata: {
          'ipfs_count': orderedMirrors.where((m) => m.contains('ipfs')).length,
          'https_count':
              orderedMirrors.where((m) => !m.contains('ipfs')).length,
        });

    await _executeDownloadLoop(task.id, orderedMirrors, path, bookFileName);
  }

  Future<void> continueMirrorWaiting(
      String taskId, InAppWebViewKeepAlive session) async {
    final task = _activeDownloads[taskId];
    if (task == null || task.mirrorUrl == null) {
      await InAppWebViewController.disposeKeepAlive(session);
      return;
    }
    final resumed = task.copyWith(cancelToken: CancelToken());
    _activeDownloads[taskId] = resumed;
    unawaited(_startDownloadWithMirrorUrl(resumed, task.mirrorUrl!,
        session: session));
  }

  Future<void> _startDownloadWithMirrorUrl(DownloadTask task, String mirrorUrl,
      {InAppWebViewKeepAlive? session}) async {
    try {
      _logger.info('Starting download with mirror URL for: ${task.title}',
          tag: 'DownloadManager');

      _updateTaskStatus(task.id, DownloadStatus.fetchingMirrors);
      await _notificationService.showDownloadNotification(
        id: task.id.hashCode,
        title: task.title,
        body: task.isDirectLink
            ? 'Starting fast download...'
            : 'Getting mirrors...',
        progress: 0,
      );

      final mirrorFetcher = MirrorFetcherService();
      // Ensure we check for cancellation
      if (!_activeDownloads.containsKey(task.id) ||
          _activeDownloads[task.id]?.status == DownloadStatus.cancelled) {
        return;
      }

      List<String> fetchedMirrors = [];
      if (task.isDirectLink) {
        _logger.info('Using direct/fast download link',
            tag: 'DownloadManager', metadata: {'url': mirrorUrl});
        fetchedMirrors = [mirrorUrl];
      } else {
        try {
          fetchedMirrors = await mirrorFetcher.fetchMirrors(
            mirrorUrl,
            session: session,
            cancelled: task.cancelToken?.whenCancel,
            onWaiting: (seconds) {
              final current = _activeDownloads[task.id];
              if (current == null ||
                  current.status != DownloadStatus.fetchingMirrors) {
                return;
              }
              if (current.waitingSeconds == seconds) return;
              _activeDownloads[task.id] =
                  current.copyWith(waitingSeconds: seconds);
              _notifyListeners();
              unawaited(_notificationService.showDownloadNotification(
                id: task.id.hashCode,
                title: task.title,
                body: 'Waiting ${seconds}s',
                progress: 0,
              ));
            },
          );
        } catch (e) {
          _logger.error('Mirror fetching threw error: $e',
              tag: 'DownloadManager');
        }
      }

      if (!_activeDownloads.containsKey(task.id)) {
        _logger.warning('Task cancelled while fetching mirrors: ${task.title}',
            tag: 'DownloadManager');
        return;
      }

      final currentTask = _activeDownloads[task.id]!;
      if (currentTask.status == DownloadStatus.paused ||
          currentTask.status == DownloadStatus.cancelled) {
        return;
      }

      if (fetchedMirrors.isEmpty) {
        _logger.error('Background mirror fetching failed for: ${task.title}',
            tag: 'DownloadManager');
        _updateTaskStatus(task.id, DownloadStatus.failed,
            errorMessage: 'Manual verification required');
        await _notificationService.showDownloadNotification(
          id: task.id.hashCode,
          title: task.title,
          body: 'Manual verification needed',
          progress: -1,
        );
        await Future.delayed(_notificationClearDelay);
        await _notificationService.cancelNotification(task.id.hashCode);
        return;
      }

      _logger.info(
          'Successfully fetched ${fetchedMirrors.length} mirrors for: ${task.title}',
          tag: 'DownloadManager');

      final updatedTask =
          _activeDownloads[task.id]!.copyWith(mirrors: fetchedMirrors);
      _activeDownloads[task.id] = updatedTask;

      // Proceed to download loop

      String bookFileName = generateBookFileName(
        title: updatedTask.title,
        author: updatedTask.author,
        info: updatedTask.info,
        format: updatedTask.format,
        md5: updatedTask.md5,
      );
      String path = await _getFilePath(bookFileName, taskId: updatedTask.id);
      List<String> orderedMirrors = _reorderMirrors(fetchedMirrors);

      await _executeDownloadLoop(
          updatedTask.id, orderedMirrors, path, bookFileName);
    } catch (e) {
      _logger.error('Error in startDownloadWithMirrorUrl',
          tag: 'DownloadManager', error: e);
      _handleDownloadFailure(task.id, 'Error getting mirrors');
    }
  }

  Future<void> _executeDownloadLoop(
      String taskId, List<String> mirrors, String filePath, String fileName,
      {int refreshRound = 0}) async {
    DownloadTask? task = _activeDownloads[taskId];
    if (task == null) return;

    // Create a NEW cancel token for this loop if one doesn't exist or is cancelled
    if (task.cancelToken == null || task.cancelToken!.isCancelled) {
      CancelToken token = CancelToken();
      _activeDownloads[taskId] = task.copyWith(cancelToken: token);
      task = _activeDownloads[taskId]!;
    }

    _updateTaskStatus(taskId, DownloadStatus.downloadingMirrors);
    await _notificationService.showDownloadNotification(
      id: task.id.hashCode,
      title: task.title,
      body: 'Finding available mirror...',
      progress: (task.progress * 100).toInt(),
    );

    if (mirrors.isEmpty) {
      _handleDownloadFailure(taskId, 'No working mirrors available!');
      return;
    }

    // The download loop tries mirrors in order and falls through on
    // failure, so no upfront probe is needed - probing every mirror
    // with HEAD requests only added seconds before the first byte.
    final sortedMirrors = List<String>.from(mirrors);

    bool downloadSuccessful = false;
    String? detectedFormat;
    int mirrorIndex = 0;
    // Mirrors regularly return 500/502/504 under load; a short backoff retry
    // on the same mirror usually succeeds and resumes the partial file.
    const maxAttemptsPerMirror = 3;
    // Signed direct links (z-lib CDN) expire after a couple of hours;
    // instead of dying with "all mirrors failed", re-resolve a fresh
    // link from the book page and try again.
    const maxLinkRefreshes = 2;
    int attempt = 0;
    bool lastErrorRetryable = false;

    Duration backoffFor(int attempt) =>
        Duration(seconds: 2 * (1 << (attempt - 1).clamp(0, 3)));

    while (mirrorIndex < sortedMirrors.length && !downloadSuccessful) {
      task = _activeDownloads[taskId];
      if (task == null ||
          task.status == DownloadStatus.paused ||
          task.status == DownloadStatus.cancelled) {
        return;
      }

      String currentMirror = sortedMirrors[mirrorIndex];
      _logger.info('Attempting download from: $currentMirror',
          tag: 'DownloadManager',
          metadata: {
            'isFastDownload': task.isDirectLink,
            if (attempt > 0) 'attempt': attempt + 1,
          });

      lastErrorRetryable = false;
      try {
        _updateTaskStatus(taskId, DownloadStatus.downloading);
        await _notificationService.showDownloadNotification(
          id: task.id.hashCode,
          title: task.title,
          body: 'Downloading from ${mirrorSourceLabel(currentMirror)}...',
          progress: (task.progress * 100).toInt(),
        );

        final outcome = await _downloadFileWithResume(
          url: currentMirror,
          savePath: filePath,
          taskId: taskId,
          cancelToken: task.cancelToken!,
        );

        if (outcome.completed) {
          downloadSuccessful = true;
          detectedFormat = outcome.detectedFormat;
        }
      } catch (e) {
        if (e is DioException && e.type == DioExceptionType.cancel) {
          return;
        }
        _logger.warning('Download from mirror failed',
            tag: 'DownloadManager', error: e);
        lastErrorRetryable = _isTransientMirrorError(e);
      }

      if (!downloadSuccessful) {
        final canRetrySameMirror =
            lastErrorRetryable && attempt < maxAttemptsPerMirror - 1;

        if (canRetrySameMirror) {
          attempt++;
          final wait = backoffFor(attempt);
          _logger.info('Transient mirror error, retrying in ${wait.inSeconds}s',
              tag: 'DownloadManager',
              metadata: {'mirror': currentMirror, 'attempt': attempt + 1});
          await Future.delayed(wait);
          continue; // same mirror again; resume keeps partial bytes
        }

        attempt = 0;
        mirrorIndex++;
        if (mirrorIndex < sortedMirrors.length) {
          await Future.delayed(const Duration(seconds: 1));
        }
      }
    }

    if (downloadSuccessful) {
      await _finalizeDownload(
        taskId,
        filePath,
        fileName,
        detectedFormat: detectedFormat,
      );
      return;
    }

    // Every mirror failed. For expiring direct links, ask the book page
    // for a fresh signed URL and run the loop again before giving up.
    task = _activeDownloads[taskId];
    if (task != null &&
        task.status != DownloadStatus.paused &&
        task.status != DownloadStatus.cancelled &&
        task.linkRefresher != null &&
        refreshRound < maxLinkRefreshes) {
      _logger.info(
          'All mirrors failed, refreshing link (round ${refreshRound + 1})',
          tag: 'DownloadManager',
          metadata: {'book': task.title});
      String? freshUrl;
      try {
        freshUrl = await task.linkRefresher!(task.link);
      } catch (e) {
        _logger.warning('Link refresh threw', tag: 'DownloadManager', error: e);
      }
      if (_activeDownloads[taskId]?.status == DownloadStatus.paused ||
          _activeDownloads[taskId]?.status == DownloadStatus.cancelled) {
        return;
      }
      if (freshUrl != null && freshUrl.isNotEmpty) {
        _activeDownloads[taskId] =
            _activeDownloads[taskId]!.copyWith(mirrorUrl: freshUrl);
        _notifyListeners();
        await _executeDownloadLoop(taskId, [freshUrl], filePath, fileName,
            refreshRound: refreshRound + 1);
        return;
      }
    }

    // If we are here, all mirrors failed
    task = _activeDownloads[taskId];
    // Only mark failed if we are not paused/cancelled
    if (task != null &&
        task.status != DownloadStatus.paused &&
        task.status != DownloadStatus.cancelled) {
      _handleDownloadFailure(taskId, 'All mirrors failed!');
    }
  }

  Future<({bool completed, String? detectedFormat})> _downloadFileWithResume({
    required String url,
    required String savePath,
    required String taskId,
    required CancelToken cancelToken,
  }) async {
    Dio dio = Dio();
    NetworkConfigService.instance.configureDio(dio);
    // Increase timeout for large files
    dio.options.connectTimeout = const Duration(seconds: 30);
    dio.options.receiveTimeout = const Duration(minutes: 60);

    try {
      // The storage directory can vanish (deleted folder, unmounted drive).
      await _ensureStorageDirectory();
      File file = File(savePath);
      int received = 0;
      if (await file.exists()) {
        received = await file.length();
      }

      Options options = Options(
        responseType: ResponseType.stream,
        headers: {
          'Connection': 'Keep-Alive',
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/75.0.3770.100 Safari/537.36',
        },
      );

      if (received > 0) {
        options.headers!['Range'] = 'bytes=$received-';
        _logger.info('Resuming download from byte $received',
            tag: 'DownloadManager');
      }

      Response response;
      try {
        response = await dio.get(
          url,
          options: options,
          cancelToken: cancelToken,
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 416) {
          _logger.warning(
              'Received 416 (Range Not Satisfiable). Assuming download is complete.',
              tag: 'DownloadManager');
          final fallbackFmt = inferFormatFromFilenameOrUrl(url);
          return (
            completed: true,
            detectedFormat: fallbackFmt.isEmpty ? null : fallbackFmt,
          ); // Proceed to verification
        }
        rethrow;
      }

      String? detectedFormat;
      for (final candidate in [
        inferFormatFromContentDisposition(
            response.headers.value('content-disposition')),
        inferFormatFromFilenameOrUrl(response.realUri.toString()),
        inferFormatFromFilenameOrUrl(url),
        inferFormatFromMimeType(response.headers.value('content-type')),
      ]) {
        if (candidate.isNotEmpty) {
          detectedFormat = candidate;
          break;
        }
      }

      int contentLength = 0;
      if (response.headers.value('content-length') != null) {
        contentLength = int.parse(response.headers.value('content-length')!);
      }

      int total = received + contentLength;

      // If server ignores range request (returns 200 instead of 206), we must reset received
      if (received > 0 && response.statusCode == 200) {
        _logger.info('Server does not support range, starting from scratch',
            tag: 'DownloadManager');
        received = 0;
        total = contentLength;
        await file.writeAsBytes([]); // Truncate
      }

      IOSink sink = file.openWrite(mode: FileMode.append);

      // Await the sink's own error stream too: a failing disk write would
      // otherwise surface as an unhandled zone error and leave the task
      // stuck at its last progress value.
      final sinkDone = sink.done;

      // Notification throttling: Android's notification channel chokes if
      // an update lands per network chunk. Track the last percentage the
      // channel saw and only repost when it moved by a whole step.
      int lastNotifiedPercent =
          (received / (total > 0 ? total : 1) * 100).clamp(0, 99).toInt();
      await response.data.stream.listen(
        (data) {
          sink.add(data);
          received += data.length as int;

          double progress = total > 0 ? received / total : 0;
          _updateTaskProgress(taskId, progress, received, total);

          final percent = (progress * 100).clamp(0, 99).toInt();
          if (shouldNotifyProgress(lastNotifiedPercent, percent)) {
            lastNotifiedPercent = percent;
            _notificationService.showDownloadNotification(
              id: taskId.hashCode,
              title: _activeDownloads[taskId]?.title ?? 'Downloading',
              body: 'Downloading... $percent%',
              progress: percent,
            );
          }
        },
        onDone: () async {
          // Sink will be closed in finally or subsequent logic
        },
        cancelOnError: true,
      ).asFuture();

      await sink.flush();
      await sink.close();
      // A write error (disk full, deleted directory) lands here.
      await sinkDone;

      // A stream that ends without the promised bytes is a failed transfer
      // (connection cut mid-body), not a completed file.
      if (total > 0 && received < total) {
        throw DioException.connectionError(
            requestOptions: RequestOptions(path: url),
            reason: 'Incomplete body: got $received of $total bytes');
      }

      return (completed: true, detectedFormat: detectedFormat);
    } catch (e) {
      if (e is DioException && e.type == DioExceptionType.cancel) {
        rethrow;
      }
      // Surface the error so _executeDownloadLoop can classify it (retryable
      // mirror errors get a backoff retry) instead of silently reporting
      // failure for a half-finished stream.
      _logger.error('Download stream error', tag: 'DownloadManager', error: e);
      rethrow;
    } finally {
      dio.close();
    }
  }

  Future<void> _handleDownloadFailure(String taskId, String message) async {
    _updateTaskStatus(taskId, DownloadStatus.failed, errorMessage: message);
    await _notificationService.showDownloadNotification(
      id: taskId.hashCode,
      title: _activeDownloads[taskId]?.title ?? 'Download',
      body: 'Failed: $message',
      progress: -1,
    );
    await Future.delayed(_notificationClearDelay);
    await _notificationService.cancelNotification(taskId.hashCode);
  }

  Future<void> _finalizeDownload(
    String taskId,
    String filePath,
    String fileName, {
    String? detectedFormat,
  }) async {
    DownloadTask? task = _activeDownloads[taskId];
    if (task == null) return;

    _updateTaskStatus(task.id, DownloadStatus.verifying);
    await _notificationService.showDownloadNotification(
      id: task.id.hashCode,
      title: task.title,
      body: 'Verifying file...',
      progress: 100,
    );

    var effectiveFormat = normalizeBookFormat(task.format);
    if (effectiveFormat.isEmpty) {
      effectiveFormat = normalizeBookFormat(detectedFormat);
    }
    if (effectiveFormat.isEmpty) {
      effectiveFormat = await sniffFormatFromFile(filePath);
    }

    var activeFilePath = filePath;
    var activeFileName = fileName;

    // Auto-extract `.txt` from novel `.zip` archives (e.g. ixdzs8.com) so
    // external e-book readers can open them directly without manual unzipping.
    if (effectiveFormat == 'zip' ||
        effectiveFormat == 'txt' ||
        activeFilePath.toLowerCase().endsWith('.zip')) {
      if (await ZipTxtExtractor.isZipFile(activeFilePath)) {
        try {
          final extractedPath =
              await ZipTxtExtractor.extractPrimaryTxt(activeFilePath);
          if (extractedPath != null) {
            activeFilePath = extractedPath;
            activeFileName =
                extractedPath.split(Platform.pathSeparator).last;
            effectiveFormat = 'txt';
            _logger.info('Extracted TXT from downloaded ZIP archive',
                tag: 'DownloadManager',
                metadata: {'extracted': activeFileName});
          }
        } catch (e) {
          _logger.warning('Failed to extract TXT from ZIP archive, keeping raw file',
              tag: 'DownloadManager', error: e);
        }
      }
    }

    final effectiveFileName = generateBookFileName(
      title: task.title,
      author: task.author,
      info: task.info,
      format: effectiveFormat,
      md5: task.md5,
    );

    final storedDir =
        (await _database.getPreference('bookStorageDirectory'))?.toString() ??
            '';

    if (!storedDir.startsWith('content://') &&
        effectiveFileName != activeFileName) {
      final parentDir = File(activeFilePath).parent.path;
      final targetPath =
          '$parentDir${Platform.pathSeparator}$effectiveFileName';
      try {
        final renamed = await File(activeFilePath).rename(targetPath);
        activeFilePath = renamed.path;
        activeFileName = effectiveFileName;
      } catch (e) {
        _logger.warning('Failed to rename file with detected extension',
            tag: 'DownloadManager',
            metadata: {
              'from': activeFilePath,
              'to': targetPath,
              'error': '$e'
            });
      }
    }

    bool checkSumValid;
    try {
      checkSumValid = await _verifyFileCheckSum(
        md5Hash: task.md5,
        filePath: activeFilePath,
      );
    } catch (e, st) {
      _logger.error('Checksum verification failed',
          tag: 'DownloadManager', error: e, stackTrace: st);
      checkSumValid = false;
    }

    var savedFileRef = activeFileName;
    if (storedDir.startsWith('content://')) {
      final safDocUri = await AndroidPlatformBridge.copyFileToSaf(
        treeUri: storedDir,
        fileName: effectiveFileName,
        mimeType: mimeTypeForFormat(effectiveFormat),
        sourcePath: activeFilePath,
      );
      if (safDocUri == null || safDocUri.isEmpty) {
        await _handleDownloadFailure(
            task.id, 'Failed to save file to selected storage folder');
        return;
      }
      savedFileRef = safDocUri;
      try {
        await File(activeFilePath).delete();
      } catch (_) {
        // Best-effort staging cleanup.
      }
    }

    try {
      await _database.insert(MyBook(
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
        id: task.md5,
        title: task.title,
        author: task.author,
        thumbnail: task.thumbnail,
        link: task.link,
        publisher: task.publisher,
        info: task.info,
        format: effectiveFormat,
        description: task.description,
        fileName: savedFileRef,
      ));
      notifyLibraryChanged();
      unawaited(exportLibraryHistoryManifest());
    } catch (e, st) {
      // A database failure must never strand the task in 'verifying'.
      _logger.error('Failed to save book to library',
          tag: 'DownloadManager', error: e, stackTrace: st);
      await _handleDownloadFailure(task.id, 'Could not save to library: $e');
      return;
    }

    _updateTaskStatus(task.id, DownloadStatus.completed);
    unawaited(_persistPendingQueue());

    await _notificationService.showDownloadNotification(
      id: task.id.hashCode,
      title: task.title,
      body: checkSumValid
          ? 'Download completed!'
          : 'Download completed (checksum failed)',
      progress: -1,
    );

    await Future.delayed(_notificationClearDelay);
    await _notificationService.cancelNotification(task.id.hashCode);

    await Future.delayed(_taskRemovalDelay);
    removeDownload(task.id);
  }

  void _updateTaskStatus(String taskId, DownloadStatus status,
      {String? errorMessage}) {
    if (_activeDownloads.containsKey(taskId)) {
      if (status != DownloadStatus.downloading) {
        _lastUiProgressEmitAt.remove(taskId);
        _lastUiProgressPercent.remove(taskId);
      }
      _activeDownloads[taskId] = _activeDownloads[taskId]!.copyWith(
        status: status,
        errorMessage: errorMessage,
      );
      _notifyListeners();
    }
  }

  void _updateTaskProgress(
      String taskId, double progress, int downloaded, int total) {
    if (!_activeDownloads.containsKey(taskId)) return;
    _activeDownloads[taskId] = _activeDownloads[taskId]!.copyWith(
      progress: progress,
      downloadedBytes: downloaded,
      totalBytes: total,
    );
    if (!einkThrottleEnabled) {
      _notifyListeners();
      return;
    }

    final percent = (progress * 100).clamp(0, 100).round();
    final lastPercent = _lastUiProgressPercent[taskId];
    final lastEmitAt = _lastUiProgressEmitAt[taskId];
    final now = _clock();
    final intervalElapsed = lastEmitAt == null ||
        now.difference(lastEmitAt) >= einkProgressInterval;
    final changed = lastPercent == null || percent != lastPercent;
    if (changed && (intervalElapsed || percent >= 100)) {
      _lastUiProgressPercent[taskId] = percent;
      _lastUiProgressEmitAt[taskId] = now;
      _notifyListeners();
    }
  }

  /// Runs a chaptered book download in the background inside [DownloadManager]
  /// so progress appears in both Download History and BookInfoPage (even after
  /// leaving and re-entering the detail screen) and supports cancellation.
  Future<bool> startChapterDownload({
    required DownloadTask task,
    required ChapterExportFormat format,
    bool convertToSimplified = false,
    required Future<
            ({
              List<ChapterRef> toc,
              Future<String> Function(ChapterRef) fetcher,
            })>
        Function()
        resolveSource,
  }) async {
    final alreadyRunning = _activeDownloads.values.any((existing) =>
        existing.md5 == task.md5 &&
        existing.status != DownloadStatus.completed &&
        existing.status != DownloadStatus.failed &&
        existing.status != DownloadStatus.cancelled);
    if (alreadyRunning) return false;

    task.status = DownloadStatus.downloading;
    task.progress = 0.0;
    task.statusLabel = '正在解析目录…';
    task.cancelToken = CancelToken();
    _chapterTaskOptions[task.id] = (
      format: format,
      convertToSimplified: convertToSimplified,
    );
    _activeDownloads[task.id] = task;
    _notifyListeners();
    unawaited(_persistPendingQueue());

    unawaited(_runChapterDownload(
      task,
      format,
      convertToSimplified,
      resolveSource,
    ));
    return true;
  }

  Future<({Uint8List bytes, String mediaType})?> _fetchCoverBytes(
    String? url,
  ) async {
    if (url == null || !url.startsWith('http')) return null;
    try {
      final client = createDioWithLogging(
        options: BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 10),
          responseType: ResponseType.bytes,
        ),
      );
      final resp = await client.get<List<int>>(
        url,
        options: Options(validateStatus: (_) => true),
      );
      if (resp.statusCode == 200 && resp.data != null && resp.data!.isNotEmpty) {
        final ct = resp.headers.value('content-type') ?? 'image/jpeg';
        return (
          bytes: Uint8List.fromList(resp.data!),
          mediaType: ct.split(';').first.trim(),
        );
      }
    } catch (_) {}
    return null;
  }

  Future<void> _runChapterDownload(
    DownloadTask task,
    ChapterExportFormat format,
    bool convertToSimplified,
    Future<
            ({
              List<ChapterRef> toc,
              Future<String> Function(ChapterRef) fetcher,
            })>
        Function()
        resolveSource,
  ) async {
    bool isCancelled() =>
        task.cancelToken?.isCancelled == true ||
        !_activeDownloads.containsKey(task.id);

    try {
      final resolved = await resolveSource();
      if (isCancelled()) return;
      final toc = resolved.toc;
      if (toc.isEmpty) {
        throw Exception('未解析到可下载章节目录');
      }

      final ext = format == ChapterExportFormat.epub ? 'epub' : 'txt';
      final fileName = generateBookFileName(
        title: task.title,
        author: task.author,
        md5: task.md5,
        format: ext,
      );
      final rawDir = await _database
          .getPreference('bookStorageDirectory')
          .catchError((_) => null);
      final storageDir = rawDir is String ? rawDir.trim() : '';
      final isSaf = storageDir.startsWith('content://');
      final tmp = await getTemporaryDirectory();
      final String targetPath;
      if (isSaf || storageDir.isEmpty) {
        targetPath = '${tmp.path}/$fileName';
      } else {
        targetPath = '$storageDir/$fileName';
      }

      final cover = format == ChapterExportFormat.epub
          ? await _fetchCoverBytes(task.thumbnail)
          : null;
      final safeKey = task.md5.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      Directory cacheBaseDir;
      try {
        cacheBaseDir = await getApplicationSupportDirectory();
      } catch (_) {
        cacheBaseDir = tmp;
      }
      final cacheDir = '${cacheBaseDir.path}/bf_chapter_cache/$safeKey';

      final downloader = ChapterBookDownloader(
        maxConcurrency: 4,
        maxRetries: 3,
        minDelay: const Duration(milliseconds: 120),
        maxDelay: const Duration(milliseconds: 280),
        retryBaseDelay: const Duration(milliseconds: 1200),
      );
      final writtenFile = await downloader.downloadAndExport(
        metadata: ChapterBookMetadata(
          title: task.title,
          author: task.author ?? 'Unknown',
          description: task.description ?? '',
          publisher: task.publisher ?? 'BookFinder',
          coverBytes: cover?.bytes,
          coverMediaType: cover?.mediaType ?? 'image/jpeg',
        ),
        toc: toc,
        fetchChapterText: resolved.fetcher,
        outputPath: targetPath,
        format: format,
        convertToSimplified: convertToSimplified,
        cacheDir: cacheDir,
        onProgress: (p) {
          if (isCancelled()) return;
          task.progress = p.fraction;
          task.statusLabel = p.restoringCache
              ? '正在读取本地进度（${p.completed}/${p.total} 章）…'
              : '第 ${p.completed}/${p.total} 章 · ${p.currentTitle}';
          _notifyListeners();
          _notificationService.showDownloadNotification(
            id: task.id.hashCode,
            title: task.title,
            body: p.restoringCache
                ? '正在读取本地进度（${p.completed}/${p.total} 章）…'
                : '第 ${p.completed}/${p.total} 章',
            progress: (p.fraction * 100).round().clamp(0, 99),
          );
        },
        isCancelled: isCancelled,
      );

      if (isCancelled()) return;

      task.statusLabel = '正在写入存储目录…';
      _notifyListeners();

      String storedFileName = fileName;
      if (isSaf) {
        final safUri = await AndroidPlatformBridge.copyFileToSaf(
          treeUri: storageDir,
          fileName: fileName,
          mimeType: mimeTypeForFormat(ext),
          sourcePath: writtenFile.path,
        );
        if (safUri == null || safUri.isEmpty) {
          throw Exception('写入所选存储目录失败');
        }
        storedFileName = safUri;
        try {
          await writtenFile.delete();
        } catch (_) {}
      } else if (storageDir.isEmpty) {
        final appDir = await getApplicationDocumentsDirectory();
        final dest = File('${appDir.path}/$fileName');
        await writtenFile.copy(dest.path);
        await _database.savePreference('bookStorageDirectory', appDir.path);
      }

      final lastTitle = toc.last.title;
      final progressInfo = '已下载至：$lastTitle（共 ${toc.length} 章）';
      final baseInfo = (task.info ?? '').trim();
      final mergedInfo =
          baseInfo.isEmpty ? progressInfo : '$baseInfo · $progressInfo';
      await _database.insert(MyBook(
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
        id: task.md5,
        title: task.title,
        author: task.author ?? 'Unknown',
        thumbnail: task.thumbnail ?? '',
        link: task.link,
        publisher: task.publisher ?? '',
        info: mergedInfo,
        description: task.description ?? '',
        format: ext,
        fileName: storedFileName,
      ));
      await _database.savePreference(
        'chapter_sync_${task.md5}',
        jsonEncode({
          'chapterCount': toc.length,
          'lastChapterTitle': lastTitle,
          'format': ext,
          'mirror': task.mirrorUrl ?? '',
          'updatedAt': DateTime.now().toIso8601String(),
        }),
      );
      notifyLibraryChanged();
      unawaited(exportLibraryHistoryManifest());

      task.status = DownloadStatus.completed;
      task.progress = 1.0;
      task.statusLabel = '已完成（共 ${toc.length} 章）';
      _chapterTaskOptions.remove(task.id);
      _notifyListeners();
      unawaited(_persistPendingQueue());
      _notificationService.showDownloadNotification(
        id: task.id.hashCode,
        title: task.title,
        body: '已完成（共 ${toc.length} 章）',
        progress: 100,
      );
      Future.delayed(_totalCompletionTime, () {
        if (_activeDownloads[task.id]?.status == DownloadStatus.completed) {
          removeDownload(task.id);
        }
      });
    } catch (e) {
      if (isCancelled()) return;
      _logger.error('Chapter download failed', tag: 'DownloadManager', error: e);
      task.status = DownloadStatus.failed;
      task.errorMessage = '$e';
      _notifyListeners();
      _notificationService.showDownloadNotification(
        id: task.id.hashCode,
        title: task.title,
        body: '下载失败：$e',
        progress: -1,
      );
    }
  }

  void cancelDownload(String taskId) {
    if (_activeDownloads.containsKey(taskId)) {
      _activeDownloads[taskId]?.cancelToken?.cancel();
      removeDownload(taskId);
    }
  }

  void removeDownload(String taskId) {
    _lastUiProgressEmitAt.remove(taskId);
    _lastUiProgressPercent.remove(taskId);
    _chapterTaskOptions.remove(taskId);
    _notificationService.cancelNotification(taskId.hashCode);
    _activeDownloads.remove(taskId);
    _notifyListeners();
    unawaited(_persistPendingQueue());
  }

  void _notifyListeners() {
    if (!_downloadsController.isClosed) {
      _downloadsController.add({
        for (final entry in _activeDownloads.entries)
          entry.key: entry.value.copyWith(),
      });
    }
  }

  void dispose() {
    _downloadsController.close();
  }
}
