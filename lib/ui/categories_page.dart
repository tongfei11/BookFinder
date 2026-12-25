// Dart imports:
import 'dart:math' as math;

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/recommendations/locale_recommendations.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/goodreads.dart' show CategoryBookData;
import 'package:openlib/services/search_manager.dart' show SearchManager;
import 'package:openlib/state/state.dart'
    show
        einkHideCoversProvider,
        einkModeProvider,
        enableFiltersState,
        reduceAnimationsProvider,
        searchProviderToggles;
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/components/md3_transitions.dart';
import 'package:openlib/ui/results_page.dart';

class CategoryBook {
  final String title;
  final String thumbnail;
  final String tag;
  final String info;
  CategoryBook(
      {required this.title,
      required this.thumbnail,
      required this.tag,
      required this.info});
}

List<CategoryBook> categoriesTypeValues = [
  CategoryBook(
      info:
          "Timeless literary works often revered for their artistic merit and cultural significance.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/1%20classic.jpeg",
      title: "Classics",
      tag: "list/tag/classics"),
  CategoryBook(
      info:
          "Stories focused on romantic relationships, exploring love, passion, and emotional connections.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/2%20romance.jpeg",
      title: "Romance",
      tag: "list/tag/romance"),
  CategoryBook(
      info:
          "Narrative literature created from the imagination, not based on real events.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/3%20fiction.jpeg",
      title: "Fiction",
      tag: "list/tag/fiction"),
  CategoryBook(
      info:
          "Books targeted at teenage readers, addressing themes relevant to adolescence.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/4%20young%20adult.jpeg",
      title: "Young Adult",
      tag: "list/tag/young-adult"),
  CategoryBook(
      info:
          "A genre featuring magical elements, mythical creatures, and fantastical worlds.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/5%20fantasy%20book.jpeg",
      title: "Fantasy",
      tag: "list/tag/fantasy"),
  CategoryBook(
      info:
          "Literature that explores futuristic concepts, advanced technology, and space exploration.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/6%20science%20fiction.jpeg",
      title: "Science Fiction",
      tag: "list/tag/science-fiction"),
  CategoryBook(
      info:
          "Works based on factual information, including essays, biographies, and documentaries.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/7%20non%20fiction.jpeg",
      title: "Nonfiction",
      tag: "list/tag/non-fiction"),
  CategoryBook(
      info:
          "Books aimed at young readers, often with illustrations and simple narratives.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/8%20children.jpeg",
      title: "Children",
      tag: "list/tag/children"),
  CategoryBook(
      info:
          "Literature that examines past events, cultures, and significant historical figures.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/9%20history.jpeg",
      title: "History",
      tag: "list/tag/history"),
  CategoryBook(
      info:
          "Stories centered around suspenseful plots, often involving crime or puzzles to solve.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/10%20mystery.jpeg",
      title: "Mystery",
      tag: "list/tag/mystery"),
  CategoryBook(
      info:
          "Refers to the artwork and design that visually represents a book, influencing reader interest.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/11%20covers.jpeg",
      title: "Covers",
      tag: "list/tag/covers"),
  CategoryBook(
      info:
          "A genre designed to evoke fear, dread, or terror in the reader through suspenseful storytelling.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/12%20horror.jpeg",
      title: "Horror",
      tag: "list/tag/horror"),
  CategoryBook(
      info:
          "Novels set in a specific historical period, blending factual events with fictional characters.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/13%20historical%20fiction.jpeg",
      title: "Historical Fiction",
      tag: "list/tag/historical-fiction"),
  CategoryBook(
      info:
          "Often refers to critically acclaimed or popular books, usually categorized by rankings or awards.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/15%20best%20.jpeg",
      title: "Best",
      tag: "list/tag/best"),
  CategoryBook(
      info:
          "Refers to the names of books, which often reflect their themes or subject matter.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/16%20titles.jpeg",
      title: "Titles",
      tag: "list/tag/titles"),
  CategoryBook(
      info:
          "Books intended for readers aged 8-12, featuring age-appropriate themes and characters.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/17%20middle%20grade.jpeg",
      title: "Middle Grade",
      tag: "list/tag/middle-grade"),
  CategoryBook(
      info:
          "Stories that incorporate supernatural elements, including ghosts, vampires, and otherworldly beings.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/18%20paranormal.jpeg",
      title: "Paranormal",
      tag: "list/tag/paranormal"),
  CategoryBook(
      info:
          "A theme exploring the complexities and nuances of love in various forms and relationships.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/19%20love.jpeg",
      title: "Love",
      tag: "list/tag/love"),
  CategoryBook(
      info:
          "Literature that represents diverse sexual orientations and gender identities within the LGBTQ+ spectrum.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/20%20queer.jpeg",
      title: "Queer",
      tag: "list/tag/queer"),
  CategoryBook(
      info:
          "Works based on factual information, including essays, biographies, and documentaries.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/21%20nonfictino.jpeg",
      title: "Nonfiction",
      tag: "list/tag/nonfiction"),
  CategoryBook(
      info:
          "Novels combining romantic plots set against a historical backdrop.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/22%20historical%20romance.jpeg",
      title: "Historical Romance",
      tag: "list/tag/historical-romance"),
  CategoryBook(
      info:
          "Works set in modern times, often addressing current social issues and relatable characters.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/24%20contemporary.jpeg",
      title: "Contemporary",
      tag: "list/tag/contemporary"),
  CategoryBook(
      info:
          "A suspenseful genre focused on excitement, tension, and unexpected twists.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/25%20thriller.jpeg",
      title: "Thriller",
      tag: "list/tag/thriller"),
  CategoryBook(
      info:
          "Literature that explores women's experiences, perspectives, and empowerment.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/26%20women.jpeg",
      title: "Women",
      tag: "list/tag/women"),
  CategoryBook(
      info:
          "Nonfiction works detailing the life story of an individual, highlighting their achievements and challenges.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/27%20biography.jpeg",
      title: "Biography",
      tag: "list/tag/biography"),
  CategoryBook(
      info:
          "Inclusive literature representing the experiences of the lesbian, gay, bisexual, transgender, and queer community.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/28%20lgbtq.jpeg",
      title: "LGBTQ",
      tag: "list/tag/lgbtq"),
  CategoryBook(
      info:
          "A collection of related books that follow a common storyline or set of characters.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/29%20series%20.jpeg",
      title: "Series",
      tag: "list/tag/series"),
  CategoryBook(
      info:
          "Refers to prompts or contests encouraging creative thinking about book titles.",
      thumbnail:
          "https://raw.githubusercontent.com/Nav-jangra/images/refs/heads/main/30%20title%20chhallenge.jpeg",
      title: "Title Challenge",
      tag: "list/tag/title-challenge"),
];

class GenresPage extends ConsumerWidget {
  const GenresPage({super.key});

  String _shortChineseTitle(String raw) {
    final idx = raw.indexOf('·');
    if (idx >= 0 && idx + 1 < raw.length) {
      return raw.substring(idx + 1).trim();
    }
    return raw;
  }

  Widget _buildGridCard({
    required BuildContext context,
    required String label,
    required IconData icon,
    String? iconAsset,
    required bool einkMode,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = einkMode ? Colors.black : scheme.primary;
    final Widget leadingIcon = iconAsset != null
        ? Image.asset(
            iconAsset,
            width: 20,
            height: 20,
            color: tint,
            colorBlendMode: BlendMode.srcIn,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => Icon(icon, size: 20, color: tint),
          )
        : Icon(icon, size: 20, color: tint);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              leadingIcon,
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: einkMode ? Colors.black : scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final langCode = Localizations.localeOf(context).languageCode;
    final einkMode = ref.watch(einkModeProvider);

    if (langCode.toLowerCase().startsWith('zh')) {
      final enabledProviders = ref.watch(searchProviderToggles).valueOrNull ??
          SearchManager.defaultEnabledProviders;
      bool isVisible(ChineseGenreItem c) =>
          c.providerId == null || enabledProviders.contains(c.providerId);

      final groups = [
        (
          l10n.platformWeRead,
          chineseCategories
              .where((c) => c.tag.startsWith('weread:') && isVisible(c))
              .toList(),
        ),
        (
          l10n.platformDouban,
          chineseCategories
              .where((c) => c.tag.startsWith('douban:') && isVisible(c))
              .toList(),
        ),
        (
          l10n.platformFanqie,
          chineseCategories
              .where((c) => c.tag.startsWith('fanqie:') && isVisible(c))
              .toList(),
        ),
        (
          '轻小说',
          chineseCategories
              .where((c) =>
                  (c.tag.startsWith('wenku8:') ||
                      c.tag.startsWith('sfacg:') ||
                      c.tag.startsWith('copymanga:') ||
                      c.tag.startsWith('novelia:')) &&
                  isVisible(c))
              .toList(),
        ),
        (
          '更多网文',
          chineseCategories
              .where((c) =>
                  (c.tag.startsWith('jjwxc:') ||
                      c.tag.startsWith('n17k:') ||
                      c.tag.startsWith('qimao:') ||
                      c.tag.startsWith('zongheng:')) &&
                  isVisible(c))
              .toList(),
        ),
        (
          '书源推荐',
          chineseCategories
              .where((c) => c.tag.startsWith('home:') && isVisible(c))
              .toList(),
        ),
      ];

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in groups)
              if (group.$2.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
                  child: Text(
                    group.$1,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: einkMode ? Colors.black : scheme.primary,
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 10.0;
                    final colWidth = (constraints.maxWidth - gap) / 2;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final category in group.$2)
                          SizedBox(
                            width: colWidth,
                            height: 52,
                            child: _buildGridCard(
                              context: context,
                              label: (group.$1 == '轻小说' ||
                                      group.$1 == '更多网文' ||
                                      group.$1 == '书源推荐')
                                  ? category.title.split('·').first.trim()
                                  : _shortChineseTitle(category.title),
                              icon: category.icon,
                              iconAsset: category.iconAsset,
                              einkMode: einkMode,
                              onTap: () {
                                final baseName =
                                    category.title.split('·').first.trim();
                                final isRec =
                                    category.tag.startsWith('home:') ||
                                        category.tag == 'wenku8:heat';
                                final displayTitle = isRec
                                    ? '$baseName · 推荐'
                                    : ((group.$1 == '轻小说' ||
                                            group.$1 == '更多网文' ||
                                            group.$1 == '书源推荐')
                                        ? baseName
                                        : category.title);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CategoryListingPage(
                                      url: category.tag,
                                      title: displayTitle,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
          ],
        ),
      );
    }

    final categories = categoriesTypeValues;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: 52,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final category = categories[index];
        return _buildGridCard(
          context: context,
          label: category.title,
          icon: Icons.auto_stories_outlined,
          einkMode: einkMode,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CategoryListingPage(
                  url: category.tag,
                  title: category.title,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class CategoryListingPage extends ConsumerStatefulWidget {
  const CategoryListingPage(
      {super.key, required this.url, required this.title});
  final String url;
  final String title;

  @override
  ConsumerState<CategoryListingPage> createState() =>
      _CategoryListingPageState();
}

class _CategoryListingPageState extends ConsumerState<CategoryListingPage> {
  static const double imageHeight = 148;
  static const double imageWidth = 105;
  static const int _pageSize = 20;

  int _einkPageIndex = 0;
  late String _activeUrl;
  final ScrollController _scrollController = ScrollController();

  final List<CategoryBookData> _items = <CategoryBookData>[];
  final Set<String> _seenTitles = <String>{};
  int _nextPage = 0;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  Object? _error;
  int _loadGeneration = 0;

  static const _noveliaModes = <({String tag, String label})>[
    (tag: 'novelia:hot', label: '热门'),
    (tag: 'novelia:wenku', label: '文库更新'),
  ];

  static const _sfacgModes = <({String tag, String label})>[
    (tag: 'sfacg:month', label: '月票榜'),
    (tag: 'sfacg:reward', label: '打赏榜'),
    (tag: 'sfacg:sales', label: '热销榜'),
  ];

  List<({String tag, String label})> get _activeModeOptions {
    if (widget.url.startsWith('novelia:')) return _noveliaModes;
    if (widget.url.startsWith('sfacg:')) return _sfacgModes;
    return const [];
  }

  String _modeLabel(String tag) {
    for (final m in _activeModeOptions) {
      if (m.tag == tag) return m.label;
    }
    return _activeModeOptions.isNotEmpty ? _activeModeOptions.first.label : '';
  }

  @override
  void initState() {
    super.initState();
    _activeUrl = widget.url;
    _scrollController.addListener(_onScroll);
    _reload();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoadingMore || !_hasMore) return;
    final pos = _scrollController.position;
    if (pos.extentAfter < 360) {
      _loadNextPage();
    }
  }

  Future<void> _reload() async {
    final gen = ++_loadGeneration;
    setState(() {
      _items.clear();
      _seenTitles.clear();
      _nextPage = 0;
      _hasMore = true;
      _error = null;
      _isInitialLoading = true;
      _isLoadingMore = false;
      _einkPageIndex = 0;
    });
    await _loadNextPage(generation: gen);
  }

  Future<void> _loadNextPage({int? generation}) async {
    final gen = generation ?? _loadGeneration;
    if (!_hasMore && _items.isNotEmpty) return;
    if (_isLoadingMore) return;

    final maxItems = maxItemsForCategoryTag(_activeUrl);
    if (_items.length >= maxItems) {
      if (mounted && gen == _loadGeneration) {
        setState(() {
          _hasMore = false;
          _isInitialLoading = false;
          _isLoadingMore = false;
        });
      }
      return;
    }

    if (mounted && gen == _loadGeneration && !_isInitialLoading) {
      setState(() => _isLoadingMore = true);
    }

    try {
      final result = await fetchCategoryPageForTag(
        _activeUrl,
        page: _nextPage,
        pageSize: _pageSize,
      );
      if (!mounted || gen != _loadGeneration) return;

      var added = 0;
      for (final item in result.items) {
        if (_items.length >= maxItems) break;
        final key = (item.title ?? '').trim().toLowerCase();
        if (key.isNotEmpty && !_seenTitles.add(key)) continue;
        _items.add(item);
        added++;
      }

      setState(() {
        _nextPage += 1;
        _isInitialLoading = false;
        _isLoadingMore = false;
        _error = null;
        _hasMore = result.hasMore && added > 0 && _items.length < maxItems;
      });
    } catch (e) {
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _isInitialLoading = false;
        _isLoadingMore = false;
        if (_items.isEmpty) {
          _error = e;
        } else {
          _hasMore = false;
        }
      });
    }
  }

  bool get _showRankBadge =>
      !_activeUrl.startsWith('home:') &&
      _activeUrl != 'wenku8:heat' &&
      _activeUrl != 'novelia:wenku';

  Widget _rankBadge(
    int rank, {
    required bool einkMode,
    required ColorScheme scheme,
    bool compact = false,
  }) {
    final isTop3 = rank <= 3;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 4 : 6,
        vertical: compact ? 1 : 2,
      ),
      decoration: BoxDecoration(
        color: einkMode
            ? Colors.white
            : (isTop3 ? scheme.primary : Colors.black.withValues(alpha: 0.72)),
        borderRadius: BorderRadius.circular(einkMode ? 3 : 6),
        border: einkMode ? Border.all(color: Colors.black, width: 1) : null,
      ),
      child: Text(
        '$rank',
        style: TextStyle(
          fontSize: compact ? 9.5 : 10.5,
          fontWeight: FontWeight.w700,
          height: 1.1,
          color: einkMode
              ? Colors.black
              : (isTop3 ? scheme.onPrimary : Colors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final modeOptions = _activeModeOptions;
    final einkMode = ref.watch(einkModeProvider);
    final hideCovers = einkMode && ref.watch(einkHideCoversProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (modeOptions.isNotEmpty)
            PopupMenuButton<String>(
              key: const Key('ranking-mode-switcher'),
              tooltip: '切换榜单',
              initialValue: _activeUrl,
              onSelected: (nextTag) {
                if (nextTag != _activeUrl) {
                  _activeUrl = nextTag;
                  _reload();
                }
              },
              itemBuilder: (_) => [
                for (final mode in modeOptions)
                  PopupMenuItem<String>(
                    value: mode.tag,
                    child: Row(
                      children: [
                        if (_activeUrl == mode.tag)
                          Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: einkMode ? Colors.black : scheme.primary,
                          )
                        else
                          const SizedBox(width: 18),
                        const SizedBox(width: 8),
                        Text(mode.label),
                      ],
                    ),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _modeLabel(_activeUrl),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: einkMode ? Colors.black : scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.arrow_drop_down_rounded,
                      size: 20,
                      color: einkMode ? Colors.black : scheme.primary,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      body: Md3ListSwitcher(
        switchKey: '$_activeUrl-${_isInitialLoading ? "loading" : "ready"}',
        noMotion: einkMode || reduceAnimations,
        horizontal: true,
        child: Builder(
          builder: (context) {
          if (_isInitialLoading) {
            if (einkMode || reduceAnimations) {
              return Center(
                child: Text(
                  AppLocalizations.of(context).loading,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: einkMode ? Colors.black : null,
                  ),
                ),
              );
            }
            return Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  color: scheme.primary,
                  strokeCap: StrokeCap.round,
                ),
              ),
            );
          }

          if (_error != null && _items.isEmpty) {
            return CustomErrorWidget(
              error: _error!,
              stackTrace: StackTrace.empty,
              onRefresh: _reload,
            );
          }

          final data = _items;
          if (data.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 44,
                      color: einkMode ? Colors.black : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '暂无可加载的推荐内容',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '该站点可能临时限流、需要代理或暂不可用',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                            einkMode ? Colors.black87 : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.tonalIcon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('重试'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (einkMode) {
            return LayoutBuilder(
              builder: (context, constraints) {
                const footerReserve = 62.0;
                final rowHeight = hideCovers ? 68.0 : 80.0;
                final usableHeight = (constraints.maxHeight - footerReserve)
                    .clamp(130.0, 2400.0);
                final perPage = math.max(1, (usableHeight / rowHeight).floor());
                final totalPages = math.max(1, (data.length / perPage).ceil());
                final safePage = _einkPageIndex.clamp(0, totalPages - 1);
                final start = safePage * perPage;
                final end = math.min(start + perPage, data.length);
                final pageItems = data.sublist(start, end);

                Future<void> goPrevPage() async {
                  if (safePage > 0) {
                    setState(() => _einkPageIndex = safePage - 1);
                  }
                }

                Future<void> goNextPage() async {
                  if (_isLoadingMore) return;
                  if (safePage + 1 < totalPages) {
                    setState(() => _einkPageIndex = safePage + 1);
                  } else if (_hasMore) {
                    final prevLen = _items.length;
                    await _loadNextPage();
                    if (mounted && _items.length > prevLen) {
                      setState(() => _einkPageIndex = safePage + 1);
                    }
                  }
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v < -150) {
                            goNextPage();
                          } else if (v > 150) {
                            goPrevPage();
                          }
                        },
                        onVerticalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v < -150) {
                            goNextPage();
                          } else if (v > 150) {
                            goPrevPage();
                          }
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: pageItems.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            thickness: 1,
                            color: Colors.black,
                          ),
                          itemBuilder: (context, index) {
                            final rank = start + index + 1;
                            final item = pageItems[index];
                            final query = (item.searchQuery?.isNotEmpty == true)
                                ? item.searchQuery!
                                : (item.title ?? '');
                            final coverUrl = item.thumbnail ?? '';
                            return InkWell(
                              onTap: () {
                                ref.read(enableFiltersState.notifier).state =
                                    false;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ResultPage(searchQuery: query),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                                child: Row(
                                  children: [
                                    if (!hideCovers) ...[
                                      SizedBox(
                                        width: 44,
                                        height: 62,
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Container(
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                border: Border.all(
                                                  color: Colors.black,
                                                  width: 1,
                                                ),
                                              ),
                                              clipBehavior: Clip.antiAlias,
                                              child: coverUrl.isNotEmpty
                                                  ? CachedNetworkImage(
                                                      imageUrl: coverUrl,
                                                      httpHeaders:
                                                          item.coverHeaders,
                                                      fit: BoxFit.cover,
                                                      placeholder: (_, __) =>
                                                          const SizedBox
                                                              .shrink(),
                                                      errorWidget:
                                                          (_, __, ___) =>
                                                              const Center(
                                                        child: Icon(
                                                          Icons
                                                              .menu_book_outlined,
                                                          size: 18,
                                                          color: Colors.black,
                                                        ),
                                                      ),
                                                    )
                                                  : const Center(
                                                      child: Icon(
                                                        Icons
                                                            .menu_book_outlined,
                                                        size: 18,
                                                        color: Colors.black,
                                                      ),
                                                    ),
                                            ),
                                            if (_showRankBadge)
                                              Positioned(
                                                right: 2,
                                                bottom: 2,
                                                child: _rankBadge(
                                                  rank,
                                                  einkMode: true,
                                                  scheme: scheme,
                                                  compact: true,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (hideCovers && _showRankBadge)
                                                ? '$rank. ${item.title ?? ''}'
                                                : (item.title ?? ''),
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black,
                                            ),
                                            maxLines: hideCovers ? 1 : 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (item.author != null &&
                                              item.author!.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              item.author!,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.black87,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(
                          top: BorderSide(color: Colors.black, width: 1.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          OutlinedButton(
                            onPressed: safePage > 0 ? goPrevPage : null,
                            child: Text(l10n.einkPrevPage),
                          ),
                          Expanded(
                            child: Text(
                              _isLoadingMore
                                  ? l10n.loading
                                  : '第 ${safePage + 1} 页',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: _isLoadingMore
                                ? null
                                : ((safePage + 1 < totalPages || _hasMore)
                                    ? goNextPage
                                    : null),
                            child: Text(l10n.einkNextPage),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          }

          final hasAnyCover =
              data.any((item) => (item.thumbnail ?? '').trim().isNotEmpty);

          return RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (!hasAnyCover)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    sliver: SliverList.separated(
                      itemCount: data.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                      itemBuilder: (context, index) {
                        final item = data[index];
                        final rank = index + 1;
                        final query = (item.searchQuery?.isNotEmpty == true)
                            ? item.searchQuery!
                            : (item.title ?? '');
                        return InkWell(
                          onTap: () {
                            ref.read(enableFiltersState.notifier).state = false;
                            Navigator.push(context, MaterialPageRoute(
                                builder: (BuildContext context) {
                              return ResultPage(searchQuery: query);
                            }));
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 11),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_showRankBadge) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: _rankBadge(
                                      rank,
                                      einkMode: einkMode,
                                      scheme: scheme,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title ?? '',
                                        style:
                                            theme.textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: scheme.onSurface,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (item.author != null &&
                                          item.author!.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          item.author!,
                                          style:
                                              theme.textTheme.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                else
                  SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12.0,
                      crossAxisSpacing: 12.0,
                      mainAxisExtent: 206,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) {
                        final item = data[index];
                        final rank = index + 1;
                        final query = (item.searchQuery?.isNotEmpty == true)
                            ? item.searchQuery!
                            : (item.title ?? '');
                        final coverUrl = item.thumbnail ?? '';
                        final coverRadius =
                            BorderRadius.circular(einkMode ? 4 : 12);
                        return InkWell(
                          borderRadius: coverRadius,
                          onTap: () {
                            ref.read(enableFiltersState.notifier).state = false;
                            Navigator.push(context, MaterialPageRoute(
                                builder: (BuildContext context) {
                              return ResultPage(searchQuery: query);
                            }));
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: imageHeight,
                                width: imageWidth,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (coverUrl.isNotEmpty)
                                      CachedNetworkImage(
                                        height: imageHeight,
                                        width: imageWidth,
                                        imageUrl: coverUrl,
                                        httpHeaders: item.coverHeaders,
                                        imageBuilder:
                                            (context, imageProvider) =>
                                                Container(
                                          decoration: BoxDecoration(
                                            border: einkMode
                                                ? Border.all(
                                                    color: Colors.black,
                                                    width: 1)
                                                : Border.all(
                                                    color: scheme.outlineVariant
                                                        .withValues(alpha: 0.4),
                                                    width: 1),
                                            borderRadius: coverRadius,
                                            image: DecorationImage(
                                              image: imageProvider,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ),
                                        placeholder: (context, url) =>
                                            Container(
                                          decoration: BoxDecoration(
                                            borderRadius: coverRadius,
                                            color: einkMode
                                                ? Colors.white
                                                : scheme
                                                    .surfaceContainerHighest,
                                            border: einkMode
                                                ? Border.all(
                                                    color: Colors.black,
                                                    width: 1)
                                                : null,
                                          ),
                                          height: imageHeight,
                                          width: imageWidth,
                                        ),
                                        errorWidget: (context, url, error) =>
                                            Container(
                                          decoration: BoxDecoration(
                                            borderRadius: coverRadius,
                                            color: einkMode
                                                ? Colors.white
                                                : scheme
                                                    .surfaceContainerHighest,
                                            border: einkMode
                                                ? Border.all(
                                                    color: Colors.black,
                                                    width: 1)
                                                : null,
                                          ),
                                          height: imageHeight,
                                          width: imageWidth,
                                          child: Center(
                                            child: Icon(
                                              Icons.menu_book_outlined,
                                              color: einkMode
                                                  ? Colors.black
                                                  : scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        decoration: BoxDecoration(
                                          borderRadius: coverRadius,
                                          color: einkMode
                                              ? Colors.white
                                              : scheme.surfaceContainerHighest,
                                          border: einkMode
                                              ? Border.all(
                                                  color: Colors.black, width: 1)
                                              : null,
                                        ),
                                        height: imageHeight,
                                        width: imageWidth,
                                        child: Center(
                                          child: Icon(
                                            Icons.book_outlined,
                                            color: einkMode
                                                ? Colors.black
                                                : scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    if (_showRankBadge)
                                      Positioned(
                                        right: 5,
                                        bottom: 5,
                                        child: _rankBadge(
                                          rank,
                                          einkMode: einkMode,
                                          scheme: scheme,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: imageWidth,
                                child: Text(
                                  item.title ?? '',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: einkMode
                                        ? Colors.black
                                        : scheme.onSurface,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                      childCount: data.length,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    child: Center(
                      child: _isLoadingMore
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!reduceAnimations)
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: scheme.primary,
                                    ),
                                  ),
                                const SizedBox(width: 8),
                                Text(
                                  '正在加载更多…',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            )
                          : _hasMore
                              ? TextButton(
                                  onPressed: _loadNextPage,
                                  child: const Text('加载更多'),
                                )
                              : Text(
                                  '已显示全部 ${data.length} 本',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      ),
    );
  }
}
