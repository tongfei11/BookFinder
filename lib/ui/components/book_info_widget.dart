// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

// Project imports:
import 'package:openlib/core/book_description.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart'
    show annaArchiveBaseUrlProvider, einkHideCoversProvider, einkModeProvider;

/// The URL the "open in site" button opens for a book.
@visibleForTesting
String? openInSiteUrl({
  required String link,
  required String md5,
  String? annaArchiveBaseUrl,
}) {
  final hasMd5 = RegExp(r'^[0-9a-f]{32}$', caseSensitive: false).hasMatch(md5);
  if (hasMd5 && annaArchiveBaseUrl != null && annaArchiveBaseUrl.isNotEmpty) {
    return '$annaArchiveBaseUrl/md5/$md5';
  }
  return link.isEmpty ? null : link;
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = widget.data;
    final einkMode = ref.watch(einkModeProvider);
    final hideCover = einkMode && ref.watch(einkHideCoversProvider);

    final aaBaseUrl = ref.watch(annaArchiveBaseUrlProvider).valueOrNull;
    final siteUrl = openInSiteUrl(
      link: (data.link ?? '').toString(),
      md5: (data.md5 ?? '').toString(),
      annaArchiveBaseUrl: aaBaseUrl,
    );
    final description =
        normalizedBookDescription(data.description as String?) ??
            l10n.noDescriptionAvailable;
    final thumbnail = (data.thumbnail as String?) ?? '';

    final primaryTextColor = einkMode ? Colors.black : scheme.onSurface;
    final publisherColor = einkMode ? Colors.black : scheme.onSurfaceVariant;
    final authorColor = einkMode ? Colors.black : scheme.onSurfaceVariant;
    final metaColor = einkMode ? Colors.black : scheme.onSurfaceVariant;
    final descriptionBodyColor = einkMode ? Colors.black : scheme.onSurface;
    final coverRadius = BorderRadius.circular(einkMode ? 4 : 14);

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
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!hideCover) ...[
                        const SizedBox(width: double.infinity, height: 12),
                        Center(
                          child: CachedNetworkImage(
                            height: 230,
                            width: 165,
                            imageUrl: thumbnail,
                            httpHeaders: thumbnail.contains('libgen')
                                ? {'Referer': data.link}
                                : null,
                            imageBuilder: (context, imageProvider) => Container(
                              decoration: BoxDecoration(
                                borderRadius: coverRadius,
                                border: einkMode
                                    ? Border.all(color: Colors.black, width: 1)
                                    : Border.all(
                                        color: scheme.outlineVariant
                                            .withValues(alpha: 0.5),
                                      ),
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
                                    ? Border.all(color: Colors.black, width: 1)
                                    : null,
                              ),
                              height: 230,
                              width: 165,
                            ),
                            errorWidget: (context, url, error) => Container(
                              decoration: BoxDecoration(
                                borderRadius: coverRadius,
                                color: einkMode
                                    ? Colors.white
                                    : scheme.surfaceContainerHighest,
                                border: einkMode
                                    ? Border.all(color: Colors.black, width: 1)
                                    : null,
                              ),
                              height: 230,
                              width: 165,
                              child: Center(
                                child: Icon(
                                  Icons.menu_book_outlined,
                                  size: 40,
                                  color: einkMode
                                      ? Colors.black
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              data.title,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: primaryTextColor,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.open_in_new, size: 17),
                            label: Text(
                              l10n.openInSite,
                              style: const TextStyle(fontSize: 12),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryTextColor,
                              side: BorderSide(
                                color: einkMode
                                    ? Colors.black
                                    : scheme.outline,
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: siteUrl == null
                                ? null
                                : () async {
                                    if (await canLaunchUrl(
                                        Uri.parse(siteUrl))) {
                                      await launchUrl(Uri.parse(siteUrl),
                                          mode: LaunchMode.externalApplication);
                                    } else if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'Could not open the link.')),
                                      );
                                    }
                                  },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _MetaText(
                        text: data.publisher ?? 'unknown',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: publisherColor,
                        ),
                        maxLines: 4,
                      ),
                      const SizedBox(height: 6),
                      _MetaText(
                        text: data.author ?? 'unknown',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: authorColor,
                        ),
                        maxLines: 3,
                      ),
                      if ((data.info ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _MetaText(
                          text: data.info ?? '',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: metaColor,
                          ),
                          maxLines: 4,
                        ),
                      ],
                      const SizedBox(height: 18),
                      Text(
                        l10n.descriptionHeading,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: primaryTextColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                          color: descriptionBodyColor,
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

class _MetaText extends StatelessWidget {
  const _MetaText({
    required this.text,
    required this.style,
    required this.maxLines,
  });

  final String text;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: style,
      overflow: TextOverflow.ellipsis,
      maxLines: maxLines,
    );
  }
}
