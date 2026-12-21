import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/categories_page.dart';
import 'package:openlib/ui/trending_page.dart';

class RankingsPage extends ConsumerWidget {
  const RankingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final selectedIndex = ref.watch(rankingsSelectedIndexProvider).clamp(0, 1);

    final switcher = SegmentedButton<int>(
      key: const Key('rankings-top-switcher'),
      showSelectedIcon: false,
      segments: [
        ButtonSegment<int>(
          value: 0,
          icon: const Icon(Icons.trending_up_rounded, size: 18),
          label: Text(
            l10n.trending,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ButtonSegment<int>(
          value: 1,
          icon: const Icon(Icons.category_outlined, size: 18),
          label: Text(
            l10n.genres,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
      selected: {selectedIndex},
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        ref.read(rankingsSelectedIndexProvider.notifier).state = selection.first;
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.navRankings,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    switcher,
                  ],
                );
              }
              return Row(
                children: [
                  Text(
                    l10n.navRankings,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: switcher,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: selectedIndex,
            children: const [
              TrendingPage(),
              GenresPage(),
            ],
          ),
        ),
      ],
    );
  }
}
