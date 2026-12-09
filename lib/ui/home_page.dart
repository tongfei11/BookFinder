import 'package:flutter/material.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/categories_page.dart';
import 'package:openlib/ui/components/active_downloads_widget.dart';
import 'package:openlib/ui/components/page_title_widget.dart';
import 'package:openlib/ui/trending_page.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final List<Widget> _pages = const [
    TrendingPage(),
    GenresPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(homePageSelectedIndexProvider);
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.only(left: 5, right: 5, top: 8, bottom: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TitleText(selectedIndex == 0
                    ? AppLocalizations.of(context).trending
                    : AppLocalizations.of(context).genres),
                PelletContainer(
                  selectedIndex: selectedIndex,
                  onTrendingSelected: () => {
                    ref.read(homePageSelectedIndexProvider.notifier).state = 0
                  },
                  onCategoriesSelected: () => {
                    ref.read(homePageSelectedIndexProvider.notifier).state = 1
                  },
                ),
              ],
            ),
          ),
          const ActiveDownloadsWidget(),
          Expanded(child: _pages[selectedIndex]), // Display the selected page
        ],
      ),
    );
  }
}

class PelletContainer extends ConsumerWidget {
  final int selectedIndex;
  final VoidCallback onTrendingSelected;
  final VoidCallback onCategoriesSelected;

  const PelletContainer({
    super.key,
    required this.selectedIndex,
    required this.onTrendingSelected,
    required this.onCategoriesSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final animDuration =
        (einkMode || reduceAnimations) ? Duration.zero : const Duration(milliseconds: 300);

    return Container(
      height: 30,
      width: 105,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(einkMode ? 6 : 30),
        color: einkMode ? Colors.white : Theme.of(context).colorScheme.secondary,
        // Border matches secondary color to avoid white border in dark mode
        border: Border.all(
          color: einkMode
              ? Colors.black
              : Theme.of(context).colorScheme.secondary,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Left Button (Trending)
          Expanded(
            child: GestureDetector(
              onTap: onTrendingSelected,
              child: AnimatedContainer(
                duration: animDuration,
                decoration: BoxDecoration(
                  color: einkMode
                      ? (selectedIndex == 0 ? Colors.black : Colors.white)
                      : (selectedIndex == 0
                          ? Theme.of(context).colorScheme.secondary
                          : (Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF1E1E1E)
                              : Theme.of(context).colorScheme.primary)),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(einkMode ? 5 : 25),
                    bottomLeft: Radius.circular(einkMode ? 5 : 25),
                    topRight: Radius.zero,
                    bottomRight: Radius.zero,
                  ),
                ),
                child: TextButton.icon(
                  onPressed: null, // Disable direct onPressed to avoid conflict
                  icon: Icon(
                    Icons.trending_up,
                    color: selectedIndex == 0
                        ? Colors.white
                        : (einkMode
                            ? Colors.black
                            : Theme.of(context).colorScheme.tertiary),
                  ),
                  label: const Text(''), // Empty label
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ),
            ),
          ),
          VerticalDivider(
            width: 0,
            thickness: 1,
            color: einkMode ? Colors.black : Colors.grey,
          ),
          // Right Button (Categories)
          Expanded(
            child: GestureDetector(
              onTap: onCategoriesSelected,
              child: AnimatedContainer(
                duration: animDuration,
                decoration: BoxDecoration(
                  color: einkMode
                      ? (selectedIndex == 1 ? Colors.black : Colors.white)
                      : (selectedIndex == 1
                          ? Theme.of(context).colorScheme.secondary
                          : (Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF1E1E1E)
                              : Theme.of(context).colorScheme.primary)),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.zero,
                    bottomLeft: Radius.zero,
                    topRight: Radius.circular(einkMode ? 5 : 25),
                    bottomRight: Radius.circular(einkMode ? 5 : 25),
                  ),
                ),
                child: TextButton.icon(
                  onPressed: null,
                  icon: Icon(
                    Icons.dashboard_rounded,
                    color: selectedIndex == 1
                        ? Colors.white
                        : (einkMode
                            ? Colors.black
                            : Theme.of(context).colorScheme.tertiary),
                  ),
                  label: const Text(''), // Empty label
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
