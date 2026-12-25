// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  bool _cancelChapterDownload = false;
  ChapterDownloadProgress? _chapterProgress;

  Future<void> _downloadChapterBook(ChapterExportFormat format) async {
    if (_isChapterDownloading) return;
    setState(() {
      _isChapterDownloading = true;
      _cancelChapterDownload = false;
      _chapterProgress = null;
    });
    try {
      final dio = createDioWithLogging();
      final resp = await dio.get<String>(widget.data.link);
      final html = resp.data ?? '';
      final toc = WebNovelHtmlProvider.parseTocFromHtml(html, widget.data.link);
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
      final savePath = await getFilePath(fileName);
      final downloader = ChapterBookDownloader(maxConcurrency: 4, maxRetries: 2);
      await downloader.downloadAndExport(
        metadata: ChapterBookMetadata(
          title: widget.data.title,
          author: widget.data.author ?? 'Unknown',
          description: widget.data.description ?? '',
          publisher: widget.data.publisher ?? 'BookFinder',
        ),
        toc: toc,
        fetchChapterText: (ref) =>
            WebNovelHtmlProvider.fetchChapterText(ref.url, dio: dio),
        outputPath: savePath,
        format: format,
        onProgress: (p) {
          if (mounted) setState(() => _chapterProgress = p);
        },
        isCancelled: () => _cancelChapterDownload,
      );
      await MyLibraryDb.instance.insert(MyBook(
        id: widget.data.md5,
        title: widget.data.title,
        author: widget.data.author ?? 'Unknown',
        thumbnail: widget.data.thumbnail ?? '',
        link: widget.data.link,
        publisher: widget.data.publisher ?? '',
        info: widget.data.info ?? '',
        description: widget.data.description ?? '',
        format: ext,
        fileName: fileName,
      ));
      if (!mounted) return;
      ref.invalidate(checkIdExists(widget.data.md5));
      ref.invalidate(getBookByIdProvider(widget.data.md5));
      ref.invalidate(myLibraryProvider);
      ref.invalidate(libraryBooksProvider);
      showSnackBar(
        context: context,
        message: '已合并 ${toc.length} 章并保存为 ${ext.toUpperCase()}',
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
          return FileOpenAndDeleteButtons(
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
          );
        } else if ((widget.data.mirror ?? '').startsWith('chapter://webnovel/')) {
          if (_isChapterDownloading) {
            final p = _chapterProgress;
            final label = p != null
                ? '正在抓取章节 ${p.completed}/${p.total}…'
                : '正在解析目录…';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LinearProgressIndicator(value: p?.fraction),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text(label)),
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
        } else if ((widget.data.mirror ?? '').startsWith('chapter://')) {
          return SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: () async {
                final opened =
                    await AndroidPlatformBridge.openUrl(widget.data.link);
                if (!opened && context.mounted) {
                  showSnackBar(context: context, message: '无法打开源站链接');
                }
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('打开源站查看章节'),
            ),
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
