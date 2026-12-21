// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/core/book_description.dart';
import 'package:openlib/core/book_language.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/files.dart'
    show inferFormatFromFilenameOrUrl, normalizeBookFormat;
import 'package:openlib/state/state.dart' show einkModeProvider;

/// The canonical URL for a book page (copied via the detail AppBar action).
String? openInSiteUrl({required String link}) {
  final trimmed = link.trim();
  return trimmed.isEmpty ? null : trimmed;
}

class BookInfoWidget extends ConsumerStatefulWidget {
  final Widget child;
  final dynamic data;

  const BookInfoWidget({super.key, required this.child, required this.data});

  @override
  ConsumerState<BookInfoWidget> createState() => _BookInfoWidgetState();
}

class _BookInfoWidgetState extends ConsumerState<BookInfoWidget> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _extractFormat(dynamic data, String info) {
    final direct = normalizeBookFormat((data.format ?? '').toString());
    if (direct.isNotEmpty) return direct.toUpperCase();
    final inferred = inferFormatFromFilenameOrUrl(info);
    if (inferred.isNotEmpty) return inferred.toUpperCase();
    return '';
  }

  String _extractSize(String info) {
    final match = RegExp(
      r'\b(\d+(?:\.\d+)?\s*(?:KB|MB|GB|B))\b',
      caseSensitive: false,
    ).firstMatch(info);
    return match?.group(1)?.replaceAll(RegExp(r'\s+'), ' ').toUpperCase() ?? '';
  }

  String _extractYear(String info) {
    final match = RegExp(r'\b((?:18|19|20)\d{2})\b').firstMatch(info);
    return match?.group(1) ?? '';
  }

  Widget _buildCoverPlaceholder(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
    bool einkMode,
  ) {
    final fg = einkMode ? Colors.black : scheme.onSurfaceVariant;
    return Container(
      key: const Key('book-detail-no-cover'),
      width: 110,
      height: 160,
      decoration: BoxDecoration(
        color: einkMode ? Colors.white : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(einkMode ? 4 : 12),
        border: Border.all(
          color: einkMode ? Colors.black : scheme.outlineVariant,
          width: einkMode ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.menu_book_outlined, size: 30, color: fg),
          const SizedBox(height: 6),
          Text(
            l10n.noCoverLabel,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = widget.data;
    final einkMode = ref.watch(einkModeProvider);

    final title = (data.title ?? '').toString();
    final rawAuthor = (data.author ?? '').toString().trim();
    final rawPublisher = (data.publisher ?? '').toString().trim();
    final info = (data.info ?? '').toString().trim();
    final thumbnail = (data.thumbnail as String?)?.trim() ?? '';
    final link = (data.link ?? '').toString();
    final description =
        normalizedBookDescription(data.description as String?) ??
            l10n.noDescriptionAvailable;

    final hasAuthor =
        rawAuthor.isNotEmpty && rawAuthor.toLowerCase() != 'unknown';
    final hasPublisher =
        rawPublisher.isNotEmpty && rawPublisher.toLowerCase() != 'unknown';

    final format = _extractFormat(data, info);
    final size = _extractSize(info);
    final year = _extractYear(info);
    final language = bookLanguageName(info) ?? '';

    final stats = <(String, String)>[
      if (format.isNotEmpty) (l10n.metaFormatLabel, format),
      if (size.isNotEmpty) (l10n.metaSizeLabel, size),
      if (year.isNotEmpty) (l10n.metaYearLabel, year),
      if (language.isNotEmpty) (l10n.bookLanguageLabel, language),
    ];

    final primaryTextColor = einkMode ? Colors.black : scheme.onSurface;
    final secondaryTextColor =
        einkMode ? Colors.black87 : scheme.onSurfaceVariant;
    final coverRadius = BorderRadius.circular(einkMode ? 4 : 12);

    // Book details always display the cover (or an explicit "No cover" box),
    // even when E-Ink list thumbnails are turned off.
    final Widget coverWidget = thumbnail.isNotEmpty
        ? Container(
            key: const Key('book-detail-cover'),
            width: 110,
            height: 160,
            decoration: BoxDecoration(
              borderRadius: coverRadius,
              boxShadow: einkMode
                  ? null
                  : [
                      BoxShadow(
                        color: scheme.shadow.withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: CachedNetworkImage(
              width: 110,
              height: 160,
              imageUrl: thumbnail,
              httpHeaders:
                  thumbnail.contains('libgen') ? {'Referer': link} : null,
              imageBuilder: (context, imageProvider) => Container(
                decoration: BoxDecoration(
                  borderRadius: coverRadius,
                  border: Border.all(
                    color: einkMode
                        ? Colors.black
                        : scheme.outlineVariant.withValues(alpha: 0.6),
                    width: einkMode ? 1.5 : 1,
                  ),
                  image: DecorationImage(
                    image: imageProvider,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              placeholder: (context, url) => Container(
                width: 110,
                height: 160,
                decoration: BoxDecoration(
                  borderRadius: coverRadius,
                  color:
                      einkMode ? Colors.white : scheme.surfaceContainerHighest,
                  border: einkMode
                      ? Border.all(color: Colors.black, width: 1.5)
                      : null,
                ),
              ),
              errorWidget: (context, url, error) =>
                  _buildCoverPlaceholder(context, l10n, scheme, einkMode),
            ),
          )
        : Container(
            key: const Key('book-detail-cover'),
            child: _buildCoverPlaceholder(context, l10n, scheme, einkMode),
          );

    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: SelectionArea(
              child: SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.vertical,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Hero row: cover + title/author/publisher
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          coverWidget,
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontSize: 20,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: primaryTextColor,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (hasAuthor) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    rawAuthor,
                                    style:
                                        theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: einkMode
                                          ? Colors.black
                                          : scheme.primary,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                                if (hasPublisher) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    rawPublisher,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: secondaryTextColor,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                                if (format.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: einkMode
                                          ? Colors.white
                                          : scheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(
                                        einkMode ? 4 : 8,
                                      ),
                                      border: einkMode
                                          ? Border.all(
                                              color: Colors.black,
                                              width: 1,
                                            )
                                          : null,
                                    ),
                                    child: Text(
                                      format,
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: einkMode
                                            ? Colors.black
                                            : scheme.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (stats.isNotEmpty || info.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (stats.isNotEmpty)
                                  IntrinsicHeight(
                                    child: Row(
                                      children: [
                                        for (var i = 0;
                                            i < stats.length;
                                            i++) ...[
                                          if (i > 0)
                                            VerticalDivider(
                                              width: 16,
                                              thickness: 1,
                                              color: einkMode
                                                  ? Colors.black
                                                  : scheme.outlineVariant,
                                            ),
                                          Expanded(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  stats[i].$1,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: secondaryTextColor,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  stats[i].$2,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: theme
                                                      .textTheme.titleSmall
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    color: primaryTextColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                if (stats.isNotEmpty && info.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Divider(
                                    height: 1,
                                    color: einkMode
                                        ? Colors.black
                                        : scheme.outlineVariant,
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                if (info.isNotEmpty)
                                  Text(
                                    info,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: secondaryTextColor,
                                    ),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.only(left: 2, bottom: 8),
                        child: Text(
                          l10n.descriptionHeading,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: primaryTextColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.6,
                              color: primaryTextColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: einkMode ? Colors.white : scheme.surfaceContainerLow,
              border: Border(
                top: BorderSide(
                  color: einkMode ? Colors.black : scheme.outlineVariant,
                  width: einkMode ? 1.5 : 1,
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
