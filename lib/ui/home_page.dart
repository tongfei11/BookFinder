import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/components/active_downloads_widget.dart';
import 'package:openlib/ui/mylibrary_page.dart';
import 'package:openlib/ui/search_page.dart';
import 'package:openlib/ui/trending_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider).valueOrNull;
    final activeCount = activeDownloads?.length ?? 0;

    final hasFilters = ref.watch(selectedTypeState) != 'All' ||
        ref.watch(selectedSortState) != 'Most Relevant' ||
        ref.watch(selectedFileTypeState) != 'All' ||
        ref.watch(selectedLanguageState) != 'All' ||
        ref.watch(selectedYearState) != 'All' ||
        ref.watch(searchAuthorProvider).isNotEmpty ||
        ref.watch(searchPublisherProvider).isNotEmpty;

    final barBg = einkMode ? Colors.white : scheme.surfaceContainerHigh;
    final barBorder = einkMode
        ? const BorderSide(color: Colors.black, width: 1.5)
        : BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7));
    final barShape = einkMode
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: barBorder,
          )
        : StadiumBorder(side: barBorder);

    final historyIcon = Icon(
      Icons.history_rounded,
      color: einkMode ? Colors.black : scheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: barBg,
                  shape: barShape,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('home-search-bar'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SearchPage()),
                      );
                    },
                    child: SizedBox(
                      height: 48,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              color: einkMode
                                  ? Colors.black
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                l10n.searchHint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: einkMode
                                      ? Colors.black87
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (hasFilters)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(left: 6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      einkMode ? Colors.black : scheme.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: einkMode ? Colors.white : scheme.surfaceContainerHigh,
                shape: einkMode
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                        side: const BorderSide(color: Colors.black, width: 1.5),
                      )
                    : const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: IconButton(
                  key: const Key('home-history-button'),
                  tooltip: l10n.navMyLibrary,
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  icon: activeCount > 0
                      ? Badge.count(count: activeCount, child: historyIcon)
                      : historyIcon,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyLibraryPage(asRoute: true),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const ActiveDownloadsWidget(),
        const Expanded(child: TrendingPage()),
      ],
    );
  }
}
