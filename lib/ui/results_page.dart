// Dart imports:
import 'dart:math' as math;

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:openlib/l10n/app_localizations.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

// Project imports:
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/services/annas_archieve.dart' show BookData;
import 'package:openlib/services/database.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/state/state.dart' as app_state;
import 'package:openlib/ui/book_info_page.dart';
import 'package:openlib/ui/challenge_solver_page.dart';
import 'package:openlib/ui/components/book_card_widget.dart';
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/components/page_title_widget.dart';

// A constant for the 'No Results Found' text color for better theming/readability.
const Color _kNoResultsTextColor = Color(0xFF4D4D4D);

// Custom extension for String to add the missing capitalizeFirst method
extension StringExtension on String {
  String get capitalizeFirst {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}

/// Search results with pagination: the first page loads with the page,
/// and scrolling near the bottom quietly fetches the next one and
/// appends it. Anna's Archive serves 50 results per page.
class ResultPage extends StatefulWidget {
  const ResultPage({
    super.key,
    required this.searchQuery,
    this.initialSource,
  });
  final String searchQuery;
  final SearchProviderId? initialSource;

  @override
  State<ResultPage> createState() => _SourceSelectionState();
}

class _SourceSelectionState extends State<ResultPage> {
  late SearchProviderId? _source = widget.initialSource;

  @override
  Widget build(BuildContext context) => _SourceResultPage(
    key: ValueKey((widget.searchQuery, _source)),
    searchQuery: widget.searchQuery,
    source: _source,
    onSourceChanged: (source) => setState(() => _source = source),
  );
}

class _SourceResultPage extends ConsumerStatefulWidget {
  const _SourceResultPage({super.key, required this.searchQuery,
    required this.source, required this.onSourceChanged});
  final String searchQuery;
  final SearchProviderId? source;
  final ValueChanged<SearchProviderId?> onSourceChanged;

  @override
  ConsumerState<_SourceResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends ConsumerState<_SourceResultPage> {
  final _scrollController = ScrollController();
  final _keyboardFocusNode = FocusNode();
  int _einkPageIndex = 0;

  /// Results from page 1 (streaming) plus appended pagination pages.
  final List<BookData> _pageOneBooks = [];
  final List<BookData> _extraPageBooks = [];
  SearchStreamUpdate? _latestStreamUpdate;

  List<BookData> get _allBooks => [..._pageOneBooks, ..._extraPageBooks];

  /// Pages fully merged into [_allBooks]; the next fetch starts at +1.
  int _loadedPages = 0;
  bool _fetchingNextPage = false;
  Object? _paginationError;
  bool _paginationErrorDismissed = false;

  /// A page that returned nothing stops the pager - there is no page
  /// after the last one, and endless empty fetches would spin forever.
  bool _reachedEnd = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    ref.listenManual(
      app_state.searchStreamProvider(
          app_state.SearchPageKey(widget.searchQuery, 1, source: widget.source)),
      (previous, next) {
        final update = next.valueOrNull;
        if (update != null && mounted) {
          setState(() {
            _latestStreamUpdate = update;
            _pageOneBooks
              ..clear()
              ..addAll(update.books);
            if (update.isComplete) {
              if (_loadedPages == 0) _loadedPages = 1;
              if (update.books.isEmpty && _extraPageBooks.isEmpty) {
                _reachedEnd = true;
              }
            }
          });
        }
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollViewportBy(int direction, {required bool animate}) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final step = pos.viewportDimension * 0.8 * direction;
    final target = (pos.pixels + step).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if (animate) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  void _goEinkPrevPage() {
    if (_einkPageIndex > 0) {
      setState(() => _einkPageIndex -= 1);
    }
  }

  Future<void> _goEinkNextPage(int totalPages) async {
    if (_einkPageIndex + 1 < totalPages) {
      setState(() => _einkPageIndex += 1);
      return;
    }
    if (!_fetchingNextPage &&
        !_reachedEnd &&
        (_latestStreamUpdate?.isComplete ?? true)) {
      final prevCount = _allBooks.length;
      await _loadNextPage();
      if (mounted && _allBooks.length > prevCount) {
        setState(() => _einkPageIndex += 1);
      }
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_fetchingNextPage &&
        !_reachedEnd &&
        _paginationError == null &&
        (_latestStreamUpdate?.isComplete ?? true)) {
      _loadNextPage();
    }
  }

  Future<void> _loadNextPage() async {
    if (!mounted) return;
    if (_fetchingNextPage) return;
    setState(() {
      _fetchingNextPage = true;
      _paginationError = null;
      _paginationErrorDismissed = false;
    });

    final page = _loadedPages + 1;
    try {
      final nextPage = await ref.read(app_state
        .searchProvider(app_state.SearchPageKey(widget.searchQuery, page, source: widget.source))
        .future);

      if (!mounted) return;
      setState(() {
        if (nextPage.isEmpty) {
          _reachedEnd = true;
        } else {
          final seenKeys = <String>{
            for (final b in _allBooks)
              b.md5.trim().isNotEmpty ? b.md5.trim().toLowerCase() : b.link,
          };
          for (final book in nextPage) {
            final key = book.md5.trim().isNotEmpty
                ? book.md5.trim().toLowerCase()
                : book.link;
            if (seenKeys.add(key)) {
              _extraPageBooks.add(book);
            }
          }
          _loadedPages = page;
        }
      });
    } catch (error) {
      if (mounted) setState(() => _paginationError = error);
    } finally {
      if (mounted) setState(() => _fetchingNextPage = false);
    }
  }

  void _retryNextPage() {
    ref.invalidate(app_state.searchProvider(app_state.SearchPageKey(
      widget.searchQuery, _loadedPages + 1, source: widget.source,
    )));
    _loadNextPage();
  }

  void _resetSearchResults() {
    setState(() {
      _pageOneBooks.clear();
      _extraPageBooks.clear();
      _latestStreamUpdate = null;
      _loadedPages = 0;
      _einkPageIndex = 0;
      _reachedEnd = false;
      _paginationError = null;
      _paginationErrorDismissed = false;
    });
  }

  Future<void> _openManualChallenge(
    String url,
    app_state.SearchPageKey page1Key,
  ) async {
    final solved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ChallengeSolverPage(url: url),
      ),
    );
    if (solved == true && mounted) {
      _resetSearchResults();
      ref.invalidate(app_state.searchStreamProvider(page1Key));
    }
  }

  void _clearActiveFilters(app_state.SearchPageKey page1Key) {
    ref.read(app_state.selectedTypeState.notifier).state = 'All';
    ref.read(app_state.selectedSortState.notifier).state = 'Most Relevant';
    ref.read(app_state.selectedFileTypeState.notifier).state = 'All';
    ref.read(app_state.selectedLanguageState.notifier).state = 'All';
    ref.read(app_state.selectedYearState.notifier).state = 'All';
    ref.read(app_state.searchAuthorProvider.notifier).state = '';
    ref.read(app_state.searchPublisherProvider.notifier).state = '';
    MyLibraryDb.instance.savePreference('filterType', 'All');
    MyLibraryDb.instance.savePreference('filterSort', 'Most Relevant');
    MyLibraryDb.instance.savePreference('filterFileType', 'All');
    MyLibraryDb.instance.savePreference('filterLanguage', 'All');
    MyLibraryDb.instance.savePreference('filterYear', 'All');
    _resetSearchResults();
    ref.invalidate(app_state.searchStreamProvider(page1Key));
  }

  String _activeFiltersSummary(AppLocalizations l10n) {
    final parts = <String>[];
    final t = ref.watch(app_state.selectedTypeState);
    final s = ref.watch(app_state.selectedSortState);
    final ft = ref.watch(app_state.selectedFileTypeState);
    final lang = ref.watch(app_state.selectedLanguageState);
    final y = ref.watch(app_state.selectedYearState);
    final author = ref.watch(app_state.searchAuthorProvider);
    final pub = ref.watch(app_state.searchPublisherProvider);
    if (t != 'All') parts.add(LocalizedErrors.filterType(l10n, t));
    if (ft != 'All') parts.add(ft);
    if (lang != 'All') parts.add(LocalizedErrors.filterLanguage(l10n, lang));
    if (y != 'All') parts.add(LocalizedErrors.filterAllOrValue(l10n, y));
    if (s != 'Most Relevant') parts.add(LocalizedErrors.filterSort(l10n, s));
    if (author.isNotEmpty) parts.add('${l10n.author}: $author');
    if (pub.isNotEmpty) parts.add('${l10n.publisher}: $pub');
    return parts.join(' · ');
  }

  Widget _buildProviderStatusChips(
    BuildContext context,
    AppLocalizations l10n,
    SearchStreamUpdate? update,
    app_state.SearchPageKey page1Key, {
    bool einkMode = false,
  }) {
    if (update == null || update.providerStatuses.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final status in update.providerStatuses.values)
            _providerChip(
              context,
              l10n,
              status,
              page1Key,
              einkMode: einkMode,
            ),
        ],
      ),
    );
  }

  Widget _providerChip(
    BuildContext context,
    AppLocalizations l10n,
    ProviderSearchStatus status,
    app_state.SearchPageKey page1Key, {
    bool einkMode = false,
  }) {
    final (IconData icon, Color color, String label) = switch (status.phase) {
      ProviderSearchPhase.idle || ProviderSearchPhase.searching => (
          Icons.sync,
          einkMode ? Colors.black : Theme.of(context).colorScheme.secondary,
          '${status.displayName} · ${l10n.providerStatusSearching}',
        ),
      ProviderSearchPhase.completed => (
          Icons.check_circle_outline,
          einkMode ? Colors.black : Colors.green,
          '${status.displayName} · ${l10n.providerStatusResults(status.resultCount)}',
        ),
      ProviderSearchPhase.failed => (
          Icons.error_outline,
          einkMode ? Colors.black : Colors.orange,
          '${status.displayName} · ${l10n.providerStatusFailed}',
        ),
      ProviderSearchPhase.rateLimited => (
          Icons.hourglass_bottom,
          einkMode ? Colors.black : Colors.amber.shade800,
          '${status.displayName} · ${l10n.providerStatusRateLimited(status.retryAfter?.inSeconds ?? 60)}',
        ),
      ProviderSearchPhase.challengeRequired => (
          Icons.verified_user_outlined,
          einkMode ? Colors.black : Colors.deepOrange,
          '${status.displayName} · ${l10n.providerStatusChallenge}',
        ),
    };

    final radius = BorderRadius.circular(einkMode ? 4 : 12);
    final blockedUrl = status.blockedUrl;
    final canSolveManually =
        status.phase == ProviderSearchPhase.challengeRequired &&
            blockedUrl != null &&
            blockedUrl.isNotEmpty;

    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: einkMode ? Colors.white : color.withValues(alpha: 0.1),
        borderRadius: radius,
        border: Border.all(
          color: einkMode ? Colors.black : color.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          if (canSolveManually) ...[
            const SizedBox(width: 3),
            Icon(Icons.open_in_new, size: 11, color: color),
          ],
        ],
      ),
    );

    if (!canSolveManually) return chip;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: radius,
        onTap: () => _openManualChallenge(blockedUrl, page1Key),
        child: chip,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page1Key =
        app_state.SearchPageKey(widget.searchQuery, 1, source: widget.source);
    final firstPageStream = ref.watch(app_state.searchStreamProvider(page1Key));
    final l10n = AppLocalizations.of(context);
    final String capitalizedQuery = widget.searchQuery.capitalizeFirst;
    final filtersSummary = _activeFiltersSummary(l10n);
    final visibleBooks = _allBooks;
    final einkMode = ref.watch(app_state.einkModeProvider);
    final reduceAnimations = ref.watch(app_state.reduceAnimationsProvider);
    final volumeKeyPaging = ref.watch(app_state.volumeKeyPagingProvider);
    final hideCovers = ref.watch(app_state.einkHideCoversProvider);
    final fontScale = ref.watch(app_state.fontSizeScaleProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.resultsFor(capitalizedQuery)),
        titleTextStyle: Theme.of(context)
            .textTheme
            .titleLarge
            ?.copyWith(fontWeight: FontWeight.bold),
        backgroundColor: Theme.of(context).colorScheme.surface,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: DropdownButtonFormField<SearchProviderId>(
              key: const Key('search-source-selector'),
              initialValue: widget.source,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.searchSource,
                border: const OutlineInputBorder(),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              hint: Text(l10n.automaticSource),
              items: [
                DropdownMenuItem(value: null, child: Text(l10n.automaticSource)),
                const DropdownMenuItem(
                    value: SearchProviderId.annasArchive,
                    child: Text("Anna's Archive")),
                const DropdownMenuItem(
                    value: SearchProviderId.libgen,
                    child: Text('Library Genesis')),
                const DropdownMenuItem(
                    value: SearchProviderId.zlibrary,
                    child: Text('Z-Library')),
                const DropdownMenuItem(
                    value: SearchProviderId.haodoo,
                    child: Text('好读网')),
                const DropdownMenuItem(
                    value: SearchProviderId.kgbook,
                    child: Text('苦瓜书盘')),
                const DropdownMenuItem(
                    value: SearchProviderId.welib, child: Text('WeLib')),
              ],
              onChanged: widget.onSourceChanged,
            ),
          ),
        ),
      ),
      body: firstPageStream.when(
        data: (update) {
          final isComplete = update.isComplete;
          if (visibleBooks.isNotEmpty) {
            if (einkMode) {
              return _buildEinkPaginatedBody(
                context: context,
                l10n: l10n,
                update: update,
                isComplete: isComplete,
                visibleBooks: visibleBooks,
                filtersSummary: filtersSummary,
                page1Key: page1Key,
                hideCovers: hideCovers,
                fontScale: fontScale,
                volumeKeyPaging: volumeKeyPaging,
              );
            }
            final scrollView = Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: CustomScrollView(
                controller: _scrollController,
                slivers: <Widget>[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: TitleText(l10n.results)),
                              if (!isComplete && !reduceAnimations)
                                const Padding(
                                  padding: EdgeInsets.only(right: 6),
                                  child: SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                ),
                            ],
                          ),
                          if (update.resultSource.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                l10n.searchingOn(update.resultSource),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ),
                          if (filtersSummary.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      l10n.activeFiltersBar(filtersSummary),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _clearActiveFilters(page1Key),
                                    child: Text(l10n.clearFilters),
                                  ),
                                ],
                              ),
                            ),
                          _buildProviderStatusChips(
                            context,
                            l10n,
                            _latestStreamUpdate ?? update,
                            page1Key,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: visibleBooks.length,
                    itemBuilder: (context, index) {
                      final i = visibleBooks[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10.0),
                        child: BookInfoCard(
                          title: i.title,
                          author: i.author ?? "unknown",
                          publisher: i.publisher ?? "unknown",
                          thumbnail: i.thumbnail ?? '',
                          info: i.info ?? '',
                          link: i.link,
                          md5: i.md5,
                          source: i.source,
                          onClick: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (BuildContext context) {
                                  return BookInfoPage(url: i.link);
                                },
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                  if (_paginationError != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            if (!_paginationErrorDismissed)
                              Row(
                                key: const Key('pagination-error'),
                                children: [
                                  Expanded(
                                    child: Text((_paginationError is NetworkError
                                            ? _paginationError as NetworkError
                                            : NetworkError.fromException(
                                                _paginationError))
                                        .userMessage),
                                  ),
                                  IconButton(
                                    tooltip: l10n.close,
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => setState(() =>
                                        _paginationErrorDismissed = true),
                                  ),
                                ],
                              ),
                            TextButton(
                              onPressed: _retryNextPage,
                              child: Text(l10n.retry),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_fetchingNextPage)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: reduceAnimations
                              ? Text(l10n.loading)
                              : const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.5),
                                ),
                        ),
                      ),
                    ),
                  if (!_fetchingNextPage && !_reachedEnd && _paginationError == null)
                    const SliverToBoxAdapter(child: SizedBox(height: 54)),
                ],
              ),
            );
            if (!volumeKeyPaging) return scrollView;
            return KeyboardListener(
              focusNode: _keyboardFocusNode,
              autofocus: true,
              onKeyEvent: (event) {
                if (event is! KeyDownEvent) return;
                final key = event.logicalKey;
                if (key == LogicalKeyboardKey.audioVolumeDown ||
                    key == LogicalKeyboardKey.pageDown) {
                  _scrollViewportBy(1, animate: !reduceAnimations);
                } else if (key == LogicalKeyboardKey.audioVolumeUp ||
                    key == LogicalKeyboardKey.pageUp) {
                  _scrollViewportBy(-1, animate: !reduceAnimations);
                }
              },
              child: scrollView,
            );
          }

          if (!isComplete) {
            return _buildLoadingState(
              context,
              l10n,
              update,
              filtersSummary,
              page1Key,
              einkMode: einkMode,
              reduceAnimations: reduceAnimations,
            );
          }

          // No Results Found UI
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: SvgPicture.asset(
                      'assets/no_results.svg',
                      width: 200,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text(
                    l10n.noResultsFound,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: einkMode ? Colors.black : _kNoResultsTextColor,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (filtersSummary.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(l10n.activeFiltersBar(filtersSummary)),
                    TextButton(
                      onPressed: () => _clearActiveFilters(page1Key),
                      child: Text(l10n.clearFilters),
                    ),
                  ],
                  _buildProviderStatusChips(
                    context,
                    l10n,
                    update,
                    page1Key,
                    einkMode: einkMode,
                  ),
                ],
              ),
            ),
          );
        },
        error: (error, stackTrace) {
          return CustomErrorWidget(
            error: error,
            stackTrace: stackTrace,
            onRefresh: () {
              _resetSearchResults();
              // ignore: unused_result
              ref.refresh(app_state.searchStreamProvider(page1Key));
            },
          );
        },
        loading: () => _buildLoadingState(
          context,
          l10n,
          _latestStreamUpdate,
          filtersSummary,
          page1Key,
          einkMode: einkMode,
          reduceAnimations: reduceAnimations,
        ),
      ),
    );
  }

  Widget _buildEinkPaginatedBody({
    required BuildContext context,
    required AppLocalizations l10n,
    required SearchStreamUpdate update,
    required bool isComplete,
    required List<BookData> visibleBooks,
    required String filtersSummary,
    required app_state.SearchPageKey page1Key,
    required bool hideCovers,
    required double fontScale,
    required bool volumeKeyPaging,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const headerAndFooterReserve = 165.0;
        final approxItemHeight =
            (hideCovers ? 118.0 : 154.0) * fontScale.clamp(0.85, 1.5);
        final usableHeight =
            (constraints.maxHeight - headerAndFooterReserve).clamp(130.0, 2400.0);
        final itemsPerPage = math.max(1, (usableHeight / approxItemHeight).floor());
        final totalPages = math.max(1, (visibleBooks.length / itemsPerPage).ceil());
        final safePage = _einkPageIndex.clamp(0, totalPages - 1);
        final start = safePage * itemsPerPage;
        final end = math.min(start + itemsPerPage, visibleBooks.length);
        final pageBooks = visibleBooks.sublist(start, end);
        final canGoNext = safePage + 1 < totalPages ||
            (!_reachedEnd && isComplete && !_fetchingNextPage);

        final body = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: TitleText(l10n.results)),
                  if (!isComplete)
                    Text(
                      l10n.streamingSearching,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                ],
              ),
              if (update.resultSource.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    l10n.searchingOn(update.resultSource),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
              if (filtersSummary.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.activeFiltersBar(filtersSummary),
                          style: const TextStyle(fontSize: 12, color: Colors.black),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _clearActiveFilters(page1Key),
                        child: Text(l10n.clearFilters),
                      ),
                    ],
                  ),
                ),
              _buildProviderStatusChips(
                context,
                l10n,
                _latestStreamUpdate ?? update,
                page1Key,
                einkMode: true,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final i in pageBooks)
                        BookInfoCard(
                          title: i.title,
                          author: i.author ?? 'unknown',
                          publisher: i.publisher ?? 'unknown',
                          thumbnail: i.thumbnail ?? '',
                          info: i.info ?? '',
                          link: i.link,
                          md5: i.md5,
                          source: i.source,
                          onClick: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (BuildContext context) =>
                                    BookInfoPage(url: i.link),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
              if (_paginationError != null && !_paginationErrorDismissed)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.black, width: 1),
                    color: Colors.white,
                  ),
                  child: Row(
                    key: const Key('pagination-error'),
                    children: [
                      Expanded(
                        child: Text(
                          (_paginationError is NetworkError
                                  ? _paginationError as NetworkError
                                  : NetworkError.fromException(_paginationError))
                              .userMessage,
                          style: const TextStyle(fontSize: 12, color: Colors.black),
                        ),
                      ),
                      TextButton(
                        onPressed: _retryNextPage,
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Colors.black, width: 1.5)),
                ),
                child: Row(
                  children: [
                    OutlinedButton(
                      key: const Key('eink-prev-page'),
                      onPressed: safePage > 0 ? _goEinkPrevPage : null,
                      child: Text(l10n.einkPrevPage),
                    ),
                    Expanded(
                      child: Text(
                        l10n.einkPageIndicator(safePage + 1, totalPages),
                        key: const Key('eink-page-indicator'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('eink-next-page'),
                      onPressed: canGoNext ? () => _goEinkNextPage(totalPages) : null,
                      child: Text(_fetchingNextPage ? l10n.loading : l10n.einkNextPage),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        if (!volumeKeyPaging) return body;
        return KeyboardListener(
          focusNode: _keyboardFocusNode,
          autofocus: true,
          onKeyEvent: (event) {
            if (event is! KeyDownEvent) return;
            final key = event.logicalKey;
            if (key == LogicalKeyboardKey.audioVolumeDown ||
                key == LogicalKeyboardKey.pageDown) {
              _goEinkNextPage(totalPages);
            } else if (key == LogicalKeyboardKey.audioVolumeUp ||
                key == LogicalKeyboardKey.pageUp) {
              _goEinkPrevPage();
            }
          },
          child: body,
        );
      },
    );
  }

  Widget _buildLoadingState(
    BuildContext context,
    AppLocalizations l10n,
    SearchStreamUpdate? update,
    String filtersSummary,
    app_state.SearchPageKey page1Key, {
    bool einkMode = false,
    bool reduceAnimations = false,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding:
              const EdgeInsets.only(left: 10, right: 10, top: 10, bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TitleText(l10n.results),
              const SizedBox(height: 4),
              Text(
                l10n.streamingSearching,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: einkMode
                      ? Colors.black
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (filtersSummary.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.activeFiltersBar(filtersSummary),
                    style: TextStyle(
                      fontSize: 12,
                      color: einkMode ? Colors.black : null,
                    ),
                  ),
                ),
              _buildProviderStatusChips(
                context,
                l10n,
                update,
                page1Key,
                einkMode: einkMode,
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: (einkMode || reduceAnimations)
                ? Text(
                    l10n.streamingSearching,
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
                      strokeWidth: 3.0,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
