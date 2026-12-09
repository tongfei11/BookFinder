// Flutter imports:
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/recommendations/locale_recommendations.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/ui/extensions.dart';
import 'package:openlib/ui/results_page.dart';
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/state/state.dart'
    show
        einkHideCoversProvider,
        einkModeProvider,
        enableFiltersState,
        getSubCategoryTypeList,
        reduceAnimationsProvider;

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final langCode = Localizations.localeOf(context).languageCode;
    final einkMode = ref.watch(einkModeProvider);
    final hideCovers = einkMode && ref.watch(einkHideCoversProvider);

    if (langCode.toLowerCase().startsWith('zh')) {
      return Scaffold(
        body: Padding(
          padding: const EdgeInsets.only(left: 5, right: 5, top: 10),
          child: CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: const EdgeInsets.only(left: 5, right: 5, top: 10),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (BuildContext context, int index) {
                      final category = chineseCategories[index];
                      return InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (BuildContext context) {
                                return CategoryListingPage(
                                  url: category.tag,
                                  title: category.title,
                                );
                              },
                            ),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          decoration: BoxDecoration(
                            color: einkMode
                                ? Colors.white
                                : Theme.of(context)
                                    .colorScheme
                                    .tertiaryContainer,
                            borderRadius: BorderRadius.circular(einkMode ? 4 : 8),
                            border: einkMode
                                ? Border.all(color: Colors.black, width: 1)
                                : null,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                category.icon,
                                size: 30,
                                color: einkMode
                                    ? Colors.black
                                    : Theme.of(context).colorScheme.secondary,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      category.title,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: einkMode
                                            ? Colors.black
                                            : Theme.of(context)
                                                .colorScheme
                                                .tertiary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      category.subtitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: einkMode
                                            ? Colors.black
                                            : Theme.of(context)
                                                .textTheme
                                                .headlineMedium
                                                ?.color,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: einkMode ? Colors.black : null,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    childCount: chineseCategories.length,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final categories = categoriesTypeValues;
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.only(left: 5, right: 5, top: 10),
        child: CustomScrollView(
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.only(left: 5, right: 5, top: 10),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (BuildContext context, int index) {
                    final category = categories[index];
                    return BookInfoCard(
                      title: category.title,
                      thumbnail: category.thumbnail,
                      info: category.info,
                      einkMode: einkMode,
                      hideCover: hideCovers,
                      onClick: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (BuildContext context) {
                              return CategoryListingPage(
                                url: category.tag,
                                title: category.title,
                              );
                            },
                          ),
                        );
                      },
                    );
                  },
                  childCount: categories.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BookInfoCard extends StatelessWidget {
  const BookInfoCard(
      {super.key,
      required this.title,
      required this.thumbnail,
      required this.info,
      required this.onClick,
      this.einkMode = false,
      this.hideCover = false});

  final String title;
  final String thumbnail;
  final String info;
  final VoidCallback onClick;
  final bool einkMode;
  final bool hideCover;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onClick,
      child: Container(
        width: double.infinity,
        height: hideCover ? null : 120,
        constraints: hideCover ? const BoxConstraints(minHeight: 88) : null,
        decoration: BoxDecoration(
          color: einkMode ? Colors.white : null,
          borderRadius: BorderRadius.circular(einkMode ? 4 : 5),
          border: einkMode ? Border.all(color: Colors.black, width: 1) : null,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            if (!hideCover)
              CachedNetworkImage(
                height: 120,
                width: 90,
                imageUrl: thumbnail,
                imageBuilder: (context, imageProvider) => Container(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.circular(5)),
                    image: DecorationImage(
                      image: imageProvider,
                      fit: BoxFit.fill,
                    ),
                  ),
                ),
                placeholder: (context, url) => Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: einkMode ? Colors.white : "#F8C0C8".toColor(),
                    border: einkMode
                        ? Border.all(color: Colors.black, width: 1)
                        : null,
                  ),
                  height: 120,
                  width: 90,
                ),
                errorWidget: (context, url, error) {
                  return Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      color: einkMode ? Colors.white : "#F8C0C8".toColor(),
                      border: einkMode
                          ? Border.all(color: Colors.black, width: 1)
                          : null,
                    ),
                    height: 120,
                    width: 90,
                    child: Center(
                      child: Icon(
                        Icons.image_rounded,
                        color: einkMode ? Colors.black : null,
                      ),
                    ),
                  );
                },
              ),
            Expanded(
                child: Padding(
              padding: EdgeInsets.all(hideCover ? 10 : 5),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: einkMode
                            ? Colors.black
                            : Theme.of(context).colorScheme.tertiary,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                    Text(
                      info,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: einkMode
                            ? Colors.black
                            : Theme.of(context).textTheme.headlineMedium?.color,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ))
          ],
        ),
      ),
    );
  }
}

class CategoryListingPage extends ConsumerWidget {
  const CategoryListingPage(
      {super.key, required this.url, required this.title});
  final double imageHeight = 145;
  final double imageWidth = 105;
  final String url;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booksBasedOnGenre = ref.watch(getSubCategoryTypeList(url));
    final einkMode = ref.watch(einkModeProvider);
    final hideCovers = einkMode && ref.watch(einkHideCoversProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);

    return Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: Text(title),
          titleTextStyle: Theme.of(context).textTheme.displayLarge,
        ),
        body: booksBasedOnGenre.when(
            skipLoadingOnRefresh: false,
            data: (data) {
              return Padding(
                padding: const EdgeInsets.only(left: 5, right: 5, top: 10),
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.all(5),
                      sliver: hideCovers
                          ? SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (BuildContext context, int index) {
                                  final item = data[index];
                                  final query =
                                      (item.searchQuery?.isNotEmpty == true)
                                          ? item.searchQuery!
                                          : (item.title ?? '');
                                  return InkWell(
                                    onTap: () {
                                      ref
                                          .read(enableFiltersState.notifier)
                                          .state = false;
                                      Navigator.push(context, MaterialPageRoute(
                                          builder: (BuildContext context) {
                                        return ResultPage(searchQuery: query);
                                      }));
                                    },
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(
                                            color: Colors.black, width: 1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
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
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (item.author != null &&
                                              item.author!.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              item.author!,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.black,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                                childCount: data.length,
                              ),
                            )
                          : SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 10.0,
                                crossAxisSpacing: 13.0,
                                mainAxisExtent: 205,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (BuildContext context, int index) {
                                  final item = data[index];
                                  final query =
                                      (item.searchQuery?.isNotEmpty == true)
                                          ? item.searchQuery!
                                          : (item.title ?? '');
                                  final coverUrl = item.thumbnail ?? '';
                                  return InkWell(
                                    onTap: () {
                                      ref
                                          .read(enableFiltersState.notifier)
                                          .state = false;
                                      Navigator.push(context, MaterialPageRoute(
                                          builder: (BuildContext context) {
                                        return ResultPage(searchQuery: query);
                                      }));
                                    },
                                    child: SizedBox(
                                      width: double.infinity,
                                      height: double.infinity,
                                      child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.start,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            if (coverUrl.isNotEmpty)
                                              CachedNetworkImage(
                                                height: imageHeight,
                                                width: imageWidth,
                                                imageUrl: coverUrl,
                                                httpHeaders: item.coverHeaders,
                                                imageBuilder: (context,
                                                        imageProvider) =>
                                                    Container(
                                                  decoration: BoxDecoration(
                                                    boxShadow: einkMode
                                                        ? null
                                                        : const [
                                                            BoxShadow(
                                                                color:
                                                                    Colors.grey,
                                                                spreadRadius:
                                                                    0.1,
                                                                blurRadius: 1)
                                                          ],
                                                    border: einkMode
                                                        ? Border.all(
                                                            color: Colors.black,
                                                            width: 1)
                                                        : null,
                                                    borderRadius:
                                                        const BorderRadius.all(
                                                            Radius.circular(5)),
                                                    image: DecorationImage(
                                                      image: imageProvider,
                                                      fit: BoxFit.fill,
                                                    ),
                                                  ),
                                                ),
                                                placeholder: (context, url) =>
                                                    Container(
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            5),
                                                    color: einkMode
                                                        ? Colors.white
                                                        : "#E3E8E9".toColor(),
                                                    border: einkMode
                                                        ? Border.all(
                                                            color: Colors.black,
                                                            width: 1)
                                                        : null,
                                                  ),
                                                  height: imageHeight,
                                                  width: imageWidth,
                                                ),
                                                errorWidget:
                                                    (context, url, error) {
                                                  return Container(
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              5),
                                                      color: einkMode
                                                          ? Colors.white
                                                          : Colors.grey,
                                                      border: einkMode
                                                          ? Border.all(
                                                              color:
                                                                  Colors.black,
                                                              width: 1)
                                                          : null,
                                                    ),
                                                    height: imageHeight,
                                                    width: imageWidth,
                                                    child: Center(
                                                      child: Icon(
                                                        Icons.image_rounded,
                                                        color: einkMode
                                                            ? Colors.black
                                                            : null,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              )
                                            else
                                              Container(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                  color: einkMode
                                                      ? Colors.white
                                                      : "#E3E8E9".toColor(),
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
                                                    Icons.book_outlined,
                                                    color: einkMode
                                                        ? Colors.black
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 4),
                                              child: SizedBox(
                                                width: imageWidth,
                                                child: Text(
                                                  item.title ?? '',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .displayMedium,
                                                  maxLines: 2,
                                                ),
                                              ),
                                            ),
                                          ]),
                                    ),
                                  );
                                },
                                childCount: data.length,
                              ),
                            ),
                    ),
                  ],
                ),
              );
            },
            error: (error, _) {
              return CustomErrorWidget(
                error: error,
                stackTrace: StackTrace.empty,
                onRefresh: () {
                  ref.invalidate(getSubCategoryTypeList(url));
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
                width: 25,
                height: 25,
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.secondary,
                  strokeCap: StrokeCap.round,
                ),
              ));
            }));
  }
}
