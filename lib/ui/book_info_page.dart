// Dart imports:
import 'dart:convert';
import 'dart:io';

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

// Project imports:
import 'package:openlib/bookfinder/account/refusal_action_sheet.dart';
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/core/book_models.dart';
import 'package:openlib/services/book_detail_routing.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/download_target.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/platform_utils.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/state/state.dart'
    show
        activeDownloadsProvider,
        bookInfoProvider,
        checkIdExists,
        downloadManagerProvider,
        einkModeProvider,
        getBookByIdProvider,
        libraryBooksProvider,
        myLibraryProvider,
        reduceAnimationsProvider,
        showManualDownloadButtonProvider,
        zlibQuotaProvider;
import 'package:openlib/ui/components/book_info_widget.dart';
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/components/file_buttons_widget.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';
import 'package:openlib/ui/webview_page.dart';

class BookInfoPage extends ConsumerWidget {
  const BookInfoPage({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookInfo = ref.watch(bookInfoProvider(url));
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: [
          bookInfo.maybeWhen(
            data: (data) {
              final siteUrl = openInSiteUrl(link: data.link);
              if (siteUrl == null) return const SizedBox.shrink();
              final l10n = AppLocalizations.of(context);
              return TextButton.icon(
                key: const Key('copy-book-link-button'),
                icon: Icon(
                  Icons.link_rounded,
                  size: 18,
                  color: einkMode ? Colors.black : scheme.primary,
                ),
                label: Text(l10n.copyLink),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: siteUrl));
                  if (context.mounted) {
                    showSnackBar(
                      context: context,
                      message: l10n.copiedBookLink,
                    );
                  }
                },
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: bookInfo.when(
        skipLoadingOnRefresh: false,
        data: (data) {
          return BookInfoWidget(
              data: data, child: ActionButtonWidget(data: data));
        },
        error: (err, _) {
          return CustomErrorWidget(
            error: err,
            stackTrace: StackTrace.empty,
            onRefresh: () {
              ref.invalidate(bookInfoProvider(url));
            },
          );
        },
        loading: () {
          return Center(
            child: (einkMode || reduceAnimations)
                ? Text(
                    AppLocalizations.of(context).loading,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: einkMode ? Colors.black : null,
                    ),
                  )
                : SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      color: scheme.primary,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class ActionButtonWidget extends ConsumerStatefulWidget {
  const ActionButtonWidget({super.key, required this.data});
  final BookInfoData data;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _ActionButtonWidgetState();
}

class _ActionButtonWidgetState extends ConsumerState<ActionButtonWidget> {
  bool _isStartingDownload = false;
  bool _isChapterDownloading = false;
  bool _isCheckingUpdate = false;
  bool _cancelChapterDownload = false;
  ChapterDownloadProgress? _chapterProgress;
  String? _updateNotice;

  Future<({List<ChapterRef> toc, Future<String> Function(ChapterRef) fetcher})>
      _resolveChapterSource() async {
    final mirror = widget.data.mirror ?? '';
    final dio = createDioWithLogging();
    if (mirror.startsWith('chapter://copymanga/')) {
      final provider = CopyMangaNovelProvider();
      final toc = await provider.fetchVolumes(widget.data.link);
      return (toc: toc, fetcher: (ref) => provider.fetchVolumeText(ref.url));
    }
    if (mirror.startsWith('chapter://sfacg/')) {
      final provider = SfacgProvider();
      final toc = await provider.fetchToc(widget.data.link);
      return (toc: toc, fetcher: (ref) => provider.fetchChapterText(ref.url));
    }
    final resp = await dio.get<String>(widget.data.link);
    final toc =
        WebNovelHtmlProvider.parseTocFromHtml(resp.data ?? '', widget.data.link);
    return (
      toc: toc,
      fetcher: (ref) => WebNovelHtmlProvider.fetchChapterText(ref.url, dio: dio),
    );
  }

  Future<void> _checkChapterUpdates() async {
    if (_isCheckingUpdate) return;
    setState(() {
      _isCheckingUpdate = true;
      _updateNotice = null;
    });
    try {
      final resolved = await _resolveChapterSource();
      final latestCount = resolved.toc.length;
      final latestTitle =
          resolved.toc.isNotEmpty ? resolved.toc.last.title : '';
      final savedRaw = await MyLibraryDb.instance
          .getPreference('chapter_sync_${widget.data.md5}');
      int prevCount = 0;
      String prevTitle = '';
      if (savedRaw is String && savedRaw.isNotEmpty) {
        final map = jsonDecode(savedRaw);
        if (map is Map) {
          prevCount = (map['chapterCount'] as num?)?.toInt() ?? 0;
          prevTitle = map['lastChapterTitle']?.toString() ?? '';
        }
      }
      if (!mounted) return;
      if (latestCount > prevCount) {
        final diff = latestCount - prevCount;
        setState(() {
          _updateNotice = '发现 $diff 个新章节（最新：$latestTitle）';
        });
      } else {
        setState(() {
          _updateNotice = prevTitle.isNotEmpty
              ? '已是最新（已下载至：$prevTitle）'
              : '已是最新（共 $latestCount 章）';
        });
      }
    } catch (e) {
      if (mounted) {
        showSnackBar(context: context, message: '检测更新失败：$e');
      }
    } finally {
      if (mounted) setState(() => _isCheckingUpdate = false);
    }
  }

  Future<void> _downloadChapterBook(ChapterExportFormat format) async {
    if (_isChapterDownloading) return;
    setState(() {
      _isChapterDownloading = true;
      _cancelChapterDownload = false;
      _chapterProgress = null;
      _updateNotice = null;
    });
    try {
      final resolved = await _resolveChapterSource();
      final toc = resolved.toc;
      if (toc.isEmpty) {
        if (mounted) {
          showSnackBar(context: context, message: '未解析到可下载章节目录');
        }
        return;
      }
      final ext = format == ChapterExportFormat.epub ? 'epub' : 'txt';
      final fileName = generateBookFileName(
        title: widget.data.title,
        author: widget.data.author,
        md5: widget.data.md5,
        format: ext,
      );
      final rawDir = await MyLibraryDb.instance
          .getPreference('bookStorageDirectory')
          .catchError((_) => null);
      final storageDir = rawDir is String ? rawDir.trim() : '';
      final isSaf = storageDir.startsWith('content://');
      final String targetPath;
      if (isSaf || storageDir.isEmpty) {
        final tmp = await getTemporaryDirectory();
        targetPath = '${tmp.path}/$fileName';
      } else {
        targetPath = '$storageDir/$fileName';
      }

      final downloader = ChapterBookDownloader(maxConcurrency: 4, maxRetries: 2);
      final writtenFile = await downloader.downloadAndExport(
        metadata: ChapterBookMetadata(
          title: widget.data.title,
          author: widget.data.author ?? 'Unknown',
          description: widget.data.description ?? '',
          publisher: widget.data.publisher ?? 'BookFinder',
        ),
        toc: toc,
        fetchChapterText: resolved.fetcher,
        outputPath: targetPath,
        format: format,
        onProgress: (p) {
          if (mounted) setState(() => _chapterProgress = p);
        },
        isCancelled: () => _cancelChapterDownload,
      );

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
        await MyLibraryDb.instance
            .savePreference('bookStorageDirectory', appDir.path);
      }

      final lastTitle = toc.last.title;
      final progressInfo = '已下载至：$lastTitle（共 ${toc.length} 章）';
      final baseInfo = (widget.data.info ?? '').trim();
      final mergedInfo =
          baseInfo.isEmpty ? progressInfo : '$baseInfo · $progressInfo';
      await MyLibraryDb.instance.insert(MyBook(
        id: widget.data.md5,
        title: widget.data.title,
        author: widget.data.author ?? 'Unknown',
        thumbnail: widget.data.thumbnail ?? '',
        link: widget.data.link,
        publisher: widget.data.publisher ?? '',
        info: mergedInfo,
        description: widget.data.description ?? '',
        format: ext,
        fileName: storedFileName,
      ));
      await MyLibraryDb.instance.savePreference(
        'chapter_sync_${widget.data.md5}',
        jsonEncode({
          'chapterCount': toc.length,
          'lastChapterTitle': lastTitle,
          'format': ext,
          'updatedAt': DateTime.now().toIso8601String(),
        }),
      );
      if (!mounted) return;
      ref.invalidate(checkIdExists(widget.data.md5));
      ref.invalidate(getBookByIdProvider(widget.data.md5));
      ref.invalidate(myLibraryProvider);
      ref.invalidate(libraryBooksProvider);
      showSnackBar(
        context: context,
        message: '已合并 ${toc.length} 章（至 $lastTitle）并保存为 ${ext.toUpperCase()}',
      );
    } catch (e) {
      if (mounted) {
        showSnackBar(context: context, message: '分章下载失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isChapterDownloading = false;
          _chapterProgress = null;
        });
      }
    }
  }

  DownloadTask? _findActiveTask(Map<String, DownloadTask>? downloads) {
    if (downloads == null) return null;
    for (final task in downloads.values) {
      if (task.md5 == widget.data.md5 &&
          task.status != DownloadStatus.completed &&
          task.status != DownloadStatus.failed &&
          task.status != DownloadStatus.cancelled) {
        return task;
      }
    }
    return null;
  }

  Future<void> _startDownload(List<String> mirrors) async {
    final l10n = AppLocalizations.of(context);
    final downloadManager = ref.read(downloadManagerProvider);
    final task = DownloadTask(
      id: '${widget.data.md5}_${DateTime.now().millisecondsSinceEpoch}',
      md5: widget.data.md5,
      title: widget.data.title,
      author: widget.data.author,
      thumbnail: widget.data.thumbnail,
      publisher: widget.data.publisher,
      info: widget.data.info,
      format: widget.data.format ?? '',
      description: widget.data.description,
      link: widget.data.link,
      mirrors: mirrors,
    );

    final started = await downloadManager.addDownload(task);

    if (!mounted) return;
    showSnackBar(
      context: context,
      message: started
          ? l10n.downloadStartedBackground
          : l10n.downloadAlreadyInProgress,
    );
    if (started) {
      ref.invalidate(myLibraryProvider);
      ref.invalidate(libraryBooksProvider);
    }
  }

  Future<void> _handlePrimaryDownload() async {
    final l10n = AppLocalizations.of(context);
    final activeDownloads = ref.read(activeDownloadsProvider).valueOrNull;
    if (_isStartingDownload || _findActiveTask(activeDownloads) != null) {
      showSnackBar(context: context, message: l10n.downloadAlreadyInProgress);
      return;
    }

    setState(() => _isStartingDownload = true);
    showSnackBar(context: context, message: l10n.downloadPreparing);

    try {
      String? downloadUrl = widget.data.mirror;
      bool isFastDownload = widget.data.isFastDownload;

      var isDirectLink = isDirectFileUrl(downloadUrl);
      if (isDirectLink) {
        isFastDownload = true;
      }

      final isZlib = downloadUrl != null && downloadUrl.contains('/dl/');
      String? zlibRefusal;
      ZlibraryRefusalKind? zlibRefusalKind;
      if (isZlib && !isDirectLink) {
        try {
          final resolved =
              await ZlibraryProvider().resolveBookDownload(widget.data.link);
          if (resolved.url != null) {
            downloadUrl = resolved.url;
            isDirectLink = true;
            isFastDownload = true;
          } else {
            zlibRefusal = resolved.refusal;
            zlibRefusalKind = resolved.kind;
          }
        } catch (e) {
          // Fall through
        }
      }

      final isWelib = isWelibUrl(downloadUrl);
      final welibPageUrl = isWelib ? downloadUrl : null;
      String? welibRefusal;
      if (welibPageUrl != null && !isDirectLink) {
        try {
          final resolved =
              await WelibProvider().resolveDownload(welibPageUrl);
          if (resolved.url != null) {
            downloadUrl = resolved.url;
            isDirectLink = true;
            isFastDownload = true;
          } else {
            welibRefusal = resolved.refusal ??
                'WeLib did not offer a download link for this book.';
          }
        } catch (e) {
          welibRefusal = 'Could not read the WeLib download page.';
        }
      }

      final target = chooseDownloadTarget(
        url: downloadUrl,
        fast: isDirectLink,
        refusal: zlibRefusal ?? welibRefusal,
      );
      downloadUrl = target.url;

      if (target.hasUrl) {
        final effectiveUrl = downloadUrl!;
        if (PlatformUtils.isLinux && !isFastDownload) {
          if (!mounted) return;
          final List<String>? mirrors = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (BuildContext context) => Webview(url: effectiveUrl),
            ),
          );

          if (mirrors != null && mirrors.isNotEmpty && mounted) {
            final downloadManager = ref.read(downloadManagerProvider);
            final task = DownloadTask(
              id: '${widget.data.md5}_${DateTime.now().millisecondsSinceEpoch}',
              md5: widget.data.md5,
              title: widget.data.title,
              author: widget.data.author,
              thumbnail: widget.data.thumbnail,
              publisher: widget.data.publisher,
              info: widget.data.info,
              format: widget.data.format ?? '',
              description: widget.data.description,
              link: widget.data.link,
              mirrors: mirrors,
            );

            final started = await downloadManager.addDownload(task);
            if (isZlib && started) {
              ref
                  .read(zlibQuotaProvider.notifier)
                  .refresh()
                  .catchError((_) => null);
            }

            if (mounted) {
              final message = !started
                  ? l10n.downloadAlreadyInProgress
                  : (isFastDownload
                      ? l10n.fastDownloadStartedBackground
                      : l10n.downloadStartedBackground);
              showSnackBar(context: context, message: message);
              if (started) {
                ref.invalidate(myLibraryProvider);
                ref.invalidate(libraryBooksProvider);
              }
            }
          }
        } else {
          final downloadManager = ref.read(downloadManagerProvider);
          final task = DownloadTask(
            id: '${widget.data.md5}_${DateTime.now().millisecondsSinceEpoch}',
            md5: widget.data.md5,
            title: widget.data.title,
            author: widget.data.author,
            thumbnail: widget.data.thumbnail,
            publisher: widget.data.publisher,
            info: widget.data.info,
            format: widget.data.format ?? '',
            description: widget.data.description,
            link: widget.data.link,
            mirrors: [],
            mirrorUrl: effectiveUrl,
            isDirectLink: isFastDownload,
            linkRefresher: isZlib
                ? (pageUrl) async =>
                    (await ZlibraryProvider().resolveBookDownload(pageUrl)).url
                : welibPageUrl != null
                    ? (_) async =>
                        (await WelibProvider().resolveDownload(welibPageUrl))
                            .url
                    : null,
          );

          final started = await downloadManager.addDownloadWithMirrorUrl(
            task,
            effectiveUrl,
          );
          if (isZlib && started) {
            ref
                .read(zlibQuotaProvider.notifier)
                .refresh()
                .catchError((_) => null);
          }

          if (mounted) {
            final message = !started
                ? l10n.downloadAlreadyInProgress
                : (isFastDownload
                    ? l10n.fastDownloadStartedBackground
                    : l10n.downloadStartedBackground);
            showSnackBar(context: context, message: message);
            if (started) {
              ref.invalidate(myLibraryProvider);
              ref.invalidate(libraryBooksProvider);
            }
          }
        }
      } else {
        if (mounted) {
          if (zlibRefusalKind != null) {
            await showRefusalActionSheet(
              context,
              kind: zlibRefusalKind,
              bookTitle: widget.data.title,
              rawMessage: target.refusal,
              einkMode: ref.read(einkModeProvider),
            );
          } else {
            showSnackBar(
                context: context, message: target.refusal ?? l10n.noMirrors);
          }
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isStartingDownload = false);
      }
    }
  }

  Future<void> _handleManualDownload() async {
    final l10n = AppLocalizations.of(context);
    final activeDownloads = ref.read(activeDownloadsProvider).valueOrNull;
    if (_isStartingDownload || _findActiveTask(activeDownloads) != null) {
      showSnackBar(context: context, message: l10n.downloadAlreadyInProgress);
      return;
    }

    final mirror = widget.data.mirror;
    if (mirror == null || mirror.isEmpty) {
      showSnackBar(context: context, message: l10n.noMirrors);
      return;
    }

    setState(() => _isStartingDownload = true);
    try {
      if (isDirectFileUrl(mirror)) {
        await _startDownload([mirror]);
        return;
      }

      final List<String>? mirrors = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (BuildContext context) => Webview(url: mirror),
        ),
      );
      if (!mounted) return;

      if (mirrors != null && mirrors.isNotEmpty) {
        await _startDownload(mirrors);
      } else if (mirrors != null) {
        showSnackBar(context: context, message: l10n.downloadLinksFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _isStartingDownload = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isBookExist = ref.watch(checkIdExists(widget.data.md5));
    final bookData = ref.watch(getBookByIdProvider(widget.data.md5));
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final noMotion = einkMode || reduceAnimations;
    final activeDownloads = ref.watch(activeDownloadsProvider).valueOrNull;

    ref.listen<AsyncValue<Map<String, DownloadTask>>>(
      activeDownloadsProvider,
      (prev, next) {
        final nextMap = next.valueOrNull;
        if (nextMap == null) return;
        final prevMap = prev?.valueOrNull;
        for (final task in nextMap.values) {
          if (task.md5 == widget.data.md5 &&
              task.status == DownloadStatus.completed &&
              prevMap?[task.id]?.status != DownloadStatus.completed) {
            ref.invalidate(checkIdExists(widget.data.md5));
            ref.invalidate(getBookByIdProvider(widget.data.md5));
            ref.invalidate(myLibraryProvider);
            ref.invalidate(libraryBooksProvider);
            break;
          }
        }
      },
    );

    return isBookExist.when(
      data: (isExists) {
        if (isExists) {
          final fileName = bookData.whenOrNull(data: (book) => book?.fileName);
          final savedInfo = bookData.whenOrNull(data: (book) => book?.info) ?? '';
          final isChapterBook =
              (widget.data.mirror ?? '').startsWith('chapter://');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FileOpenAndDeleteButtons(
                id: widget.data.md5,
                format: widget.data.format ?? '',
                fileName: fileName,
                onDelete: () async {
                  await Future.delayed(const Duration(seconds: 1));
                  // ignore: unused_result
                  ref.refresh(checkIdExists(widget.data.md5));
                  // ignore: unused_result
                  ref.refresh(getBookByIdProvider(widget.data.md5));
                },
              ),
              if (isChapterBook) ...[
                if (savedInfo.contains('已下载至：'))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      savedInfo.substring(savedInfo.indexOf('已下载至：')),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('chapter-check-update-button'),
                        onPressed:
                            _isCheckingUpdate ? null : _checkChapterUpdates,
                        icon: _isCheckingUpdate
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.update_rounded, size: 18),
                        label: const Text('检测更新'),
                      ),
                    ),
                    if (_updateNotice != null &&
                        _updateNotice!.startsWith('发现')) ...[
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: _isChapterDownloading
                            ? null
                            : () => _downloadChapterBook(
                                (widget.data.format ?? '').toLowerCase() == 'txt'
                                    ? ChapterExportFormat.txt
                                    : ChapterExportFormat.epub,
                              ),
                        child: const Text('更新下载'),
                      ),
                    ],
                  ],
                ),
                if (_updateNotice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _updateNotice!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
              ],
            ],
          );
        } else if ((widget.data.mirror ?? '').startsWith('chapter://')) {
          if (_isChapterDownloading) {
            final p = _chapterProgress;
            final label = p != null
                ? '正在抓取 ${p.completed}/${p.total}（${p.currentTitle}）…'
                : '正在解析目录…';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(value: p?.fraction),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _cancelChapterDownload = true),
                      child: const Text('取消'),
                    ),
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    key: const Key('chapter-download-epub-button'),
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    onPressed: () =>
                        _downloadChapterBook(ChapterExportFormat.epub),
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text('合并下载 EPUB'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  key: const Key('chapter-download-txt-button'),
                  style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                  onPressed: () =>
                      _downloadChapterBook(ChapterExportFormat.txt),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('TXT'),
                ),
              ),
            ],
          );
        } else if (isYabookUrl(widget.data.link)) {
          return SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              key: const Key('yabook-open-web-button'),
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
              ),
              onPressed: () async {
                final opened =
                    await AndroidPlatformBridge.openUrl(widget.data.link);
                if (!opened && context.mounted) {
                  await Clipboard.setData(
                    ClipboardData(text: widget.data.link),
                  );
                  if (context.mounted) {
                    showSnackBar(
                      context: context,
                      message: l10n.copiedBookLink,
                    );
                  }
                }
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(
                l10n.openYabookWebDownload,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        } else {
          final showManualButton = ref.watch(showManualDownloadButtonProvider);
          final activeTask = _findActiveTask(activeDownloads);
          final isBusy = _isStartingDownload || activeTask != null;

          String buttonLabel;
          if (_isStartingDownload) {
            buttonLabel = l10n.downloadPreparingButton;
          } else if (activeTask != null) {
            if (activeTask.status == DownloadStatus.downloading &&
                activeTask.totalBytes > 0) {
              final pct = (activeTask.progress * 100).clamp(0, 100).round();
              buttonLabel = l10n.downloadInProgressPercent(pct);
            } else {
              buttonLabel =
                  LocalizedErrors.downloadStatus(l10n, activeTask.status);
            }
          } else {
            buttonLabel = l10n.addToMyLibrary;
          }

          final downloadIcon = (isBusy && !noMotion)
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: einkMode ? Colors.black : scheme.onPrimary,
                  ),
                )
              : const Icon(Icons.download_rounded, size: 18);

          if (showManualButton) {
            return Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      onPressed: isBusy ? null : _handleManualDownload,
                      child: Text(
                        l10n.manualDownload,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                      ),
                      onPressed: isBusy ? null : _handlePrimaryDownload,
                      icon: downloadIcon,
                      label: Text(
                        buttonLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          return SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
              ),
              onPressed: isBusy ? null : _handlePrimaryDownload,
              icon: downloadIcon,
              label: Text(
                buttonLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        }
      },
      error: (error, stackTrace) => Text(error.toString()),
      loading: () {
        if (noMotion) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(l10n.loading),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              color: scheme.primary,
              strokeCap: StrokeCap.round,
            ),
          ),
        );
      },
    );
  }
}
