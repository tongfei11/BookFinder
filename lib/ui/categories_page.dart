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
import 'package:openlib/state/state.dart'
    show
        einkHideCoversProvider,
        einkModeProvider,
        enableFiltersState,
        getSubCategoryTypeList,
        reduceAnimationsProvider;
import 'package:openlib/ui/components/error_widget.dart';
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
    required bool einkMode,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: einkMode ? Colors.black : scheme.primary,
              ),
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
      final groups = [
        (
          l10n.platformWeRead,
          chineseCategories.where((c) => c.tag.startsWith('weread:')).toList(),
        ),
        (
          l10n.platformDouban,
          chineseCategories.where((c) => c.tag.startsWith('douban:')).toList(),
        ),
        (
          l10n.platformFanqie,
          chineseCategories.where((c) => c.tag.startsWith('fanqie:')).toList(),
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
                              label: _shortChineseTitle(category.title),
                              icon: category.icon,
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

class BookInfoCard extends StatelessWidget {
  const BookInfoCard({
    super.key,
    required this.title,
    required this.thumbnail,
    required this.info,
    required this.onClick,
    this.einkMode = false,
    this.hideCover = false,
  });

  final String title;
  final String thumbnail;
  final String info;
  final VoidCallback onClick;
  final bool einkMode;
  final bool hideCover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final coverRadius = BorderRadius.circular(einkMode ? 4 : 12);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onClick,
        child: SizedBox(
          height: hideCover ? null : 120,
          child: Row(
            children: [
              if (!hideCover)
                CachedNetworkImage(
                  height: 120,
                  width: 88,
                  imageUrl: thumbnail,
                  imageBuilder: (context, imageProvider) => Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.only(
                        topLeft: coverRadius.topLeft,
                        bottomLeft: coverRadius.bottomLeft,
                      ),
                      image: DecorationImage(
                        image: imageProvider,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  placeholder: (context, url) => Container(
                    color: einkMode
                        ? Colors.white
                        : scheme.surfaceContainerHighest,
                    height: 120,
                    width: 88,
                  ),
                  errorWidget: (context, url, error) => Container(
                    color: einkMode
                        ? Colors.white
                        : scheme.surfaceContainerHighest,
                    height: 120,
                    width: 88,
                    child: Center(
                      child: Icon(
                        Icons.image_rounded,
                        color: einkMode ? Colors.black : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(hideCover ? 14 : 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: einkMode ? Colors.black : scheme.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        info,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color:
                              einkMode ? Colors.black : scheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
  int _einkPageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final booksBasedOnGenre = ref.watch(getSubCategoryTypeList(widget.url));
    final einkMode = ref.watch(einkModeProvider);
    final hideCovers = einkMode && ref.watch(einkHideCoversProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
      ),
      body: booksBasedOnGenre.when(
        skipLoadingOnRefresh: false,
        data: (data) {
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

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                        physics: const ClampingScrollPhysics(),
                        itemCount: pageItems.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          thickness: 1,
                          color: Colors.black,
                        ),
                        itemBuilder: (context, index) {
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
                                    Container(
                                      width: 44,
                                      height: 62,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: Colors.black,
                                          width: 1,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: coverUrl.isNotEmpty
                                          ? CachedNetworkImage(
                                              imageUrl: coverUrl,
                                              httpHeaders: item.coverHeaders,
                                              fit: BoxFit.cover,
                                              placeholder: (_, __) =>
                                                  const SizedBox.shrink(),
                                              errorWidget: (_, __, ___) =>
                                                  const Center(
                                                child: Icon(
                                                  Icons.menu_book_outlined,
                                                  size: 18,
                                                  color: Colors.black,
                                                ),
                                              ),
                                            )
                                          : const Center(
                                              child: Icon(
                                                Icons.menu_book_outlined,
                                                size: 18,
                                                color: Colors.black,
                                              ),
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
                                          item.title ?? '',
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
                            onPressed: safePage > 0
                                ? () => setState(
                                    () => _einkPageIndex = safePage - 1)
                                : null,
                            child: Text(l10n.einkPrevPage),
                          ),
                          Expanded(
                            child: Text(
                              l10n.einkPageIndicator(safePage + 1, totalPages),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: safePage + 1 < totalPages
                                ? () => setState(
                                    () => _einkPageIndex = safePage + 1)
                                : null,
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

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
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
                            final query =
                                (item.searchQuery?.isNotEmpty == true)
                                    ? item.searchQuery!
                                    : (item.title ?? '');
                            final coverUrl = item.thumbnail ?? '';
                            final coverRadius =
                                BorderRadius.circular(einkMode ? 4 : 12);
                            return InkWell(
                              borderRadius: coverRadius,
                              onTap: () {
                                ref.read(enableFiltersState.notifier).state =
                                    false;
                                Navigator.push(context, MaterialPageRoute(
                                    builder: (BuildContext context) {
                                  return ResultPage(searchQuery: query);
                                }));
                              },
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.start,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (coverUrl.isNotEmpty)
                                    CachedNetworkImage(
                                      height: imageHeight,
                                      width: imageWidth,
                                      imageUrl: coverUrl,
                                      httpHeaders: item.coverHeaders,
                                      imageBuilder: (context, imageProvider) =>
                                          Container(
                                        decoration: BoxDecoration(
                                          border: einkMode
                                              ? Border.all(
                                                  color: Colors.black, width: 1)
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
                                      placeholder: (context, url) => Container(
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
                                      ),
                                      errorWidget: (context, url, error) =>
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
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    width: imageWidth,
                                    child: Text(
                                      item.title ?? '',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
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
            ],
          );
        },
        error: (error, _) {
          return CustomErrorWidget(
            error: error,
            stackTrace: StackTrace.empty,
            onRefresh: () {
              ref.invalidate(getSubCategoryTypeList(widget.url));
            },
          );
        },
        loading: () {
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
        },
      ),
    );
  }
}
