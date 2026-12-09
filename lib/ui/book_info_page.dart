// Flutter imports:
import 'package:flutter/material.dart';
import 'package:openlib/l10n/app_localizations.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/account/refusal_action_sheet.dart';
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/services/annas_archieve.dart';
import 'package:openlib/services/download_target.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/platform_utils.dart';
import 'package:openlib/services/share_book.dart';
import 'package:openlib/ui/components/book_info_widget.dart';
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/components/file_buttons_widget.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';
import 'package:openlib/ui/webview_page.dart';
import 'package:openlib/state/state.dart'
    show
        activeDownloadsProvider,
        bookInfoProvider,
        checkIdExists,
        getBookByIdProvider,
        libraryBooksProvider,
        myLibraryProvider,
        showManualDownloadButtonProvider,
        downloadManagerProvider,
        donationKeyProvider,
        einkModeProvider,
        reduceAnimationsProvider,
        zlibQuotaProvider;

class BookInfoPage extends ConsumerWidget {
  const BookInfoPage({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookInfo = ref.watch(bookInfoProvider(url));
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          bookInfo.maybeWhen(data: (data) {
            return IconButton(
              icon: Icon(
                Icons.share_sharp,
                color: Theme.of(context).colorScheme.tertiary,
              ),
              iconSize: 19.0,
              onPressed: () async {
                final outcome = await shareBook(
                    data.title, data.link, data.thumbnail ?? '',
                    format: data.format);
                if (context.mounted && outcome == ShareOutcome.pathCopied) {
                  showSnackBar(
                      context: context,
                      message: AppLocalizations.of(context).copiedBookLink);
                }
              },
            );
          }, orElse: () {
            return const SizedBox.shrink();
          })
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
                    width: 25,
                    height: 25,
                    child: CircularProgressIndicator(
                      color: Theme.of(context).colorScheme.secondary,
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

  /// Starts a background download with [mirrors] and reports it. Shared by
  /// the manual WebView result and the direct-link shortcut.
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

      // Libgen serves its files directly (get.php -> CDN);
      // no mirror scraping or donation key applies.
      var isDirectLink = isDirectFileUrl(downloadUrl);
      if (isDirectLink) {
        isFastDownload = true;
      }

      // Z-Library /dl/ links sit behind a DiamWall
      // proof-of-work and a 302 to a signed CDN URL, and
      // some ids answer 204 forever; re-fetch the page for
      // the live ids and resolve the first working one.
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
          // Fall through to the slow AA-style flow, which
          // cannot work for zlib; the snackbar below fires.
        }
      }

      // WeLib's public-server page carries the partner
      // file link, but with the class on a <div> where the
      // Anna's Archive scraper looks for a <p>. That is
      // why the old path hung on "detecting the download
      // link"; resolve it with WeLib's own parser instead.
      final isWelib = isWelibUrl(downloadUrl);
      // The signed file URL expires within hours, so keep
      // the public-server page around: the download
      // manager re-resolves a fresh URL from it when the
      // stored one dies, exactly like z-lib's /dl/ hop.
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

      // Try to fetch fast download link if key is present and not already fast
      final donationKey = isDirectLink ? '' : ref.read(donationKeyProvider);
      var donationFastLink = false;
      if (donationKey.isNotEmpty && !isFastDownload) {
        try {
          final annasArchive = AnnasArchieve();
          final fastLink = await annasArchive.getFastDownloadUrl(
              widget.data.md5, donationKey);
          if (fastLink != null) {
            downloadUrl = fastLink;
            isFastDownload = true;
            donationFastLink = true;
          }
        } catch (e) {
          // Fallback to normal mirror
        }
      }

      // Every route has run. A mirror that stated why it
      // withheld the file ("daily limit reached", "sign in
      // required") only wins when nothing else produced a
      // link - starting a download against the refused /dl/
      // hop could only fail, hiding that message.
      final target = chooseDownloadTarget(
        url: downloadUrl,
        fast: isDirectLink || donationFastLink,
        refusal: zlibRefusal ?? welibRefusal,
      );
      downloadUrl = target.url;

      if (target.hasUrl) {
        final effectiveUrl = downloadUrl!;
        // On Linux, use WebView UI flow since headless webview is not supported
        // Unless it is a fast download (isDirectLink), which doesn't need scraping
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
              showSnackBar(
                context: context,
                message: message,
              );
              if (started) {
                ref.invalidate(myLibraryProvider);
                ref.invalidate(libraryBooksProvider);
              }
            }
          }
        } else {
          // Other platforms (or fast download on Linux): use background fetch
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
            mirrors: [], // Will be fetched in background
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
            showSnackBar(
              context: context,
              message: message,
            );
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
      // A direct file link cannot be scraped in a WebView
      // (see isDirectFileUrl); hand it to the download
      // manager instead of leaving the overlay up.
      if (isDirectFileUrl(mirror)) {
        await _startDownload([mirror]);
        return;
      }

      // Navigate to webview page
      final List<String>? mirrors = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (BuildContext context) => Webview(url: mirror),
        ),
      );
      if (!mounted) return;

      if (mirrors != null && mirrors.isNotEmpty) {
        // Start download in background with fetched mirrors
        await _startDownload(mirrors);
      } else if (mirrors != null) {
        // The page never produced a link (timeout or an
        // empty page): say so instead of silently staying
        // on the book page.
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
          // Get fileName from database for existing books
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

          return Padding(
            padding: const EdgeInsets.only(top: 21, bottom: 21),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // Primary download action button
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.secondary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: einkMode
                        ? Colors.black12
                        : Theme.of(context)
                            .colorScheme
                            .secondary
                            .withValues(alpha: 0.65),
                    disabledForegroundColor:
                        einkMode ? Colors.black : Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  onPressed: isBusy ? null : _handlePrimaryDownload,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isBusy && !noMotion) ...[
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(buttonLabel),
                    ],
                  ),
                ),
                // Button for "Manual Download" (opens webview for captcha) - only shown if setting is enabled
                if (showManualButton)
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .tertiary
                          .withValues(alpha: 0.2),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    onPressed: isBusy ? null : _handleManualDownload,
                    child: Text(
                      l10n.manualDownload,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .tertiary
                            .withValues(alpha: isBusy ? 0.45 : 1.0),
                      ),
                    ),
                  )
              ],
            ),
          );
        }
      },
      error: (error, stackTrace) {
        return Text(error.toString());
      },
      loading: () {
        final noMotion = ref.watch(einkModeProvider) ||
            ref.watch(reduceAnimationsProvider);
        if (noMotion) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(AppLocalizations.of(context).loading),
          );
        }
        return CircularProgressIndicator(
          color: Theme.of(context).colorScheme.secondary,
          strokeCap: StrokeCap.round,
        );
      },
    );
  }
}
