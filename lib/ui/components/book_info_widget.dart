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
import 'package:openlib/state/state.dart'
    show einkModeProvider, reduceAnimationsProvider;
import 'package:openlib/ui/components/md3_transitions.dart';

/// The canonical URL for a book page (copied via the detail AppBar action).
String? openInSiteUrl({required String link}) {
  final trimmed = link.trim();
  return trimmed.isEmpty ? null : trimmed;
}

class BookInfoWidget extends ConsumerStatefulWidget {
  final Widget child;
  final dynamic data;
  final String? heroKey;

  const BookInfoWidget({
    super.key,
    required this.child,
    required this.data,
    this.heroKey,
  });

  @override
  ConsumerState<BookInfoWidget> createState() => _BookInfoWidgetState();
}

class _BookInfoWidgetState extends ConsumerState<BookInfoWidget> {
  final _scrollController = ScrollController();
  bool _descriptionExpanded = true;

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
      width: 108,
      height: 158,
      decoration: BoxDecoration(
        color: einkMode ? Colors.white : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(einkMode ? 4 : 10),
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
    final noMotion = einkMode || ref.watch(reduceAnimationsProvider);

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

    final subtitleParts = <String>[
      if (hasPublisher) rawPublisher,
      if (year.isNotEmpty) year,
    ];
    final subtitleText = subtitleParts.join(' · ');

    // Play Books 3-column metrics strip: value on top, muted label below.
    final metrics = <(IconData? icon, String value, String label)>[
      if (format.isNotEmpty)
        (Icons.menu_book_outlined, format, l10n.metaFormatLabel),
      if (size.isNotEmpty) (null, size, l10n.metaSizeLabel),
      if (language.isNotEmpty) (null, language, l10n.bookLanguageLabel),
    ];
    if (metrics.length < 3 && year.isNotEmpty) {
      metrics.add((null, year, l10n.metaYearLabel));
    }

    final primaryTextColor = einkMode ? Colors.black : scheme.onSurface;
    final secondaryTextColor =
        einkMode ? Colors.black87 : scheme.onSurfaceVariant;
    final dividerColor = einkMode
        ? Colors.black
        : scheme.outlineVariant.withValues(alpha: 0.7);
    final coverRadius = BorderRadius.circular(einkMode ? 4 : 10);

    // Book details always display the cover (or an explicit "No cover" box),
    // even when E-Ink list thumbnails are turned off.
    final Widget coverWidget = thumbnail.isNotEmpty
        ? Container(
            key: const Key('book-detail-cover'),
            width: 108,
            height: 158,
            decoration: BoxDecoration(
              borderRadius: coverRadius,
              boxShadow: einkMode
                  ? null
                  : [
                      BoxShadow(
                        color: scheme.shadow.withValues(alpha: 0.16),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: CachedNetworkImage(
              width: 108,
              height: 158,
              imageUrl: thumbnail,
              httpHeaders:
                  thumbnail.contains('libgen') ? {'Referer': link} : null,
              imageBuilder: (context, imageProvider) => Container(
                decoration: BoxDecoration(
                  borderRadius: coverRadius,
                  border: Border.all(
                    color: einkMode
                        ? Colors.black
                        : scheme.outlineVariant.withValues(alpha: 0.5),
                    width: einkMode ? 1.5 : 1,
                  ),
                  image: DecorationImage(
                    image: imageProvider,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              placeholder: (context, url) => Container(
                width: 108,
                height: 158,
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
      child: SelectionArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.vertical,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Play Books hero section: cover + clean title/author/subtitle
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    maybeBookHero(
                      tag: widget.heroKey != null
                          ? bookCoverHeroTag(widget.heroKey!)
                          : null,
                      noMotion: noMotion,
                      child: coverWidget,
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          maybeBookHero(
                            tag: widget.heroKey != null
                                ? bookTitleHeroTag(widget.heroKey!)
                                : null,
                            noMotion: noMotion,
                            child: Text(
                              title,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontSize: 22,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                                color: primaryTextColor,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (hasAuthor) ...[
                            const SizedBox(height: 8),
                            Text(
                              rawAuthor,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: einkMode
                                    ? Colors.black
                                    : scheme.primary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          if (subtitleText.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              subtitleText,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 13,
                                color: secondaryTextColor,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Flat 3-column metrics strip with vertical hairline dividers
              if (metrics.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        for (var i = 0; i < metrics.length; i++) ...[
                          if (i > 0)
                            VerticalDivider(
                              width: 1,
                              thickness: 1,
                              indent: 6,
                              endIndent: 6,
                              color: dividerColor,
                            ),
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (metrics[i].$1 != null) ...[
                                        Icon(
                                          metrics[i].$1,
                                          size: 16,
                                          color: primaryTextColor,
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                      Flexible(
                                        child: Text(
                                          metrics[i].$2,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: primaryTextColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    metrics[i].$3,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 12,
                                      color: secondaryTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

              // 3. Action pill button(s) directly below metrics & above description
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: widget.child,
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: dividerColor,
                ),
              ),

              // 4. Collapsible "关于此电子书" section directly on surface
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      key: const Key('about-ebook-toggle'),
                      onTap: () {
                        setState(() {
                          _descriptionExpanded = !_descriptionExpanded;
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.aboutThisEbook,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: primaryTextColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              _descriptionExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: secondaryTextColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_descriptionExpanded) ...[
                      const SizedBox(height: 12),
                      Text(
                        description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 14.5,
                          height: 1.65,
                          color: einkMode
                              ? Colors.black
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // 5. Subtle flat metadata footer (no card wrapper)
              if (info.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: dividerColor,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: Text(
                    info,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: secondaryTextColor,
                      height: 1.5,
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
