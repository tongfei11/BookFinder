import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/mylibrary_page.dart';
import 'package:openlib/ui/search_page.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final Set<int> _visitedTabs = {0};

  static const List<Widget> _subPages = <Widget>[
    SearchPage(showTitle: false),
    MyLibraryPage(showTitle: false),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selectedIndex = ref.watch(homePageSelectedIndexProvider).clamp(0, 1);
    _visitedTabs.add(selectedIndex);
    final activeDownloads = ref.watch(activeDownloadsProvider).valueOrNull;
    final activeCount = activeDownloads?.length ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: SegmentedButton<int>(
            key: const Key('home-top-switcher'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment<int>(
                value: 0,
                icon: const Icon(Icons.search_rounded, size: 18),
                label: Text(
                  l10n.navSearch,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ButtonSegment<int>(
                value: 1,
                icon: activeCount > 0
                    ? Badge.count(
                        count: activeCount,
                        child: const Icon(Icons.history_rounded, size: 18),
                      )
                    : const Icon(Icons.history_rounded, size: 18),
                label: Text(
                  l10n.navMyLibrary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            selected: {selectedIndex},
            onSelectionChanged: (selection) {
              if (selection.isEmpty) return;
              ref.read(homePageSelectedIndexProvider.notifier).state =
                  selection.first;
            },
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: selectedIndex,
            children: [
              for (var i = 0; i < _subPages.length; i++)
                _visitedTabs.contains(i)
                    ? _subPages[i]
                    : const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
  }
}
