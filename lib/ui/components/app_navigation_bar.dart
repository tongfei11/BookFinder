import 'package:flutter/material.dart';
import 'package:openlib/l10n/app_localizations.dart';

class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final isEink = theme.colorScheme.primary == Colors.black &&
        theme.scaffoldBackgroundColor == Colors.white;
    final noMotion = isEink || MediaQuery.disableAnimationsOf(context);
    final clampedIndex = selectedIndex.clamp(0, 2);

    if (isEink || noMotion) {
      final items = <(IconData, IconData, String)>[
        (Icons.home_outlined, Icons.home, l10n.navHome),
        (Icons.leaderboard_outlined, Icons.leaderboard, l10n.navRankings),
        (Icons.settings_outlined, Icons.settings, l10n.navSettings),
      ];
      final bg = isEink ? Colors.white : theme.colorScheme.surfaceContainer;
      final borderColor =
          isEink ? Colors.black : theme.colorScheme.outlineVariant;
      final selectedBg =
          isEink ? Colors.black : theme.colorScheme.secondaryContainer;
      final selectedFg =
          isEink ? Colors.white : theme.colorScheme.onSecondaryContainer;
      final unselectedFg =
          isEink ? Colors.black : theme.colorScheme.onSurfaceVariant;

      return RepaintBoundary(
        child: Material(
          color: bg,
          child: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: borderColor, width: 1)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 60,
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: InkWell(
                          splashFactory: NoSplash.splashFactory,
                          highlightColor: Colors.black26,
                          onTap: () => onSelected(i),
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: clampedIndex == i
                                  ? selectedBg
                                  : Colors.transparent,
                              border: isEink && clampedIndex == i
                                  ? Border.all(color: Colors.black, width: 1)
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  clampedIndex == i ? items[i].$2 : items[i].$1,
                                  size: 22,
                                  color: clampedIndex == i
                                      ? selectedFg
                                      : unselectedFg,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  items[i].$3,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: clampedIndex == i
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                    color: clampedIndex == i
                                        ? selectedFg
                                        : unselectedFg,
                                  ),
                                ),
                              ],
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
      );
    }

    final navBar = NavigationBar(
      selectedIndex: clampedIndex,
      onDestinationSelected: onSelected,
      animationDuration: const Duration(milliseconds: 220),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: l10n.navHome,
        ),
        NavigationDestination(
          icon: const Icon(Icons.leaderboard_outlined),
          selectedIcon: const Icon(Icons.leaderboard),
          label: l10n.navRankings,
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined),
          selectedIcon: const Icon(Icons.settings),
          label: l10n.navSettings,
        ),
      ],
    );

    return RepaintBoundary(child: navBar);
  }
}
