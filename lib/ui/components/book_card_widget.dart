import 'package:openlib/core/book_language.dart';
import 'package:openlib/l10n/app_localizations.dart';
// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/state/state.dart'
    show
        checkIdExists,
        einkHideCoversProvider,
        einkModeProvider,
        resultCoverProvider;
import 'package:openlib/ui/extensions.dart';

// Extract file type from book info string
String? getFileType(String? info) {
  if (info == null || info.isEmpty) return null;
  final infoLower = info.toLowerCase();
  if (infoLower.contains('pdf')) return "PDF";
  if (infoLower.contains('epub')) return "Epub";
  if (infoLower.contains('cbr')) return "Cbr";
  if (infoLower.contains('cbz')) return "Cbz";
  return null;
}

String? getLanguage(String? info) => bookLanguageName(info);

/// Same-host Referer for libgen cover URLs, null for everything else.
/// libgen mirrors serve /covers/ only with an ads.php Referer from the
/// same host; the host is read from the cover URL itself so the app
/// hardcodes no mirror address.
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final einkMode = ref.watch(einkModeProvider);
    final hideCovers = einkMode && ref.watch(einkHideCoversProvider);
    String? fileType = getFileType(info);
    String? language = getLanguage(info);

    // Check if book is downloaded (only if md5 is provided)
    final isDownloaded = md5 != null
        ? ref.watch(checkIdExists(md5!))
        : const AsyncValue<bool>.data(false);

    // LibGen search rows ship without covers; resolve one lazily from
    // the book's ads.php page (it carries the cover URL).
    final hasThumbnail = thumbnail != null && thumbnail!.isNotEmpty;
    final lazyCover = (hasThumbnail || hideCovers)
        ? null
        : ref.watch(resultCoverProvider(link)).valueOrNull;
    final coverUrl = hasThumbnail ? thumbnail : lazyCover;

    final primaryTextColor =
        einkMode ? Colors.black : Theme.of(context).colorScheme.tertiary;
    final secondaryTextColor = einkMode
        ? Colors.black
        : Theme.of(context).textTheme.headlineMedium?.color;
    final authorTextColor = einkMode
        ? Colors.black
        : Theme.of(context).textTheme.headlineSmall?.color;

    return InkWell(
      onTap: onClick,
      onLongPress: onLongPress,
      child: Container(
        width: double.infinity,
        height: hideCovers ? null : 140,
        constraints: hideCovers ? const BoxConstraints(minHeight: 104) : null,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(einkMode ? 4 : 5),
          color: einkMode
              ? Colors.white
              : Theme.of(context).colorScheme.tertiaryContainer,
          border: einkMode ? Border.all(color: Colors.black, width: 1) : null,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            if (!hideCovers)
              // Book thumbnail with download indicator
              Stack(
                children: [
                  CachedNetworkImage(
                    height: 140,
                    width: 90,
                    imageUrl: coverUrl ?? "",
                    // libgen mirrors serve /covers/ only with a same-host
                    // ads.php Referer; without it the response is 200 but
                    // empty. The host comes from the cover URL itself, so
                    // no mirror address is baked into the app.
                    httpHeaders: _coverHeaders(coverUrl),
                    imageBuilder: (context, imageProvider) => Container(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(Radius.circular(5)),
                        border: einkMode
                            ? Border.all(color: Colors.black, width: 1)
                            : null,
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
                      height: 140,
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
                        height: 140,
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
                  // Downloaded indicator
                  if (isDownloaded.valueOrNull == true)
                    Positioned(
                      top: 4,
                      right: 4,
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
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.green,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                    ),
                ],
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(hideCovers ? 10 : 5),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize:
                        hideCovers ? MainAxisSize.min : MainAxisSize.max,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: primaryTextColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                          ),
                          if (hideCovers && isDownloaded.valueOrNull == true) ...[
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
                      if (hideCovers) const SizedBox(height: 4),
                      Text(
                        publisher.isEmpty ? '' : '${l10n.publisher}: $publisher',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: secondaryTextColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      if (hideCovers) const SizedBox(height: 2),
                      Text(
                        '${l10n.bookLanguageLabel}: ${language ?? l10n.unknown}',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: primaryTextColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (hideCovers) const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          if (source != null && source!.isNotEmpty)
                            Container(
                              decoration: BoxDecoration(
                                color: einkMode
                                    ? Colors.white
                                    : Theme.of(context)
                                        .colorScheme
                                        .secondary
                                        .withAlpha(200),
                                borderRadius: BorderRadius.circular(2.5),
                                border: einkMode
                                    ? Border.all(color: Colors.black, width: 1)
                                    : null,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(3, 2, 3, 2),
                                child: Text(
                                  source!,
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        einkMode ? Colors.black : Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          if (source != null && source!.isNotEmpty)
                            const SizedBox(width: 3),
                          if (fileType != null)
                            Container(
                              decoration: BoxDecoration(
                                color: einkMode
                                    ? Colors.white
                                    : "#a5a5a5".toColor(),
                                borderRadius: BorderRadius.circular(2.5),
                                border: einkMode
                                    ? Border.all(color: Colors.black, width: 1)
                                    : null,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(3, 2, 3, 2),
                                child: Text(
                                  fileType,
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        einkMode ? Colors.black : Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          if (fileType != null) const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              author,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: authorTextColor,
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
            )
          ],
        ),
      ),
    );
  }
}
