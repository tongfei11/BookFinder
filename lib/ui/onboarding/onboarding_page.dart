import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/main.dart' show MainScreen;
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/settings_page.dart'
    show scanAndImportBooks, requestStoragePermission;

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  String _storagePath = '';
  bool _enableNotifications = false;

  @override
  void initState() {
    super.initState();
    if (!Platform.isAndroid) {
      _loadDefaultStorage();
    }
  }

  Future<void> _loadDefaultStorage() async {
    try {
      final path = await getBookStorageDefaultDirectory;
      if (mounted) {
        setState(() {
          _storagePath = path;
        });
      }
    } catch (_) {
      // ignore
    }
  }

  void _nextPage() {
    if (_currentPage == 1 && _storagePath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).selectStorageToContinue),
        ),
      );
      return;
    }

    final platformPages = (Platform.isAndroid || Platform.isIOS) ? 4 : 3;

    if (_currentPage < platformPages - 1) {
      if (ref.read(reduceAnimationsProvider)) {
        _pageController.jumpToPage(_currentPage + 1);
      } else {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeInOut,
        );
      }
    } else {
      _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding() async {
    final db = MyLibraryDb.instance;
    await db.savePreference('onboardingCompleted', 1);
    await db.savePreference('bookStorageDirectory', _storagePath);

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const MainScreen()),
      );
    }
  }

  Future<void> _selectStorage() async {
    String? pickedDirectory = await pickSafOrStorageDirectory();
    if (pickedDirectory != null) {
      if (Platform.isAndroid && !pickedDirectory.startsWith('content://')) {
        await requestStoragePermission();
      }

      setState(() {
        _storagePath = pickedDirectory;
      });

      if (mounted && !pickedDirectory.startsWith('content://')) {
        final db = MyLibraryDb.instance;
        await scanAndImportBooks(_storagePath, db, ref);
      }
    }
  }

  Future<void> _useDefaultStorageFallback() async {
    try {
      final path = await getBookStorageDefaultDirectory;
      if (!mounted) return;
      if (Platform.isAndroid) {
        await requestStoragePermission();
      }
      setState(() {
        _storagePath = path;
      });
    } catch (_) {
      // Ignore fallback errors cleanly
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showNotificationPage = Platform.isAndroid || Platform.isIOS;
    final displayPages = [
      _buildWelcomePage(),
      _buildStoragePage(),
      if (showNotificationPage) _buildNotificationPage(),
      _buildThemePage(),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (page) {
                  setState(() {
                    _currentPage = page;
                  });
                },
                children: displayPages,
              ),
            ),
            _buildBottomBar(displayPages.length),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(int pageCount) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: List.generate(pageCount, (index) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _currentPage == index
                      ? scheme.primary
                      : scheme.outlineVariant,
                ),
              );
            }),
          ),
          FilledButton(
            onPressed: _nextPage,
            child: Text(
              _currentPage == pageCount - 1 ? l10n.getStarted : l10n.next,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomePage() {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.library_books_outlined,
              size: 80, color: theme.colorScheme.primary),
          const SizedBox(height: 28),
          Text(
            l10n.welcomeTitle,
            style: theme.textTheme.displayLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Text(
            l10n.welcomeSubtitle,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildStoragePage() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isSaf = _storagePath.startsWith('content://');
    final displayPath =
        _storagePath.isEmpty ? '' : formatStorageDirectoryLabel(_storagePath);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open_outlined, size: 60, color: scheme.primary),
            const SizedBox(height: 16),
            Text(
              l10n.whereToStoreBooks,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              isSaf
                  ? l10n.storageSelectedSafHint
                  : l10n.storageFolderRequiredHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    displayPath.isEmpty ? l10n.noPathSelected : displayPath,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _selectStorage,
              icon: const Icon(Icons.folder_outlined),
              label: Text(l10n.selectFolder),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _useDefaultStorageFallback,
              child: Text(l10n.useDefaultFolderFallback),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.storageScanNote,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationPage() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(28.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notifications_outlined,
              size: 60, color: theme.colorScheme.primary),
          const SizedBox(height: 20),
          Text(l10n.stayUpdated, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 24),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              title: Text(l10n.enableNotifications),
              subtitle: Text(l10n.notifyOnComplete),
              value: _enableNotifications,
              onChanged: (val) async {
                setState(() {
                  _enableNotifications = val;
                });
                if (val) {
                  await Permission.notification.request();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _setDisplayMode({required bool eink}) async {
    ref.read(einkModeProvider.notifier).state = eink;
    DownloadManager().einkThrottleEnabled = eink;
    final db = MyLibraryDb.instance;
    await db.savePreference('einkMode', eink ? 1 : 0);

    if (eink) {
      ref.read(reduceAnimationsProvider.notifier).state = true;
      await db.savePreference('reduceAnimations', 1);
      await ref.read(themeModeProvider.notifier).setTheme(ThemeMode.light);
    } else {
      final totalRam = ref.read(deviceTotalRamBytesProvider);
      final autoReduce = shouldAutoReduceAnimations(
        totalRamBytes: totalRam,
        userOverride: null,
      );
      ref.read(reduceAnimationsProvider.notifier).state = autoReduce;
      await db.savePreference('reduceAnimations', autoReduce ? 1 : 0);
    }
  }

  Widget _buildThemePage() {
    final mode = ref.watch(themeModeProvider);
    final einkMode = ref.watch(einkModeProvider);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.palette_outlined,
              size: 56,
              color: einkMode ? Colors.black : theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.displayModeSetupTitle,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _ThemeCard(
                      title: l10n.displayModeColorOption,
                      icon: Icons.phone_android,
                      selected: !einkMode,
                      einkMode: einkMode,
                      onTap: () => _setDisplayMode(eink: false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ThemeCard(
                      title: l10n.displayModeEinkOption,
                      icon: Icons.chrome_reader_mode_outlined,
                      selected: einkMode,
                      einkMode: einkMode,
                      onTap: () => _setDisplayMode(eink: true),
                    ),
                  ),
                ],
              ),
            ),
            if (!einkMode) ...[
              const SizedBox(height: 28),
              Text(
                l10n.chooseTheme,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _ThemeCard(
                        title: l10n.followSystem,
                        icon: Icons.brightness_auto_outlined,
                        selected: mode == ThemeMode.system,
                        einkMode: einkMode,
                        compact: true,
                        onTap: () {
                          ref
                              .read(themeModeProvider.notifier)
                              .setTheme(ThemeMode.system);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeCard(
                        title: l10n.lightThemeShort,
                        icon: Icons.light_mode_outlined,
                        selected: mode == ThemeMode.light,
                        einkMode: einkMode,
                        compact: true,
                        onTap: () {
                          ref
                              .read(themeModeProvider.notifier)
                              .setTheme(ThemeMode.light);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeCard(
                        title: l10n.darkThemeShort,
                        icon: Icons.dark_mode_outlined,
                        selected: mode == ThemeMode.dark,
                        einkMode: einkMode,
                        compact: true,
                        onTap: () {
                          ref
                              .read(themeModeProvider.notifier)
                              .setTheme(ThemeMode.dark);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final bool einkMode;
  final bool compact;
  final VoidCallback onTap;

  const _ThemeCard({
    required this.title,
    required this.icon,
    required this.selected,
    required this.einkMode,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(einkMode ? 8 : 16);
    final bgColor = einkMode
        ? (selected ? Colors.black : Colors.white)
        : (selected ? scheme.secondaryContainer : scheme.surfaceContainerLow);
    final fgColor = einkMode
        ? (selected ? Colors.white : Colors.black)
        : (selected ? scheme.onSecondaryContainer : scheme.onSurface);
    final borderColor = einkMode
        ? Colors.black
        : (selected ? scheme.primary : scheme.outlineVariant);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: bgColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: borderColor,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 14,
            vertical: compact ? 14 : 18,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: compact ? 26 : 30,
                color: selected
                    ? fgColor
                    : (einkMode ? Colors.black : scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: (compact
                        ? theme.textTheme.bodyMedium
                        : theme.textTheme.titleSmall)
                    ?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
