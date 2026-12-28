import 'dart:async';

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_update_service.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/library_book_details.dart';
import 'package:openlib/state/state.dart'
    show
        activeDownloadsProvider,
        chapterUpdateResultsProvider,
        downloadManagerProvider,
        einkModeProvider,
        libraryBooksProvider,
        myLibraryProvider,
        reduceAnimationsProvider;
import 'package:openlib/ui/components/book_info_widget.dart';
import 'package:openlib/ui/components/file_buttons_widget.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';

final libraryBookDetailsProvider = Provider((ref) => LibraryBookDetails());

class BookPage extends ConsumerStatefulWidget {
  const BookPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<BookPage> createState() => _BookPageState();
}

class _BookPageState extends ConsumerState<BookPage> {
  late Future<MyBook?> bookInfo;
  MyBook? _refreshedBook;
  bool _isCheckingUpdate = false;
  final Set<String> _handledCompletedTaskIds = {};

  @override
  void initState() {
    super.initState();
    bookInfo = _loadBook();
  }

  Future<MyBook?> _loadBook() async {
    final details = ref.read(libraryBookDetailsProvider);
    final book = await details.load(widget.id);
    if (book != null && mounted) unawaited(_refreshDescription(details, book));
    return book;
  }

  Future<void> _reloadLocalBook() async {
    final details = ref.read(libraryBookDetailsProvider);
    final updated = await details.load(widget.id);
    if (updated != null && mounted) {
      setState(() {
        _refreshedBook = updated;
      });
    }
  }

  Future<void> _refreshDescription(
      LibraryBookDetails details, MyBook book) async {
    final updated = await details.refreshDescription(book);
    if (updated != null && mounted) {
      setState(() {
        _refreshedBook = updated;
      });
    }
  }

  DownloadTask? _findActiveTask(
    Map<String, DownloadTask>? downloads,
    String bookId,
  ) {
    if (downloads == null) return null;
    for (final task in downloads.values) {
      if (task.md5 == bookId &&
          task.status != DownloadStatus.completed &&
          task.status != DownloadStatus.failed &&
          task.status != DownloadStatus.cancelled) {
        return task;
      }
    }
    return null;
  }

  Future<void> _checkUpdatesInPlace(MyBook book) async {
    if (_isCheckingUpdate) return;
    setState(() => _isCheckingUpdate = true);
    try {
      final result = await checkChapterBookUpdate(
        id: book.id,
        link: book.link,
      );
      if (!mounted) return;
      if (result.hasError) {
        showSnackBar(context: context, message: result.summaryText);
      } else {
        ref.read(chapterUpdateResultsProvider.notifier).state = {
          ...ref.read(chapterUpdateResultsProvider),
          book.id: result,
        };
      }
    } finally {
      if (mounted) setState(() => _isCheckingUpdate = false);
    }
  }

  Future<void> _startUpdateDownload(MyBook book) async {
    final l10n = AppLocalizations.of(context);
    final started = await startChapterUpdateDownload(
      book: book,
      downloadManager: ref.read(downloadManagerProvider),
    );
    if (!mounted) return;
    showSnackBar(
      context: context,
      message: started
          ? '已加入后台分章下载（可在下载记录查看进度）'
          : l10n.downloadAlreadyInProgress,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider).valueOrNull;
    final updateResult = ref.watch(chapterUpdateResultsProvider)[widget.id];

    ref.listen<AsyncValue<Map<String, DownloadTask>>>(
      activeDownloadsProvider,
      (prev, next) {
        final nextMap = next.valueOrNull;
        if (nextMap == null) return;
        for (final task in nextMap.values) {
          if (task.md5 == widget.id &&
              task.status == DownloadStatus.completed &&
              _handledCompletedTaskIds.add(task.id)) {
            final currentUpdates = ref.read(chapterUpdateResultsProvider);
            if (currentUpdates.containsKey(widget.id)) {
              final nextUpdates = Map<String, ChapterUpdateCheckResult>.from(
                  currentUpdates)
                ..remove(widget.id);
              ref.read(chapterUpdateResultsProvider.notifier).state =
                  nextUpdates;
            }
            ref.invalidate(myLibraryProvider);
            ref.invalidate(libraryBooksProvider);
            unawaited(_reloadLocalBook());
            break;
          }
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        scrolledUnderElevation: 0,
        actions: [
          FutureBuilder(
            future: bookInfo,
            builder: (BuildContext context, AsyncSnapshot<MyBook?> snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final siteUrl = openInSiteUrl(link: snapshot.data!.link);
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
          ),
        ],
      ),
      body: FutureBuilder(
        future: bookInfo,
        builder: (BuildContext context, AsyncSnapshot<MyBook?> snapshot) {
          if (snapshot.hasData) {
            final book = _refreshedBook ?? snapshot.data!;
            final isChapterBook = isChapterDownloadedBook(book);
            final activeTask = _findActiveTask(activeDownloads, book.id);
            final savedInfo = book.info ?? '';
            return BookInfoWidget(
              data: book,
              child: SelectionContainer.disabled(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FileOpenAndDeleteButtons(
                      id: book.id,
                      format: book.format ?? '',
                      fileName: book.fileName,
                      onDelete: () {
                        if (!context.mounted ||
                            ModalRoute.of(context)?.isCurrent != true) {
                          return;
                        }
                        Navigator.of(context).pop();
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
                      const SizedBox(height: 10),
                      if (activeTask != null) ...[
                        LinearProgressIndicator(
                          value: activeTask.progress > 0
                              ? activeTask.progress
                              : ((einkMode || reduceAnimations) ? 0.0 : null),
                          backgroundColor: einkMode ? Colors.white : null,
                          color: einkMode ? Colors.black : null,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${(activeTask.progress * 100).round()}% · ${activeTask.statusLabel ?? '正在后台下载…'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(downloadManagerProvider)
                                  .cancelDownload(activeTask.id),
                              child: const Text('取消'),
                            ),
                          ],
                        ),
                      ] else
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const Key('mybook-check-update-button'),
                                onPressed: _isCheckingUpdate
                                    ? null
                                    : () => _checkUpdatesInPlace(book),
                                child: _isCheckingUpdate
                                    ? const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          ),
                                          SizedBox(width: 8),
                                          Text('检测更新'),
                                        ],
                                      )
                                    : const Text('检测更新'),
                              ),
                            ),
                            if (updateResult != null &&
                                updateResult.hasUpdate) ...[
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                key: const Key('mybook-download-update-button'),
                                onPressed: () => _startUpdateDownload(book),
                                child: const Text('更新下载'),
                              ),
                            ],
                          ],
                        ),
                      if (updateResult != null && !updateResult.hasError)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            updateResult.summaryText,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: einkMode
                                          ? Colors.black
                                          : scheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            );
          } else if (snapshot.hasError) {
            return Center(
              child: Text(snapshot.toString()),
            );
          } else {
            return Center(
              child: (einkMode || reduceAnimations)
                  ? Text(AppLocalizations.of(context).loading)
                  : SizedBox(
                      width: 25,
                      height: 25,
                      child: CircularProgressIndicator(
                        color: scheme.primary,
                      ),
                    ),
            );
          }
        },
      ),
    );
  }
}
