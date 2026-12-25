// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/account/quota_status_capsule.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart'
    show
        formatStorageDirectoryLabel,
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
import 'package:openlib/ui/components/page_title_widget.dart';
import 'package:openlib/ui/mybook_page.dart';

class MyLibraryPage extends ConsumerStatefulWidget {
  const MyLibraryPage({super.key, this.showTitle = true, this.asRoute = false});

  final bool showTitle;
  final bool asRoute;

  @override
  ConsumerState<MyLibraryPage> createState() => _MyLibraryPageState();
}

class _MyLibraryPageState extends ConsumerState<MyLibraryPage> {
  bool _isRefreshing = false;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _hasTriggeredRefresh = false;

  static const _sortPrefKey = 'librarySortMode';

  static const List<LibrarySortMode> _historySortModes = [
    LibrarySortMode.dateAddedDesc,
    LibrarySortMode.dateAddedAsc,
    LibrarySortMode.titleAsc,
    LibrarySortMode.titleDesc,
    LibrarySortMode.authorAsc,
    LibrarySortMode.fileSizeDesc,
    LibrarySortMode.fileSizeAsc,
  ];

  @override
  void initState() {
    super.initState();
    _restoreSortMode();
    if (PlatformUtils.isDesktop) {
      _scrollController.addListener(_onScroll);
    }
  }

  Future<void> _restoreSortMode() async {
    try {
      final stored = await dataBase.getPreference(_sortPrefKey);
      if (stored is String) {
        final mode = LibrarySortMode.fromKey(stored);
        ref.read(librarySortModeProvider.notifier).state =
            mode == LibrarySortMode.readingStatus
                ? LibrarySortMode.dateAddedDesc
                : mode;
      }
    } catch (_) {
      // Not saved yet: default is already in place.
    }
  }

  Future<void> _persistSortMode(LibrarySortMode mode) async {
    ref.read(librarySortModeProvider.notifier).state = mode;
    await dataBase.savePreference(_sortPrefKey, mode.key);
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

  String _localizedSortLabel(AppLocalizations l10n, LibrarySortMode mode) {
    switch (mode) {
      case LibrarySortMode.dateAddedDesc:
        return l10n.sortDateNewest;
      case LibrarySortMode.dateAddedAsc:
        return l10n.sortDateOldest;
      case LibrarySortMode.titleAsc:
        return l10n.sortTitleAZ;
      case LibrarySortMode.titleDesc:
        return l10n.sortTitleZA;
      case LibrarySortMode.authorAsc:
        return l10n.sortAuthorAZ;
      case LibrarySortMode.fileSizeDesc:
        return l10n.sortSizeLargest;
      case LibrarySortMode.fileSizeAsc:
        return l10n.sortSizeSmallest;
      case LibrarySortMode.authorDesc:
      case LibrarySortMode.readingStatus:
        return mode.label;
    }
  }

  Widget _buildSortAndSyncActions(BuildContext context, bool noMotion) {
    final l10n = AppLocalizations.of(context);
    final sortMode = ref.watch(librarySortModeProvider);
    final einkMode = ref.watch(einkModeProvider);
    final iconColor =
        einkMode ? Colors.black : Theme.of(context).colorScheme.primary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<LibrarySortMode>(
          tooltip: l10n.sortLibrary,
          icon: Icon(Icons.sort_rounded, color: iconColor),
          initialValue: sortMode,
          onSelected: _persistSortMode,
          itemBuilder: (BuildContext context) => [
            for (final mode in _historySortModes)
              PopupMenuItem(
                value: mode,
                child: Row(
                  children: [
                    if (mode == sortMode)
                      Icon(Icons.check, size: 18, color: iconColor)
                    else
                      const SizedBox(width: 18),
                    const SizedBox(width: 8),
                    Text(_localizedSortLabel(l10n, mode)),
                  ],
                ),
              ),
          ],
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

  Widget _buildTitleWithSort(BuildContext context, bool noMotion) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 5, right: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TitleText(l10n.navMyLibrary),
          _buildSortAndSyncActions(context, noMotion),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context, {bool compact = false}) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final query = ref.watch(librarySearchQueryProvider);

    return Padding(
      padding: compact
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: TextField(
        controller: _searchController,
        showCursor: true,
        cursorColor: einkMode ? Colors.black : scheme.primary,
        decoration: InputDecoration(
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          hintText: l10n.searchLibraryHint,
          hintStyle: TextStyle(
            color: einkMode ? Colors.black54 : scheme.onSurfaceVariant,
            fontSize: 12,
          ),
          prefixIcon: const Icon(Icons.search, size: 18),
          suffixIcon: query.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: l10n.close,
                  onPressed: () {
                    _searchController.clear();
                    ref.read(librarySearchQueryProvider.notifier).state = '';
                  },
                )
              : null,
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(
              color: einkMode ? Colors.black : scheme.outlineVariant,
              width: einkMode ? 1.2 : 1,
            ),
            borderRadius: BorderRadius.all(Radius.circular(einkMode ? 4 : 14)),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(
              color: einkMode ? Colors.black : scheme.primary,
              width: 1.8,
            ),
            borderRadius: BorderRadius.all(Radius.circular(einkMode ? 4 : 14)),
          ),
        ),
        style: TextStyle(
          color: einkMode ? Colors.black : scheme.onSurface,
          fontSize: 13,
        ),
        onChanged: (value) =>
            ref.read(librarySearchQueryProvider.notifier).state = value,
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

    ref.listen<AsyncValue<Map<String, DownloadTask>>>(
      activeDownloadsProvider,
      (prev, next) {
        final nextMap = next.valueOrNull;
        if (nextMap == null) return;
        final prevMap = prev?.valueOrNull;
        for (final task in nextMap.values) {
          if (task.status == DownloadStatus.completed &&
              prevMap?[task.id]?.status != DownloadStatus.completed) {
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
          _buildTitleWithSort(context, noMotion),
        ],
        Expanded(
          child: libraryBooks.when(
            data: (data) {
              final organized = ref.watch(organizedLibraryProvider);
              final searchQuery = ref.watch(librarySearchQueryProvider).trim();
              final showSearchInput = data.length > 3 || searchQuery.isNotEmpty;
              final anyFilterActive = searchQuery.isNotEmpty ||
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
                                _buildSortAndSyncActions(context, noMotion),
                              ],
                            ),
                          ),
                        )
                      else if (showSearchInput)
                        SliverToBoxAdapter(
                          child: _buildSearchField(context),
                        ),
                      const SliverToBoxAdapter(child: QuotaStatusCapsule()),
                      const SliverToBoxAdapter(child: ActiveDownloadsWidget()),
                      if (organized.isEmpty && anyFilterActive)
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
                              final item = organized[index];
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _DownloadHistoryRow(
                                    item: item,
                                    einkMode: einkMode,
                                    onOpen: (fmt) => openBookExternally(
                                      fileName: item.book.getFileName(),
                                      format: fmt,
                                      context: context,
                                      ref: ref,
                                    ),
                                    onDetails: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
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
                                          onDelete: () {
                                            ref.invalidate(myLibraryProvider);
                                            ref.invalidate(
                                                libraryBooksProvider);
                                          },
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
                            childCount: organized.length,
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
                        const QuotaStatusCapsule(),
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
        actions: [_buildSortAndSyncActions(context, noMotion)],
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
  });

  final LibraryBook item;
  final bool einkMode;
  final ValueChanged<String> onOpen;
  final VoidCallback onDetails;
  final ValueChanged<String> onDelete;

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

  String _displayFileName() {
    final raw = item.book.getFileName();
    if (raw.isEmpty) return '';
    final formatted = formatStorageDirectoryLabel(raw);
    if (formatted.contains('/')) {
      return formatted.split('/').last;
    }
    return formatted;
  }

  String _sourceLabel() {
    final link = item.book.link.toLowerCase();
    final id = item.id.toLowerCase();
    if (id.startsWith('wenku8:') || link.contains('wenku8.ywy.moe')) return '轻小说文库';
    if (id.startsWith('sfacg:') || link.contains('sfacg.com')) return 'SF轻小说';
    if (id.startsWith('copymanga:') ||
        link.contains('mangacopy.com') ||
        link.contains('copy202601.com') ||
        link.contains('2026copy.com')) {
      return 'CopyManga';
    }
    if (id.startsWith('novelia:') || link.contains('novelia.cc')) return 'Novelia';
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fmt = _resolvedFormat();
    final badge = fmt.isEmpty ? 'FILE' : fmt.toUpperCase();
    final author = (item.book.author ?? '').trim();
    final sizeText = _formatBytes(item.fileSizeBytes, item.book.info);
    final fileName = _displayFileName();
    final sourceLabel = _sourceLabel();

    final metaParts = <String>[
      if (author.isNotEmpty && author.toLowerCase() != 'unknown') author,
      if (sizeText.isNotEmpty) sizeText,
      if (fileName.isNotEmpty) fileName,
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
