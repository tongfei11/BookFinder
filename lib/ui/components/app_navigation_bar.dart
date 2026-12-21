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

    final navBar = NavigationBar(
      selectedIndex: clampedIndex,
      onDestinationSelected: onSelected,
      animationDuration:
          noMotion ? Duration.zero : const Duration(milliseconds: 220),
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

    if (!isEink) {
      return RepaintBoundary(child: navBar);
    }

    return RepaintBoundary(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Colors.black, width: 1)),
        ),
        child: navBar,
      ),
    );
  }
}
