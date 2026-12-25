import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/components/md3_search_bar.dart';
import 'package:openlib/ui/components/md3_transitions.dart';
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
    final noMotion = einkMode || ref.watch(reduceAnimationsProvider);
    final activeDownloads = ref.watch(activeDownloadsProvider).valueOrNull;
    final activeCount = activeDownloads?.length ?? 0;

    final hasFilters = ref.watch(selectedTypeState) != 'All' ||
        ref.watch(selectedSortState) != 'Most Relevant' ||
        ref.watch(selectedFileTypeState) != 'All' ||
        ref.watch(selectedLanguageState) != 'All' ||
        ref.watch(searchAuthorProvider).isNotEmpty;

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
                child: Md3eSearchBar(
                  tapKey: const Key('home-search-bar'),
                  hintText: l10n.searchHint,
                  einkMode: einkMode,
                  readOnlyTap: true,
                  onTap: () {
                    Navigator.push(
                      context,
                      md3DetailPageRoute(
                        noMotion: noMotion,
                        builder: (_) => const SearchPage(),
                      ),
                    );
                  },
                  trailing: hasFilters
                      ? Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(left: 6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: einkMode ? Colors.black : scheme.primary,
                          ),
                        )
                      : null,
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
                      md3DetailPageRoute(
                        noMotion: noMotion,
                        builder: (_) => const MyLibraryPage(asRoute: true),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const Expanded(child: TrendingPage()),
      ],
    );
  }
}
