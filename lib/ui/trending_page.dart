// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/results_page.dart';
import 'extensions.dart';

import 'package:openlib/state/state.dart'
    show
        einkHideCoversProvider,
        einkModeProvider,
        enableFiltersState,
        getTrendingBooks,
        reduceAnimationsProvider;

class TrendingPage extends ConsumerWidget {
  const TrendingPage({super.key});

  final double imageHeight = 145;
  final double imageWidth = 105;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trendingBooks = ref.watch(getTrendingBooks);
    final einkMode = ref.watch(einkModeProvider);
    final hideCovers = einkMode && ref.watch(einkHideCoversProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);

    return trendingBooks.when(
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
                              final query = (item.searchQuery?.isNotEmpty == true)
                                  ? item.searchQuery!
                                  : (item.title ?? '');
                              return InkWell(
                                onTap: () {
                                  ref.read(enableFiltersState.notifier).state =
                                      false;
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
                              final query = (item.searchQuery?.isNotEmpty == true)
                                  ? item.searchQuery!
                                  : (item.title ?? '');
                              final coverUrl = item.thumbnail ?? '';

                              return InkWell(
                                onTap: () {
                                  ref.read(enableFiltersState.notifier).state =
                                      false;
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
                                            imageBuilder:
                                                (context, imageProvider) =>
                                                    Container(
                                              decoration: BoxDecoration(
                                                boxShadow: einkMode
                                                    ? null
                                                    : const [
                                                        BoxShadow(
                                                            color: Colors.grey,
                                                            spreadRadius: 0.1,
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
                                            ),
                                            errorWidget: (context, url, error) {
                                              return Container(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                  color: einkMode
                                                      ? Colors.white
                                                      : Colors.grey,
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
              // ignore: unused_result
              ref.refresh(getTrendingBooks);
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
        });
  }
}
