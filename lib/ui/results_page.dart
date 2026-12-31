// Dart imports:
import 'dart:async';
import 'dart:math' as math;

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/core/book_models.dart' show BookData;
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/state/state.dart' as app_state;
import 'package:openlib/ui/book_info_page.dart';
import 'package:openlib/ui/challenge_solver_page.dart';
import 'package:openlib/ui/components/book_card_widget.dart';
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/components/md3_search_bar.dart';
import 'package:openlib/ui/components/md3_transitions.dart';

extension StringExtension on String {
  String get capitalizeFirst {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}

/// Maps a [BookData] item back to its [SearchProviderId] for instant
/// client-side source tab filtering.
SearchProviderId? providerIdForBook(BookData book) {
  final source = (book.source ?? '').trim().toLowerCase();
  if (source == 'z-library' || source == 'zlibrary') {
    return SearchProviderId.zlibrary;
  }
  if (source == 'library genesis' || source == 'libgen') {
    return SearchProviderId.libgen;
  }
  if (source == '好读网' || source == 'haodoo') {
    return SearchProviderId.haodoo;
  }
  if (source == '苦瓜书盘' || source == 'kgbook') {
    return SearchProviderId.kgbook;
  }
  if (source == '爱下电子书' || source == 'ixdzs8') {
    return SearchProviderId.ixdzs8;
  }
  if (source == '雅书' || source == 'yabook') {
    return SearchProviderId.yabook;
  }
  if (source == 'welib') {
    return SearchProviderId.welib;
  }
  if (source == 'copymanga 轻小说' || source == 'copymanga') {
    return SearchProviderId.copymanga;
  }
  if (source == '轻小说机翻机器人' || source == 'novelia') {
    return SearchProviderId.novelia;
  }
  if (source == '轻小说文库' || source == 'wenku8') {
    return SearchProviderId.wenku8;
  }
  if (source == 'sf轻小说' || source == 'sfacg') {
    return SearchProviderId.sfacg;
  }
  if (source == '哔哩轻小说' || source == 'linovelib') {
    return SearchProviderId.linovelib;
  }
  if (source == '笔趣阁' ||
      source == '新笔趣阁' ||
      source == '第八中文网' ||
      source == '笔趣屋' ||
      source == 'xbiqugeinfo' ||
      source == 'd8zw' ||
      source == 'fsshu') {
    return SearchProviderId.xbiqugeInfo;
  }
  if (source == '全本小说网' || source == 'quanben') {
    return SearchProviderId.quanben;
  }
  if (source == '顶点小说' || source == 'dingdian888') {
    return SearchProviderId.dingdian888;
  }
  if (source == '速读谷' || source == 'sudugu') {
    return SearchProviderId.sudugu;
  }
  if (source == '书海阁' || source == 'shuhaige') {
    return SearchProviderId.shuhaige;
  }

  final lowerLink = book.link.toLowerCase();
  final lowerMd5 = book.md5.toLowerCase();
  if (lowerMd5.startsWith('copymanga:') ||
      lowerLink.contains('mangacopy.com') ||
      lowerLink.contains('copy202601.com') ||
      lowerLink.contains('2026copy.com')) {
    return SearchProviderId.copymanga;
  }
  if (lowerMd5.startsWith('novelia:') || lowerLink.contains('novelia.cc')) {
    return SearchProviderId.novelia;
  }
  if (lowerMd5.startsWith('wenku8:') || lowerLink.contains('wenku8.ywy.moe')) {
    return SearchProviderId.wenku8;
  }
  if (lowerMd5.startsWith('sfacg:') || lowerLink.contains('sfacg.com')) {
    return SearchProviderId.sfacg;
  }
  if (lowerMd5.startsWith('linovelib:') || lowerLink.contains('linovelib.com')) {
    return SearchProviderId.linovelib;
  }
  if (lowerMd5.startsWith('xbiqugeinfo:') ||
      lowerMd5.startsWith('d8zw:') ||
      lowerMd5.startsWith('fsshu:') ||
      lowerLink.contains('xbiquge.info') ||
      lowerLink.contains('d8zw.com') ||
      lowerLink.contains('fsshu.com')) {
    return SearchProviderId.xbiqugeInfo;
  }
  if (lowerMd5.startsWith('quanben:') || lowerLink.contains('quanben.io')) {
    return SearchProviderId.quanben;
  }
  if (lowerMd5.startsWith('dingdian888:') ||
      lowerLink.contains('dingdian888.com')) {
    return SearchProviderId.dingdian888;
  }
  if (lowerMd5.startsWith('sudugu:') || lowerLink.contains('sudugu.cc')) {
    return SearchProviderId.sudugu;
  }
  if (lowerMd5.startsWith('shuhaige:') || lowerLink.contains('shuhaige.net')) {
    return SearchProviderId.shuhaige;
  }
  if (lowerLink.contains('haodoo.net')) return SearchProviderId.haodoo;
  if (lowerLink.contains('kgbook.com')) return SearchProviderId.kgbook;
  if (lowerLink.contains('ixdzs8.com')) return SearchProviderId.ixdzs8;
  if (lowerLink.contains('yabook.blog') || lowerLink.contains('yabook.org')) {
    return SearchProviderId.yabook;
  }
  if (lowerLink.contains('welib') || lowerLink.contains('/md5/')) {
    return SearchProviderId.welib;
  }
  if (lowerLink.contains('ads.php?md5=')) return SearchProviderId.libgen;
  if (lowerLink.contains('/book/')) return SearchProviderId.zlibrary;
  return null;
}

/// Search results with clickable source filter chips (`全部` + each site) and
/// automatic pagination / E-Ink paging.
class ResultPage extends ConsumerStatefulWidget {
  const ResultPage({
    super.key,
    required this.searchQuery,
    this.initialSource,
  });

  final String searchQuery;
  final SearchProviderId? initialSource;

  @override
  ConsumerState<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends ConsumerState<ResultPage> {
  final _scrollController = ScrollController();
  late final TextEditingController _queryController;

  bool _tabsExpanded = false;
  late SearchProviderId? _querySource = widget.initialSource;
  late SearchProviderId? _selectedTab = widget.initialSource;
  int _einkPageIndex = 0;

  final List<BookData> _pageOneBooks = [];
  final List<BookData> _extraPageBooks = [];
  SearchStreamUpdate? _latestStreamUpdate;
  ProviderSubscription<AsyncValue<SearchStreamUpdate>>? _streamSub;
  final Map<SearchProviderId, DateTime> _rateLimitDeadlines = {};
  final Map<SearchProviderId, ProviderSearchStatus> _statusOverrides = {};
  final Set<SearchProviderId> _autoRetriedRateLimited = {};
  Timer? _rateLimitTimer;

  List<BookData> get _allBooks => [..._pageOneBooks, ..._extraPageBooks];

  int _loadedPages = 0;
  bool _fetchingNextPage = false;
  Object? _paginationError;
  bool _paginationErrorDismissed = false;
  bool _reachedEnd = false;

  app_state.SearchPageKey get _page1Key =>
      app_state.SearchPageKey(widget.searchQuery, 1, source: _querySource);

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.searchQuery);
    _scrollController.addListener(_onScroll);
    _subscribeToStream();
  }

  void _submitEditedQuery() {
    final next = _queryController.text.trim();
    if (next.isEmpty || next == widget.searchQuery.trim()) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultPage(
          searchQuery: next,
          initialSource: _querySource,
        ),
      ),
    );
  }

  void _subscribeToStream() {
    _streamSub?.close();
    final key = _page1Key;
    _streamSub = ref.listenManual(
      app_state.searchStreamProvider(key),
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
            for (final id in _canonicalSources) {
              final st = update.providerStatuses[id.name];
              if (st?.phase == ProviderSearchPhase.rateLimited &&
                  !_rateLimitDeadlines.containsKey(id) &&
                  !_autoRetriedRateLimited.contains(id) &&
                  !_statusOverrides.containsKey(id)) {
                final delay = st?.retryAfter ?? const Duration(seconds: 15);
                _rateLimitDeadlines[id] = DateTime.now().add(delay);
              }
            }
          });
          _ensureRateLimitTimer();
        }
      },
      fireImmediately: true,
    );
  }

  void _ensureRateLimitTimer() {
    if (_rateLimitDeadlines.isEmpty) {
      _rateLimitTimer?.cancel();
      _rateLimitTimer = null;
      return;
    }
    _rateLimitTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _rateLimitTimer?.cancel();
        _rateLimitTimer = null;
        return;
      }
      final now = DateTime.now();
      final ready = <SearchProviderId>[];
      for (final entry in _rateLimitDeadlines.entries) {
        if (!now.isBefore(entry.value)) {
          ready.add(entry.key);
        }
      }
      for (final id in ready) {
        _rateLimitDeadlines.remove(id);
        unawaited(_retryRateLimitedProvider(id));
      }
      if (_rateLimitDeadlines.isEmpty) {
        _rateLimitTimer?.cancel();
        _rateLimitTimer = null;
      }
      if (mounted) setState(() {});
    });
  }

  Future<void> _retryRateLimitedProvider(SearchProviderId id) async {
    if (!mounted || !_autoRetriedRateLimited.add(id)) return;
    setState(() {
      _statusOverrides[id] = ProviderSearchStatus(
        providerId: id.name,
        displayName: _shortSourceLabel(id),
        phase: ProviderSearchPhase.searching,
      );
    });

    final singleKey =
        app_state.SearchPageKey(widget.searchQuery, 1, source: id);
    ref.invalidate(app_state.searchProvider(singleKey));
    try {
      final books = await ref.read(app_state.searchProvider(singleKey).future);
      if (!mounted) return;
      setState(() {
        final seenKeys = <String>{
          for (final b in _allBooks)
            b.md5.trim().isNotEmpty ? b.md5.trim().toLowerCase() : b.link,
        };
        for (final book in books) {
          final key = book.md5.trim().isNotEmpty
              ? book.md5.trim().toLowerCase()
              : book.link;
          if (seenKeys.add(key)) {
            _pageOneBooks.add(book);
          }
        }
        _statusOverrides[id] = ProviderSearchStatus(
          providerId: id.name,
          displayName: _shortSourceLabel(id),
          phase: ProviderSearchPhase.completed,
          resultCount: books.length,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusOverrides[id] = ProviderSearchStatus(
          providerId: id.name,
          displayName: _shortSourceLabel(id),
          phase: ProviderSearchPhase.failed,
          error: e,
        );
      });
    }
  }

  @override
  void dispose() {
    _rateLimitTimer?.cancel();
    _streamSub?.close();
    _queryController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  static const _canonicalSources = [
    SearchProviderId.zlibrary,
    SearchProviderId.libgen,
    SearchProviderId.haodoo,
    SearchProviderId.kgbook,
    SearchProviderId.ixdzs8,
    SearchProviderId.welib,
    SearchProviderId.yabook,
    SearchProviderId.wenku8,
    SearchProviderId.copymanga,
    SearchProviderId.sfacg,
    SearchProviderId.novelia,
    SearchProviderId.linovelib,
    SearchProviderId.xbiqugeInfo,
    SearchProviderId.quanben,
    SearchProviderId.dingdian888,
    SearchProviderId.sudugu,
    SearchProviderId.shuhaige,
  ];

  static String _shortSourceLabel(SearchProviderId id) {
    switch (id) {
      case SearchProviderId.zlibrary:
        return 'Z-Library';
      case SearchProviderId.libgen:
        return 'LibGen';
      case SearchProviderId.haodoo:
        return '好读网';
      case SearchProviderId.kgbook:
        return '苦瓜书盘';
      case SearchProviderId.ixdzs8:
        return '爱下电子书';
      case SearchProviderId.welib:
        return 'WeLib';
      case SearchProviderId.yabook:
        return '雅书';
      case SearchProviderId.copymanga:
        return 'CopyManga';
      case SearchProviderId.sfacg:
        return 'SF轻小说';
      case SearchProviderId.novelia:
        return 'Novelia';
      case SearchProviderId.wenku8:
        return '轻小说文库';
      case SearchProviderId.linovelib:
        return '哔哩轻小说';
      case SearchProviderId.xbiqugeInfo:
        return '笔趣阁';
      case SearchProviderId.quanben:
        return '全本小说网';
      case SearchProviderId.dingdian888:
        return '顶点小说';
      case SearchProviderId.sudugu:
        return '速读谷';
      case SearchProviderId.shuhaige:
        return '书海阁';
    }
  }

  List<BookData> _filteredBooks(SearchProviderId? tab) {
    if (tab == null) return _allBooks;
    return [
      for (final b in _allBooks)
        if (providerIdForBook(b) == tab) b,
    ];
  }

  void _switchQuerySource(SearchProviderId? nextQuerySource,
      SearchProviderId? nextSelectedTab) {
    setState(() {
      _querySource = nextQuerySource;
      _selectedTab = nextSelectedTab;
      _pageOneBooks.clear();
      _extraPageBooks.clear();
      _latestStreamUpdate = null;
      _loadedPages = 0;
      _einkPageIndex = 0;
      _reachedEnd = false;
      _paginationError = null;
      _paginationErrorDismissed = false;
    });
    _subscribeToStream();
  }

  void _onAllTabTapped() {
    if (_querySource != null) {
      _switchQuerySource(null, null);
    } else if (_selectedTab != null) {
      setState(() {
        _selectedTab = null;
        _einkPageIndex = 0;
      });
    }
  }

  void _onProviderTabTapped(
    SearchProviderId id,
    ProviderSearchStatus? status,
  ) {
    final blockedUrl = status?.blockedUrl;
    if (status?.phase == ProviderSearchPhase.challengeRequired &&
        blockedUrl != null &&
        blockedUrl.isNotEmpty) {
      _openManualChallenge(blockedUrl);
      return;
    }
    if (_querySource != null && _querySource != id) {
      _switchQuerySource(id, id);
      return;
    }
    setState(() {
      _selectedTab = id;
      _einkPageIndex = 0;
    });
  }

  void _goEinkPrevPage() {
    if (_einkPageIndex > 0) {
      setState(() => _einkPageIndex -= 1);
    }
  }

  Future<void> _goEinkNextPage(int totalPages, List<BookData> visible) async {
    if (_einkPageIndex + 1 < totalPages) {
      setState(() => _einkPageIndex += 1);
      return;
    }
    if (!_fetchingNextPage &&
        !_reachedEnd &&
        (_latestStreamUpdate?.isComplete ?? true)) {
      final prevCount = visible.length;
      await _loadNextPage();
      if (mounted && _filteredBooks(_selectedTab).length > prevCount) {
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
    final fetchSource = _selectedTab ?? _querySource;
    try {
      final nextPage = await ref.read(app_state
          .searchProvider(app_state.SearchPageKey(widget.searchQuery, page,
              source: fetchSource))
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
      widget.searchQuery,
      _loadedPages + 1,
      source: _selectedTab ?? _querySource,
    )));
    _loadNextPage();
  }

  void _resetSearchResults() {
    _rateLimitTimer?.cancel();
    _rateLimitTimer = null;
    setState(() {
      _pageOneBooks.clear();
      _extraPageBooks.clear();
      _latestStreamUpdate = null;
      _rateLimitDeadlines.clear();
      _statusOverrides.clear();
      _autoRetriedRateLimited.clear();
      _loadedPages = 0;
      _einkPageIndex = 0;
      _reachedEnd = false;
      _paginationError = null;
      _paginationErrorDismissed = false;
    });
  }

  Future<void> _openManualChallenge(String url) async {
    final solved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ChallengeSolverPage(url: url),
      ),
    );
    if (solved == true && mounted) {
      final key = _page1Key;
      _resetSearchResults();
      ref.invalidate(app_state.searchStreamProvider(key));
    }
  }

  void _clearActiveFilters() {
    ref.read(app_state.selectedTypeState.notifier).state = 'All';
    ref.read(app_state.selectedSortState.notifier).state = 'Most Relevant';
    ref.read(app_state.selectedFileTypeState.notifier).state = 'All';
    ref.read(app_state.selectedLanguageState.notifier).state = 'All';
    ref.read(app_state.searchAuthorProvider.notifier).state = '';
    MyLibraryDb.instance.savePreference('filterType', 'All');
    MyLibraryDb.instance.savePreference('filterSort', 'Most Relevant');
    MyLibraryDb.instance.savePreference('filterFileType', 'All');
    MyLibraryDb.instance.savePreference('filterLanguage', 'All');
    final key = _page1Key;
    _resetSearchResults();
    ref.invalidate(app_state.searchStreamProvider(key));
  }

  String _activeFiltersSummary(AppLocalizations l10n) {
    final parts = <String>[];
    final t = ref.watch(app_state.selectedTypeState);
    final s = ref.watch(app_state.selectedSortState);
    final ft = ref.watch(app_state.selectedFileTypeState);
    final lang = ref.watch(app_state.selectedLanguageState);
    final author = ref.watch(app_state.searchAuthorProvider);
    if (t != 'All') parts.add(LocalizedErrors.filterType(l10n, t));
    if (ft != 'All') parts.add(ft);
    if (lang != 'All') parts.add(LocalizedErrors.filterLanguage(l10n, lang));
    if (s != 'Most Relevant') parts.add(LocalizedErrors.filterSort(l10n, s));
    if (author.isNotEmpty) parts.add('${l10n.author}: $author');
    return parts.join(' · ');
  }

  List<SearchProviderId> _tabsToShow(SearchStreamUpdate? update) {
    final enabled = ref.watch(app_state.searchProviderToggles).valueOrNull ??
        SearchManager.defaultEnabledProviders;
    final included = <SearchProviderId>{...enabled};
    if (update != null) {
      for (final id in _canonicalSources) {
        if (update.providerStatuses.containsKey(id.name)) {
          included.add(id);
        }
      }
    }
    if (widget.initialSource != null) {
      included.add(widget.initialSource!);
    }
    if (_querySource != null) {
      included.add(_querySource!);
    }
    return [for (final id in _canonicalSources) if (included.contains(id)) id];
  }

  Widget _buildSourceTabsStrip(
    BuildContext context,
    AppLocalizations l10n,
    SearchStreamUpdate? update, {
    required bool einkMode,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final tabs = _tabsToShow(update);
    final totalCount = _allBooks.length;
    final allLabel = totalCount > 0
        ? '${l10n.allSourcesTab} · $totalCount'
        : l10n.allSourcesTab;

    final chips = <Widget>[
      ChoiceChip(
        key: const Key('source-tab-all'),
        label: Text(allLabel),
        selected: _selectedTab == null,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => _onAllTabTapped(),
      ),
      for (final id in tabs)
        _buildProviderFilterChip(
          context,
          l10n,
          id,
          update?.providerStatuses[id.name],
          scheme: scheme,
          einkMode: einkMode,
        ),
    ];

    if (_tabsExpanded) {
      return Padding(
        key: const Key('result-source-tabs'),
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
                key: const Key('source-tabs-expand-toggle'),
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
      key: const Key('result-source-tabs'),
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
              key: const Key('source-tabs-expand-toggle'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.expand_more_rounded, size: 20),
              tooltip: '展开全部书源',
              onPressed: () => setState(() => _tabsExpanded = true),
            ),
        ],
      ),
    );
  }

  Widget _buildProviderFilterChip(
    BuildContext context,
    AppLocalizations l10n,
    SearchProviderId id,
    ProviderSearchStatus? rawStatus, {
    required ColorScheme scheme,
    required bool einkMode,
  }) {
    final status = _statusOverrides[id] ?? rawStatus;
    final baseName = _shortSourceLabel(id);
    final localCount = _filteredBooks(id).length;
    final isSelected = _selectedTab == id;

    String label = baseName;
    Widget? avatar;

    if (status != null) {
      switch (status.phase) {
        case ProviderSearchPhase.idle:
        case ProviderSearchPhase.searching:
          label = '$baseName · ${l10n.providerStatusSearching}';
          break;
        case ProviderSearchPhase.completed:
          label = '$baseName · $localCount';
          break;
        case ProviderSearchPhase.challengeRequired:
          label = '$baseName · ${l10n.providerStatusChallenge}';
          avatar = Icon(
            Icons.verified_user_outlined,
            size: 15,
            color: einkMode ? Colors.black : Colors.deepOrange,
          );
          break;
        case ProviderSearchPhase.rateLimited:
          final deadline = _rateLimitDeadlines[id];
          final sec = deadline != null
              ? deadline.difference(DateTime.now()).inSeconds.clamp(1, 999)
              : (status.retryAfter?.inSeconds ?? 15);
          label = '$baseName · ${sec}s';
          avatar = Icon(
            Icons.hourglass_bottom,
            size: 15,
            color: einkMode ? Colors.black : Colors.amber.shade800,
          );
          break;
        case ProviderSearchPhase.failed:
          label = '$baseName · ${l10n.providerStatusFailed}';
          avatar = Icon(
            Icons.error_outline,
            size: 15,
            color: einkMode ? Colors.black : scheme.error,
          );
          break;
      }
    } else if (localCount > 0) {
      label = '$baseName · $localCount';
    }

    return ChoiceChip(
      key: Key('source-tab-${id.name}'),
      avatar: avatar,
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => _onProviderTabTapped(id, status),
    );
  }

  Widget _buildActiveFiltersBar(
    AppLocalizations l10n,
    ColorScheme scheme,
    String filtersSummary, {
    required bool einkMode,
  }) {
    if (filtersSummary.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.activeFiltersBar(filtersSummary),
              style: TextStyle(
                fontSize: 12,
                color: einkMode ? Colors.black : scheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: _clearActiveFilters,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(l10n.clearFilters),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySelectedSource(
    AppLocalizations l10n,
    ThemeData theme,
    SearchProviderId selectedId,
  ) {
    final name = _shortSourceLabel(selectedId);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.noResultsInSource(name),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: _onAllTabTapped,
              child: Text(l10n.showAllResults),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page1Key = _page1Key;
    final firstPageStream = ref.watch(app_state.searchStreamProvider(page1Key));
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filtersSummary = _activeFiltersSummary(l10n);
    final einkMode = ref.watch(app_state.einkModeProvider);
    final reduceAnimations = ref.watch(app_state.reduceAnimationsProvider);
    final hideCovers = ref.watch(app_state.einkHideCoversProvider);
    final fontScale = MediaQuery.textScalerOf(context).scale(1.0);
    final currentUpdate = firstPageStream.valueOrNull ?? _latestStreamUpdate;
    final visibleBooks = _filteredBooks(_selectedTab);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Md3eSearchBar(
            textFieldKey: const Key('results-editable-search-input'),
            controller: _queryController,
            hintText: l10n.searchHint,
            einkMode: einkMode,
            height: 44,
            onSubmitted: (_) => _submitEditedQuery(),
            trailing: IconButton(
              icon: Icon(
                Icons.arrow_forward_rounded,
                size: 20,
                color: einkMode ? Colors.black : scheme.primary,
              ),
              tooltip: '搜索',
              onPressed: _submitEditedQuery,
            ),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSourceTabsStrip(
            context,
            l10n,
            currentUpdate,
            einkMode: einkMode,
          ),
          _buildActiveFiltersBar(
            l10n,
            scheme,
            filtersSummary,
            einkMode: einkMode,
          ),
          Expanded(
            child: firstPageStream.when(
              data: (update) {
                final isComplete = update.isComplete;
                if (visibleBooks.isNotEmpty) {
                  if (einkMode) {
                    return _buildEinkPaginatedBody(
                      context: context,
                      l10n: l10n,
                      isComplete: isComplete,
                      visibleBooks: visibleBooks,
                      hideCovers: hideCovers,
                      fontScale: fontScale,
                    );
                  }
                  return Md3ListSwitcher(
                    switchKey: _selectedTab?.name ?? 'all',
                    noMotion: einkMode || reduceAnimations,
                    horizontal: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: CustomScrollView(
                        controller: _scrollController,
                        slivers: <Widget>[
                          if (!isComplete && !reduceAnimations)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: LinearProgressIndicator(
                                  minHeight: 2,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                          SliverList.builder(
                            itemCount: visibleBooks.length,
                            itemBuilder: (context, index) {
                              final i = visibleBooks[index];
                              final heroKey = '${i.link}#$index';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10.0),
                                child: BookInfoCard(
                                  format: i.format,
                                  title: i.title,
                                  author: i.author ?? 'unknown',
                                  publisher: i.publisher ?? 'unknown',
                                  thumbnail: i.thumbnail ?? '',
                                  info: i.info ?? '',
                                  link: i.link,
                                  md5: i.md5,
                                  source: i.source,
                                  heroKey: heroKey,
                                  onClick: () {
                                    Navigator.push(
                                      context,
                                      md3DetailPageRoute(
                                        noMotion: einkMode || reduceAnimations,
                                        builder: (_) => BookInfoPage(
                                          url: i.link,
                                          preview: i,
                                          heroKey: heroKey,
                                        ),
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
                                    Card(
                                      color: scheme.errorContainer,
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            12, 6, 4, 6),
                                        child: Row(
                                          key: const Key('pagination-error'),
                                          children: [
                                            Expanded(
                                              child: Text(
                                                (_paginationError
                                                            is NetworkError
                                                        ? _paginationError
                                                            as NetworkError
                                                        : NetworkError
                                                            .fromException(
                                                                _paginationError))
                                                    .userMessage,
                                                style: TextStyle(
                                                  color:
                                                      scheme.onErrorContainer,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: l10n.close,
                                              icon: Icon(Icons.close_rounded,
                                                  color:
                                                      scheme.onErrorContainer),
                                              onPressed: () => setState(() =>
                                                  _paginationErrorDismissed =
                                                      true),
                                            ),
                                          ],
                                        ),
                                      ),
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
                                    : SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: scheme.primary,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        if (!_fetchingNextPage &&
                            !_reachedEnd &&
                            _paginationError == null)
                          const SliverToBoxAdapter(child: SizedBox(height: 54)),
                      ],
                    ),
                    ),
                  );
                }

                if (_selectedTab != null && _allBooks.isNotEmpty) {
                  final selectedStatus =
                      update.providerStatuses[_selectedTab!.name];
                  final stillSearching = !isComplete &&
                      (selectedStatus == null ||
                          selectedStatus.phase ==
                              ProviderSearchPhase.searching);
                  if (!stillSearching) {
                    return _buildEmptySelectedSource(
                      l10n,
                      theme,
                      _selectedTab!,
                    );
                  }
                }

                if (!isComplete) {
                  return _buildLoadingState(
                    context,
                    l10n,
                    einkMode: einkMode,
                    reduceAnimations: reduceAnimations,
                  );
                }

                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: einkMode
                                ? Colors.white
                                : scheme.surfaceContainerHighest,
                            border: einkMode
                                ? Border.all(color: Colors.black, width: 1.5)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.search_off_rounded,
                            size: 42,
                            color: einkMode
                                ? Colors.black
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          l10n.noResultsFound,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: einkMode
                                ? Colors.black
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        if (filtersSummary.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _clearActiveFilters,
                            child: Text(l10n.clearFilters),
                          ),
                        ],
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
                einkMode: einkMode,
                reduceAnimations: reduceAnimations,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEinkPaginatedBody({
    required BuildContext context,
    required AppLocalizations l10n,
    required bool isComplete,
    required List<BookData> visibleBooks,
    required bool hideCovers,
    required double fontScale,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const footerReserve = 64.0;
        final approxItemHeight = hideCovers
            ? 84.0 * fontScale.clamp(0.9, 1.35)
            : 96.0;
        final usableHeight =
            (constraints.maxHeight - footerReserve).clamp(130.0, 2400.0);
        final itemsPerPage =
            math.max(1, (usableHeight / approxItemHeight).floor());
        final totalPages =
            math.max(1, (visibleBooks.length / itemsPerPage).ceil());
        final safePage = _einkPageIndex.clamp(0, totalPages - 1);
        final start = safePage * itemsPerPage;
        final end = math.min(start + itemsPerPage, visibleBooks.length);
        final pageBooks = visibleBooks.sublist(start, end);
        final canGoNext = safePage + 1 < totalPages ||
            (!_reachedEnd && isComplete && !_fetchingNextPage);

        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragEnd: (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v < -150 && canGoNext) {
                      _goEinkNextPage(totalPages, visibleBooks);
                    } else if (v > 150 && safePage > 0) {
                      _goEinkPrevPage();
                    }
                  },
                  onVerticalDragEnd: (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v < -150 && canGoNext) {
                      _goEinkNextPage(totalPages, visibleBooks);
                    } else if (v > 150 && safePage > 0) {
                      _goEinkPrevPage();
                    }
                  },
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final i in pageBooks)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: BookInfoCard(
                              format: i.format,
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
                                  md3DetailPageRoute(
                                    noMotion: true,
                                    builder: (_) => BookInfoPage(
                                      url: i.link,
                                      preview: i,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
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
                                  : NetworkError.fromException(
                                      _paginationError))
                              .userMessage,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black),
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
                  border:
                      Border(top: BorderSide(color: Colors.black, width: 1.5)),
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
                      onPressed: canGoNext
                          ? () => _goEinkNextPage(totalPages, visibleBooks)
                          : null,
                      child: Text(
                          _fetchingNextPage ? l10n.loading : l10n.einkNextPage),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoadingState(
    BuildContext context,
    AppLocalizations l10n, {
    bool einkMode = false,
    bool reduceAnimations = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: (einkMode || reduceAnimations)
          ? Text(
              l10n.streamingSearching,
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
                strokeWidth: 3.0,
              ),
            ),
    );
  }
}
