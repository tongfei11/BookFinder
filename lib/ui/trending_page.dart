// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart'
    show
        einkHideCoversProvider,
        einkModeProvider,
        enableFiltersState,
        getTrendingBooks,
        reduceAnimationsProvider;
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/results_page.dart';

class TrendingPage extends ConsumerWidget {
  const TrendingPage({super.key});

  final double imageHeight = 148;
  final double imageWidth = 105;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final trendingBooks = ref.watch(getTrendingBooks);
    final einkMode = ref.watch(einkModeProvider);
    final hideCovers = einkMode && ref.watch(einkHideCoversProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);

    return trendingBooks.when(
      skipLoadingOnRefresh: false,
      data: (data) {
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
              sliver: hideCovers
                  ? SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) {
                          final item = data[index];
                          final query = (item.searchQuery?.isNotEmpty == true)
                              ? item.searchQuery!
                              : (item.title ?? '');
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                ref.read(enableFiltersState.notifier).state =
                                    false;
                                Navigator.push(context, MaterialPageRoute(
                                    builder: (BuildContext context) {
                                  return ResultPage(searchQuery: query);
                                }));
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                        mainAxisSpacing: 12.0,
                        crossAxisSpacing: 12.0,
                        mainAxisExtent: 206,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) {
                          final item = data[index];
                          final query = (item.searchQuery?.isNotEmpty == true)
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
          ],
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
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              color: scheme.primary,
              strokeCap: StrokeCap.round,
            ),
          ),
        );
      },
    );
  }
}
