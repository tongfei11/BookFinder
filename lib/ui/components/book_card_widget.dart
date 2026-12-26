// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/core/book_language.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart'
    show
        checkIdExists,
        einkHideCoversProvider,
        einkModeProvider,
        lowSpecModeProvider,
        reduceAnimationsProvider,
        resultCoverProvider;
import 'package:openlib/ui/components/md3_transitions.dart';

// Extract file type from book info string
String? getFileType(String? info) {
  if (info == null || info.isEmpty) return null;
  final infoLower = info.toLowerCase();
  if (infoLower.contains('pdf')) return "PDF";
  if (infoLower.contains('epub')) return "Epub";
  if (infoLower.contains('txt')) return "TXT";
  if (infoLower.contains('cbr')) return "Cbr";
  if (infoLower.contains('cbz')) return "Cbz";
  return null;
}

String? getLanguage(String? info) => bookLanguageName(info);

Map<String, String>? _coverHeaders(String? coverUrl) {
  if (coverUrl == null || !coverUrl.contains('libgen')) return null;
  final origin = Uri.tryParse(coverUrl)?.origin;
  if (origin == null) return null;
  return {'Referer': '$origin/ads.php?md5=cover-lookup'};
}

class BookInfoCard extends ConsumerWidget {
  const BookInfoCard({
    super.key,
    required this.title,
    required this.author,
    required this.publisher,
    required this.thumbnail,
    required this.info,
    required this.link,
    required this.onClick,
    this.onLongPress,
    this.md5,
    this.source,
    this.heroKey,
  });

  final String title;
  final String author;
  final String publisher;
  final String? thumbnail;
  final String? info;
  final String link;
  final VoidCallback onClick;
  final VoidCallback? onLongPress;
  final String? md5;

  /// Catalog name this result came from; shown as a small chip.
  final String? source;

  /// Optional unique key enabling shared-element Hero cover/title transitions.
  final String? heroKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final lowSpecMode = ref.watch(lowSpecModeProvider);
    final flatRender = einkMode || lowSpecMode;
    final noMotion = flatRender || ref.watch(reduceAnimationsProvider);
    final hideCovers = flatRender && ref.watch(einkHideCoversProvider);
    final String? fileType = getFileType(info);
    final String? language = getLanguage(info);

    final isDownloaded = md5 != null
        ? ref.watch(checkIdExists(md5!))
        : const AsyncValue<bool>.data(false);

    final hasThumbnail = thumbnail != null && thumbnail!.isNotEmpty;
    final lazyCover = (hasThumbnail || hideCovers)
        ? null
        : ref.watch(resultCoverProvider(link)).valueOrNull;
    final coverUrl = hasThumbnail ? thumbnail : lazyCover;

    final primaryTextColor = einkMode ? Colors.black : scheme.onSurface;
    final secondaryTextColor =
        einkMode ? Colors.black : scheme.onSurfaceVariant;
    final coverRadius =
        flatRender ? BorderRadius.zero : BorderRadius.circular(10);

    final coverWidth = einkMode ? 62.0 : 92.0;
    final coverHeight = einkMode ? 88.0 : 140.0;
    final decodeScale = lowSpecMode ? 1 : 2;

    return RepaintBoundary(
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: flatRender ? Clip.none : Clip.antiAlias,
        child: InkWell(
          onTap: onClick,
          onLongPress: onLongPress,
          child: SizedBox(
            width: double.infinity,
            height: hideCovers ? null : coverHeight,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                if (!hideCovers)
                  Stack(
                    children: [
                      maybeBookHero(
                        tag: heroKey != null ? bookCoverHeroTag(heroKey!) : null,
                        noMotion: noMotion,
                        child: CachedNetworkImage(
                          height: coverHeight,
                          width: coverWidth,
                          memCacheWidth: (coverWidth * decodeScale).round(),
                          memCacheHeight: (coverHeight * decodeScale).round(),
                          fadeInDuration: noMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          fadeOutDuration: noMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          imageUrl: coverUrl ?? "",
                        httpHeaders: _coverHeaders(coverUrl),
                        imageBuilder: (context, imageProvider) => Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.only(
                              topLeft: coverRadius.topLeft,
                              bottomLeft: coverRadius.bottomLeft,
                            ),
                            border: einkMode
                                ? Border.all(color: Colors.black, width: 1)
                                : null,
                            image: DecorationImage(
                              image: imageProvider,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        placeholder: (context, url) => Container(
                          decoration: BoxDecoration(
                            color: einkMode
                                ? Colors.white
                                : scheme.surfaceContainerHighest,
                            border: einkMode
                                ? Border.all(color: Colors.black, width: 1)
                                : null,
                          ),
                          height: coverHeight,
                          width: coverWidth,
                        ),
                        errorWidget: (context, url, error) => Container(
                          decoration: BoxDecoration(
                            color: einkMode
                                ? Colors.white
                                : scheme.surfaceContainerHighest,
                            border: einkMode
                                ? Border.all(color: Colors.black, width: 1)
                                : null,
                          ),
                          height: coverHeight,
                          width: coverWidth,
                          child: Center(
                            child: Icon(
                              Icons.menu_book_outlined,
                              color: einkMode
                                  ? Colors.black
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (isDownloaded.valueOrNull == true)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: einkMode
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border:
                                      Border.all(color: Colors.black, width: 1),
                                ),
                                child: Text(
                                  l10n.einkDownloadedTag,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.check,
                                  color: scheme.onPrimary,
                                  size: 14,
                                ),
                              ),
                      ),
                  ],
                ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: einkMode ? 10 : (hideCovers ? 12 : 10),
                    vertical: einkMode ? 6 : (hideCovers ? 12 : 10),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize:
                        hideCovers ? MainAxisSize.min : MainAxisSize.max,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: maybeBookHero(
                              tag: heroKey != null
                                  ? bookTitleHeroTag(heroKey!)
                                  : null,
                              noMotion: noMotion,
                              child: Text(
                                title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: primaryTextColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 2,
                              ),
                            ),
                          ),
                          if (hideCovers &&
                              isDownloaded.valueOrNull == true) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border:
                                    Border.all(color: Colors.black, width: 1),
                              ),
                              child: Text(
                                l10n.einkDownloadedTag,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (publisher.trim().isNotEmpty &&
                          publisher.trim().toLowerCase() != 'unknown') ...[
                        if (hideCovers) const SizedBox(height: 4),
                        Text(
                          '${l10n.publisher}: $publisher',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: secondaryTextColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ],
                      if (hideCovers) const SizedBox(height: 2),
                      Text(
                        '${l10n.bookLanguageLabel}: ${language ?? l10n.unknown}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: primaryTextColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (hideCovers) const SizedBox(height: 6),
                      Row(
                        children: [
                          if (source != null && source!.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: einkMode
                                    ? Colors.white
                                    : scheme.primaryContainer,
                                borderRadius:
                                    BorderRadius.circular(einkMode ? 2 : 6),
                                border: einkMode
                                    ? Border.all(color: Colors.black, width: 1)
                                    : null,
                              ),
                              child: Text(
                                source!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: einkMode
                                      ? Colors.black
                                      : scheme.onPrimaryContainer,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          if (fileType != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: einkMode
                                    ? Colors.white
                                    : scheme.secondaryContainer,
                                borderRadius:
                                    BorderRadius.circular(einkMode ? 2 : 6),
                                border: einkMode
                                    ? Border.all(color: Colors.black, width: 1)
                                    : null,
                              ),
                              child: Text(
                                fileType,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: einkMode
                                      ? Colors.black
                                      : scheme.onSecondaryContainer,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          if ((info ?? '').contains('网盘') ||
                              link.toLowerCase().contains('yabook.')) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: einkMode
                                    ? Colors.white
                                    : scheme.tertiaryContainer,
                                borderRadius:
                                    BorderRadius.circular(einkMode ? 2 : 6),
                                border: einkMode
                                    ? Border.all(color: Colors.black, width: 1)
                                    : null,
                              ),
                              child: Text(
                                l10n.cloudDriveBadge,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: einkMode
                                      ? Colors.black
                                      : scheme.onTertiaryContainer,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ] else if (fileType != null) ...[
                            const SizedBox(width: 2),
                          ],
                          Expanded(
                            child: Text(
                              author,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: secondaryTextColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
