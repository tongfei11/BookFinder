// Dart imports:
import 'dart:math' as math;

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
        lowSpecModeProvider,
        reduceAnimationsProvider;
import 'package:openlib/ui/components/error_widget.dart';
import 'package:openlib/ui/results_page.dart';

class TrendingPage extends ConsumerStatefulWidget {
  const TrendingPage({super.key});

  @override
  ConsumerState<TrendingPage> createState() => _TrendingPageState();
}

class _TrendingPageState extends ConsumerState<TrendingPage> {
  static const double _imageHeight = 148;
  static const double _imageWidth = 105;
  int _einkPageIndex = 0;

  void _openQuery(BuildContext context, String query) {
    ref.read(enableFiltersState.notifier).state = false;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ResultPage(searchQuery: query)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final trendingBooks = ref.watch(getTrendingBooks);
    final einkMode = ref.watch(einkModeProvider);
    final lowSpecMode = ref.watch(lowSpecModeProvider);
    final flatRender = einkMode || lowSpecMode;
    final hideCovers = flatRender && ref.watch(einkHideCoversProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final noMotion = flatRender || reduceAnimations;

    return trendingBooks.when(
      skipLoadingOnRefresh: false,
      data: (data) {
        if (flatRender) {
          return LayoutBuilder(
            builder: (context, constraints) {
              const footerReserve = 62.0;
              final rowHeight = hideCovers ? 68.0 : 80.0;
              final usableHeight =
                  (constraints.maxHeight - footerReserve).clamp(130.0, 2400.0);
              final perPage = math.max(1, (usableHeight / rowHeight).floor());
              final totalPages = math.max(1, (data.length / perPage).ceil());
              final safePage = _einkPageIndex.clamp(0, totalPages - 1);
              final start = safePage * perPage;
              final end = math.min(start + perPage, data.length);
              final pageItems = data.sublist(start, end);

              void goPrevPage() {
                if (safePage > 0) {
                  setState(() => _einkPageIndex = safePage - 1);
                }
              }

              void goNextPage() {
                if (safePage + 1 < totalPages) {
                  setState(() => _einkPageIndex = safePage + 1);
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
                          final item = pageItems[index];
                          final query = (item.searchQuery?.isNotEmpty == true)
                              ? item.searchQuery!
                              : (item.title ?? '');
                          final coverUrl = item.thumbnail ?? '';
                          return InkWell(
                            onTap: () => _openQuery(context, query),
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
                                        borderRadius: flatRender
                                            ? BorderRadius.zero
                                            : BorderRadius.circular(4),
                                        border: Border.all(
                                          color: Colors.black,
                                          width: 1,
                                        ),
                                      ),
                                      clipBehavior: flatRender
                                          ? Clip.none
                                          : Clip.antiAlias,
                                      child: coverUrl.isNotEmpty
                                          ? CachedNetworkImage(
                                              imageUrl: coverUrl,
                                              memCacheWidth:
                                                  lowSpecMode ? 44 : 88,
                                              memCacheHeight:
                                                  lowSpecMode ? 62 : 124,
                                              fadeInDuration: Duration.zero,
                                              fadeOutDuration: Duration.zero,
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
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Colors.black, width: 1.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        OutlinedButton(
                          key: const Key('trending-eink-prev'),
                          onPressed: safePage > 0
                              ? () => setState(() => _einkPageIndex = safePage - 1)
                              : null,
                          child: Text(l10n.einkPrevPage),
                        ),
                        Expanded(
                          child: Text(
                            l10n.einkPageIndicator(safePage + 1, totalPages),
                            key: const Key('trending-eink-page-indicator'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        OutlinedButton(
                          key: const Key('trending-eink-next'),
                          onPressed: safePage + 1 < totalPages
                              ? () => setState(() => _einkPageIndex = safePage + 1)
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

        return RefreshIndicator(
          onRefresh: () => ref.refresh(getTrendingBooks.future),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 14.0,
                    crossAxisSpacing: 12.0,
                    mainAxisExtent: 204,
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
                        onTap: () => _openQuery(context, query),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (coverUrl.isNotEmpty)
                              CachedNetworkImage(
                                height: _imageHeight,
                                width: _imageWidth,
                                memCacheWidth: (_imageWidth * 2).round(),
                                memCacheHeight: (_imageHeight * 2).round(),
                                fadeInDuration: noMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 200),
                                fadeOutDuration: noMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 200),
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
                                  height: _imageHeight,
                                  width: _imageWidth,
                                ),
                                errorWidget: (context, url, error) => Container(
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
                                  height: _imageHeight,
                                  width: _imageWidth,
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
                                height: _imageHeight,
                                width: _imageWidth,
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
                              width: _imageWidth,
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
              l10n.loading,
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
