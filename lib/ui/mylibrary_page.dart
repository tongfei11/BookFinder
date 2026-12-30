// Flutter imports:
import 'package:openlib/bookfinder/transfer/wifi_transfer.dart';
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_update_service.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart'
    show
        inferFormatFromFilenameOrUrl,
        normalizeBookFormat,
        syncLibraryWithDisk;
import 'package:openlib/services/library_organization.dart';
import 'package:openlib/services/platform_utils.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/components/active_downloads_widget.dart';
import 'package:openlib/ui/components/delete_dialog_widget.dart';
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/components/file_buttons_widget.dart'
    show openBookExternally;
import 'package:openlib/ui/components/md3_search_bar.dart';
import 'package:openlib/ui/components/md3_transitions.dart';
import 'package:openlib/ui/components/page_title_widget.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';
import 'package:openlib/ui/mybook_page.dart';

/// Canonical source display order matching the search results filter strip.
const List<String> _canonicalSourceLabels = [
  'Z-Library',
  'LibGen',
  '好读网',
  '苦瓜书盘',
  '爱下电子书',
  'WeLib',
  '雅书',
  '轻小说文库',
  'CopyManga',
  'SF轻小说',
  'Novelia',
  '哔哩轻小说',
  '笔趣阁',
  '全本小说网',
  '顶点小说',
  '速读谷',
  '书海阁',
];

/// Resolves the canonical source label for a downloaded [LibraryBook].
String libraryBookSourceLabel(LibraryBook item) {
  final link = item.book.link.toLowerCase();
  final id = item.id.toLowerCase();
  if (id.startsWith('wenku8:') || link.contains('wenku8.ywy.moe')) {
    return '轻小说文库';
  }
  if (id.startsWith('sfacg:') || link.contains('sfacg.com')) return 'SF轻小说';
  if (id.startsWith('copymanga:') ||
      link.contains('mangacopy.com') ||
      link.contains('copy202601.com') ||
      link.contains('2026copy.com')) {
    return 'CopyManga';
  }
  if (id.startsWith('novelia:') || link.contains('novelia.cc')) {
    return 'Novelia';
  }
  if (id.startsWith('linovelib:') || link.contains('linovelib.com')) {
    return '哔哩轻小说';
  }
  if (id.startsWith('xbiqugeinfo:') ||
      id.startsWith('d8zw:') ||
      id.startsWith('fsshu:') ||
      link.contains('xbiquge.info') ||
      link.contains('d8zw.com') ||
      link.contains('fsshu.com')) {
    return '笔趣阁';
  }
  if (id.startsWith('quanben:') || link.contains('quanben.io')) return '全本小说网';
  if (id.startsWith('dingdian888:') || link.contains('dingdian888.com')) {
    return '顶点小说';
  }
  if (id.startsWith('sudugu:') || link.contains('sudugu.cc')) return '速读谷';
  if (id.startsWith('shuhaige:') || link.contains('shuhaige.net')) return '书海阁';
  if (link.contains('haodoo.net')) return '好读网';
  if (link.contains('kgbook.com')) return '苦瓜书盘';
  if (link.contains('ixdzs8.com')) return '爱下电子书';
  if (link.contains('yabook.blog') || link.contains('yabook.org')) return '雅书';
  if (link.contains('welib') || link.contains('/md5/')) return 'WeLib';
  if (link.contains('ads.php?md5=')) return 'LibGen';
  if (link.contains('/book/')) return 'Z-Library';
  final pub = (item.book.publisher ?? '').trim();
  if (pub.isNotEmpty && pub.length <= 16) return pub;
  return '';
}

class MyLibraryPage extends ConsumerStatefulWidget {
  const MyLibraryPage({super.key, this.showTitle = true, this.asRoute = false});

  final bool showTitle;
  final bool asRoute;

  @override
  ConsumerState<MyLibraryPage> createState() => _MyLibraryPageState();
}

class _MyLibraryPageState extends ConsumerState<MyLibraryPage> {
  bool _isRefreshing = false;
  bool _isCheckingAllChapters = false;
  int _checkedChapterCount = 0;
  int _totalChapterCount = 0;
  String? _selectedSource;
  bool _tabsExpanded = false;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _handledCompletedTaskIds = {};
  bool _hasTriggeredRefresh = false;

  @override
  void initState() {
    super.initState();
    if (PlatformUtils.isDesktop) {
      _scrollController.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 50) {
      if (!_hasTriggeredRefresh && !_isRefreshing) {
        _hasTriggeredRefresh = true;
        _refreshLibrary();
      }
    } else {
      _hasTriggeredRefresh = false;
    }
  }

  Future<void> _refreshLibrary() async {
    if (_isRefreshing) return;

    setState(() {
      _isRefreshing = true;
    });

    try {
      await syncLibraryWithDisk();
      ref.invalidate(myLibraryProvider);
      ref.invalidate(libraryBooksProvider);
      await Future.delayed(const Duration(milliseconds: 300));
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _checkAllChapterUpdates(List<LibraryBook> chapterBooks) async {
    if (_isCheckingAllChapters || chapterBooks.isEmpty) return;
    setState(() {
      _isCheckingAllChapters = true;
      _checkedChapterCount = 0;
      _totalChapterCount = chapterBooks.length;
    });

    var updatedBooks = 0;
    var failedBooks = 0;
    final nextResults = Map<String, ChapterUpdateCheckResult>.from(
      ref.read(chapterUpdateResultsProvider),
    );

    try {
      const concurrency = 3;
      for (var i = 0; i < chapterBooks.length; i += concurrency) {
        final batch = chapterBooks.skip(i).take(concurrency).toList();
        final results = await Future.wait(
          batch.map(
            (item) => checkChapterBookUpdate(
              id: item.id,
              link: item.book.link,
            ),
          ),
        );
        for (final res in results) {
          nextResults[res.bookId] = res;
          if (res.hasError) {
            failedBooks++;
          } else if (res.hasUpdate) {
            updatedBooks++;
          }
        }
        if (mounted) {
          ref.read(chapterUpdateResultsProvider.notifier).state =
              Map<String, ChapterUpdateCheckResult>.from(nextResults);
          setState(() {
            _checkedChapterCount =
                (_checkedChapterCount + batch.length).clamp(0, _totalChapterCount);
          });
        }
      }

      if (mounted) {
        final String message;
        if (updatedBooks > 0) {
          message = failedBooks > 0
              ? '检测完成：发现 $updatedBooks 本有新章节（$failedBooks 本检测失败）'
              : '检测完成：发现 $updatedBooks 本有新章节';
        } else if (failedBooks > 0) {
          message = '检测完成：暂无新章节（$failedBooks 本检测失败）';
        } else {
          message = '检测完成：所有分章书籍均为最新';
        }
        showSnackBar(context: context, message: message);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingAllChapters = false;
        });
      }
    }
  }

  Future<void> _startRowChapterUpdate(LibraryBook item) async {
    final l10n = AppLocalizations.of(context);
    final started = await startChapterUpdateDownload(
      book: item.book,
      downloadManager: ref.read(downloadManagerProvider),
    );
    if (!mounted) return;
    showSnackBar(
      context: context,
      message: started
          ? '已加入后台分章下载：${item.title}'
          : l10n.downloadAlreadyInProgress,
    );
  }

  Widget _buildTopRightActions(
    BuildContext context,
    bool noMotion,
    List<LibraryBook> chapterBooks,
  ) {
    final l10n = AppLocalizations.of(context);
    final einkMode = ref.watch(einkModeProvider);
    final iconColor =
        einkMode ? Colors.black : Theme.of(context).colorScheme.primary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (PlatformUtils.isAndroid ||
            PlatformUtils.isMacOS ||
            PlatformUtils.isWindows)
          ValueListenableBuilder<String?>(
            valueListenable: WifiTransfer.activeAddress,
            builder: (context, activeAddress, _) {
              final running = activeAddress != null && activeAddress.isNotEmpty;
              final isZh = Localizations.localeOf(context).languageCode == 'zh';
              return TextButton(
                onPressed: () async {
                  try {
                    await WifiTransfer.show(context: context);
                  } catch (_) {
                    if (context.mounted) {
                      showSnackBar(
                          context: context, message: l10n.wifiTransferError);
                    }
                  } finally {
                    if (mounted) {
                      ref.invalidate(myLibraryProvider);
                      ref.invalidate(libraryBooksProvider);
                    }
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (running) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: iconColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      isZh ? '传书' : 'Transfer',
                      style: TextStyle(
                        color: iconColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        if (chapterBooks.isNotEmpty)
          TextButton(
            key: const Key('library-update-chapters-button'),
            onPressed: _isCheckingAllChapters
                ? null
                : () => _checkAllChapterUpdates(chapterBooks),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isCheckingAllChapters && !noMotion) ...[
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: iconColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  _isCheckingAllChapters
                      ? '检测中 $_checkedChapterCount/$_totalChapterCount'
                      : '更新章节',
                  style: TextStyle(
                    color: iconColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        if (PlatformUtils.isDesktop)
          IconButton(
            onPressed: _isRefreshing ? null : _refreshLibrary,
            tooltip: l10n.reloadHealthData,
            icon: (_isRefreshing && !noMotion)
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: iconColor,
                    ),
                  )
                : Icon(Icons.sync, color: iconColor),
          ),
      ],
    );
  }

  Widget _buildTitleWithActions(
    BuildContext context,
    bool noMotion,
    List<LibraryBook> chapterBooks,
  ) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 5, right: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: TitleText(l10n.navMyLibrary)),
          _buildTopRightActions(context, noMotion, chapterBooks),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context, {bool compact = false}) {
    final l10n = AppLocalizations.of(context);
    final einkMode = ref.watch(einkModeProvider);
    final query = ref.watch(librarySearchQueryProvider);

    return Padding(
      padding: compact
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Md3eSearchBar(
        controller: _searchController,
        hintText: l10n.searchLibraryHint,
        einkMode: einkMode,
        height: compact ? 44 : 48,
        onChanged: (value) =>
            ref.read(librarySearchQueryProvider.notifier).state = value,
        trailing: query.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded, size: 20),
                tooltip: l10n.close,
                onPressed: () {
                  _searchController.clear();
                  ref.read(librarySearchQueryProvider.notifier).state = '';
                },
              )
            : null,
      ),
    );
  }

  List<({String label, int count})> _sourceCounts(List<LibraryBook> books) {
    final counts = <String, int>{};
    for (final item in books) {
      final label = libraryBookSourceLabel(item);
      if (label.isEmpty) continue;
      counts[label] = (counts[label] ?? 0) + 1;
    }
    final ordered = <({String label, int count})>[];
    for (final canonical in _canonicalSourceLabels) {
      final c = counts.remove(canonical);
      if (c != null && c > 0) {
        ordered.add((label: canonical, count: c));
      }
    }
    final extras = counts.keys.toList()..sort();
    for (final extra in extras) {
      ordered.add((label: extra, count: counts[extra]!));
    }
    return ordered;
  }

  Widget _buildSourceTabsStrip(
    BuildContext context,
    AppLocalizations l10n,
    List<LibraryBook> baseBooks, {
    required String? effectiveSelectedSource,
    required bool einkMode,
  }) {
    final sources = _sourceCounts(baseBooks);
    if (sources.isEmpty) return const SizedBox.shrink();

    final totalCount = baseBooks.length;
    final allLabel = totalCount > 0
        ? '${l10n.allSourcesTab} · $totalCount'
        : l10n.allSourcesTab;

    final chips = <Widget>[
      ChoiceChip(
        key: const Key('library-source-tab-all'),
        label: Text(allLabel),
        selected: effectiveSelectedSource == null,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        onSelected: (_) {
          if (_selectedSource != null) {
            setState(() => _selectedSource = null);
          }
        },
      ),
      for (final entry in sources)
        ChoiceChip(
          key: Key('library-source-tab-${entry.label}'),
          label: Text('${entry.label} · ${entry.count}'),
          selected: effectiveSelectedSource == entry.label,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          onSelected: (_) {
            setState(() => _selectedSource = entry.label);
          },
        ),
    ];

    if (_tabsExpanded) {
      return Padding(
        key: const Key('library-source-tabs'),
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: chips,
              ),
            ),
            if (chips.length > 4)
              IconButton(
                key: const Key('library-source-tabs-expand-toggle'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.expand_less_rounded, size: 20),
                tooltip: '收起书源标签',
                onPressed: () => setState(() => _tabsExpanded = false),
              ),
          ],
        ),
      );
    }

    return SizedBox(
      key: const Key('library-source-tabs'),
      height: 46,
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 6),
              itemCount: chips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) => chips[index],
            ),
          ),
          if (chips.length > 4)
            IconButton(
              key: const Key('library-source-tabs-expand-toggle'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.expand_more_rounded, size: 20),
              tooltip: '展开全部书源',
              onPressed: () => setState(() => _tabsExpanded = true),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final noMotion = einkMode || reduceAnimations;
    final libraryBooks = ref.watch(libraryBooksProvider);
    final chapterUpdates = ref.watch(chapterUpdateResultsProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider).valueOrNull;

    final allDownloaded = libraryBooks.valueOrNull ?? const <LibraryBook>[];
    final chapterBooks = [
      for (final item in allDownloaded)
        if (isChapterDownloadedBook(item.book)) item,
    ];

    ref.listen<AsyncValue<Map<String, DownloadTask>>>(
      activeDownloadsProvider,
      (prev, next) {
        final nextMap = next.valueOrNull;
        if (nextMap == null) return;
        for (final task in nextMap.values) {
          if (task.status == DownloadStatus.completed &&
              _handledCompletedTaskIds.add(task.id)) {
            final currentUpdates = ref.read(chapterUpdateResultsProvider);
            if (currentUpdates.containsKey(task.md5)) {
              final nextUpdates = Map<String, ChapterUpdateCheckResult>.from(
                  currentUpdates)
                ..remove(task.md5);
              ref.read(chapterUpdateResultsProvider.notifier).state =
                  nextUpdates;
            }
            ref.invalidate(myLibraryProvider);
            ref.invalidate(libraryBooksProvider);
            break;
          }
        }
      },
    );

    final content = Column(
      children: [
        if (widget.showTitle && !widget.asRoute) ...[
          const SizedBox(height: 8),
          _buildTitleWithActions(context, noMotion, chapterBooks),
        ],
        Expanded(
          child: libraryBooks.when(
            data: (data) {
              final organized = ref.watch(organizedLibraryProvider);
              final searchQuery = ref.watch(librarySearchQueryProvider).trim();
              final showSearchInput = data.length > 3 || searchQuery.isNotEmpty;

              final availableSources = {
                for (final item in organized) libraryBookSourceLabel(item),
              }..remove('');
              final effectiveSelectedSource =
                  (_selectedSource != null &&
                          availableSources.contains(_selectedSource))
                      ? _selectedSource
                      : null;

              final visibleBooks = effectiveSelectedSource == null
                  ? organized
                  : [
                      for (final item in organized)
                        if (libraryBookSourceLabel(item) ==
                            effectiveSelectedSource)
                          item,
                    ];

              final anyFilterActive = searchQuery.isNotEmpty ||
                  effectiveSelectedSource != null ||
                  ref.watch(libraryTagFilterProvider).isNotEmpty ||
                  ref.watch(libraryStatusFilterProvider) != null;

              if (data.isNotEmpty) {
                return RefreshIndicator(
                  onRefresh: _refreshLibrary,
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: <Widget>[
                      if (!widget.showTitle)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: showSearchInput
                                      ? _buildSearchField(context,
                                          compact: true)
                                      : const SizedBox.shrink(),
                                ),
                                if (showSearchInput) const SizedBox(width: 8),
                                _buildTopRightActions(
                                    context, noMotion, chapterBooks),
                              ],
                            ),
                          ),
                        )
                      else if (showSearchInput)
                        SliverToBoxAdapter(
                          child: _buildSearchField(context),
                        ),
                      SliverToBoxAdapter(
                        child: _buildSourceTabsStrip(
                          context,
                          l10n,
                          organized,
                          effectiveSelectedSource: effectiveSelectedSource,
                          einkMode: einkMode,
                        ),
                      ),
                      const SliverToBoxAdapter(child: ActiveDownloadsWidget()),
                      if (visibleBooks.isEmpty && anyFilterActive)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                l10n.noMatchingDownloads,
                                style: TextStyle(
                                  color: einkMode
                                      ? Colors.black
                                      : scheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final item = visibleBooks[index];
                              final updateResult = chapterUpdates[item.id];
                              final isDownloading = activeDownloads?.values.any(
                                    (t) =>
                                        t.md5 == item.id &&
                                        t.status != DownloadStatus.completed &&
                                        t.status != DownloadStatus.failed &&
                                        t.status != DownloadStatus.cancelled,
                                  ) ??
                                  false;
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _DownloadHistoryRow(
                                    item: item,
                                    einkMode: einkMode,
                                    updateResult: updateResult,
                                    isDownloading: isDownloading,
                                    onUpdateDownload: () =>
                                        _startRowChapterUpdate(item),
                                    onOpen: (fmt) => openBookExternally(
                                      fileName: item.book.getFileName(),
                                      format: fmt,
                                      context: context,
                                      ref: ref,
                                    ),
                                    onDetails: () {
                                      Navigator.push(
                                        context,
                                        md3DetailPageRoute(
                                          noMotion: noMotion,
                                          builder: (_) =>
                                              BookPage(id: item.id),
                                        ),
                                      );
                                    },
                                    onDelete: (fmt) {
                                      showDialog<void>(
                                        context: context,
                                        barrierDismissible: false,
                                        builder: (_) => ShowDeleteDialog(
                                          id: item.id,
                                          format: fmt,
                                          fileName: item.book.fileName,
                                        ),
                                      );
                                    },
                                  ),
                                  Divider(
                                    height: 1,
                                    thickness: einkMode ? 1 : 0.6,
                                    indent: 16,
                                    endIndent: 16,
                                    color: einkMode
                                        ? Colors.black
                                        : scheme.outlineVariant,
                                  ),
                                ],
                              );
                            },
                            childCount: visibleBooks.length,
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: _refreshLibrary,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: MediaQuery.of(context).size.height * 0.7,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const ActiveDownloadsWidget(),
                        const SizedBox(height: 40),
                        Icon(
                          Icons.download_done_outlined,
                          size: 56,
                          color: einkMode
                              ? Colors.black
                              : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.emptyDownloadHistory,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: einkMode
                                ? Colors.black
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              );
            },
            error: (error, _) {
              return CustomErrorWidget(
                error: error,
                stackTrace: StackTrace.empty,
              );
            },
            loading: () {
              return Center(
                child: noMotion
                    ? Text(
                        l10n.loading,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: einkMode ? Colors.black : null,
                        ),
                      )
                    : SizedBox(
                        width: 25,
                        height: 25,
                        child: CircularProgressIndicator(
                          color: scheme.primary,
                        ),
                      ),
              );
            },
          ),
        ),
      ],
    );

    if (!widget.asRoute) {
      return content;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navMyLibrary),
        actions: [_buildTopRightActions(context, noMotion, chapterBooks)],
      ),
      body: content,
    );
  }
}

class _DownloadHistoryRow extends StatelessWidget {
  const _DownloadHistoryRow({
    required this.item,
    required this.einkMode,
    required this.onOpen,
    required this.onDetails,
    required this.onDelete,
    this.updateResult,
    this.isDownloading = false,
    this.onUpdateDownload,
  });

  final LibraryBook item;
  final bool einkMode;
  final ValueChanged<String> onOpen;
  final VoidCallback onDetails;
  final ValueChanged<String> onDelete;
  final ChapterUpdateCheckResult? updateResult;
  final bool isDownloading;
  final VoidCallback? onUpdateDownload;

  String _resolvedFormat() {
    final direct = normalizeBookFormat(item.book.format);
    if (direct.isNotEmpty) return direct;
    return inferFormatFromFilenameOrUrl(item.book.getFileName());
  }

  String _formatBytes(int? bytes, String? info) {
    if (bytes != null && bytes > 0) {
      if (bytes < 1024) return '$bytes B';
      if (bytes < 1024 * 1024) {
        return '${(bytes / 1024).toStringAsFixed(0)} KB';
      }
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (info != null && info.isNotEmpty) {
      final match = RegExp(r'\b(\d+(?:\.\d+)?\s*(?:KB|MB|GB|B))\b',
              caseSensitive: false)
          .firstMatch(info);
      if (match != null) return match.group(1)!;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fmt = _resolvedFormat();
    final badge = fmt.isEmpty ? 'FILE' : fmt.toUpperCase();
    final author = (item.book.author ?? '').trim();
    final sizeText = _formatBytes(item.fileSizeBytes, item.book.info);
    final sourceLabel = libraryBookSourceLabel(item);
    final hasUpdate = updateResult != null && updateResult!.hasUpdate;

    final metaParts = <String>[
      if (author.isNotEmpty && author.toLowerCase() != 'unknown') author,
      if (sizeText.isNotEmpty) sizeText,
    ];

    final primaryColor = einkMode ? Colors.black : scheme.onSurface;
    final mutedColor = einkMode ? Colors.black87 : scheme.onSurfaceVariant;

    return InkWell(
      splashFactory: einkMode ? NoSplash.splashFactory : null,
      onTap: () => onOpen(fmt),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 48),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
              decoration: BoxDecoration(
                color: einkMode ? Colors.white : scheme.primaryContainer,
                borderRadius: BorderRadius.circular(einkMode ? 2 : 8),
                border: einkMode
                    ? Border.all(color: Colors.black, width: 1)
                    : null,
              ),
              child: Text(
                badge,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: einkMode ? Colors.black : scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                  if (sourceLabel.isNotEmpty || metaParts.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (sourceLabel.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: einkMode
                                  ? Colors.white
                                  : scheme.secondaryContainer,
                              borderRadius:
                                  BorderRadius.circular(einkMode ? 2 : 6),
                              border: einkMode
                                  ? Border.all(color: Colors.black, width: 0.8)
                                  : null,
                            ),
                            child: Text(
                              sourceLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: einkMode
                                    ? Colors.black
                                    : scheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                          if (metaParts.isNotEmpty) const SizedBox(width: 6),
                        ],
                        if (metaParts.isNotEmpty)
                          Expanded(
                            child: Text(
                              metaParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: mutedColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (hasUpdate) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            updateResult!.summaryText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: einkMode ? Colors.black : scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            minimumSize: const Size(0, 28),
                          ),
                          onPressed: isDownloading ? null : onUpdateDownload,
                          child: Text(
                            isDownloading ? '下载中' : '更新',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, size: 20, color: mutedColor),
              onSelected: (value) {
                if (value == 'open') {
                  onOpen(fmt);
                } else if (value == 'details') {
                  onDetails();
                } else if (value == 'delete') {
                  onDelete(fmt);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'open',
                  child: Text(l10n.openWithReader),
                ),
                PopupMenuItem(
                  value: 'details',
                  child: Text(l10n.viewDetails),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(l10n.delete),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
