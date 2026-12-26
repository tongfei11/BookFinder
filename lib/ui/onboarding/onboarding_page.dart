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
  const OnboardingPage({
    super.key,
    this.ensureDownloadsFolderOverride,
    this.requestStoragePermissionOverride,
    this.pickSafDirectoryOverride,
  });

  /// Test hooks for verifying storage setup without Android platform channels.
  @visibleForTesting
  final Future<String?> Function()? ensureDownloadsFolderOverride;

  @visibleForTesting
  final Future<bool> Function()? requestStoragePermissionOverride;

  @visibleForTesting
  final Future<String?> Function()? pickSafDirectoryOverride;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const int _displayPageIndex = 0;
  static const int _storagePageIndex = 1;

  final PageController _pageController = PageController();
  int _currentPage = 0;
  String _storagePath = '';
  bool _enableNotifications = false;
  bool _creatingFolder = false;

  @override
  void initState() {
    super.initState();
    if (!Platform.isAndroid && widget.ensureDownloadsFolderOverride == null) {
      _loadDesktopDefaultStorage();
    }
  }

  Future<void> _loadDesktopDefaultStorage() async {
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

  int get _pageCount => (Platform.isAndroid || Platform.isIOS) ? 3 : 2;

  bool get _noMotion =>
      ref.read(einkModeProvider) || ref.read(reduceAnimationsProvider);

  void _goToPage(int page) {
    if (_noMotion) {
      _pageController.jumpToPage(page);
    } else {
      _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _goToPage(_currentPage - 1);
    }
  }

  void _nextPage() {
    if (_currentPage == _storagePageIndex && _storagePath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).selectStorageToContinue),
        ),
      );
      return;
    }

    if (_currentPage < _pageCount - 1) {
      _goToPage(_currentPage + 1);
    } else {
      _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding() async {
    final db = MyLibraryDb.instance;
    await db.savePreference('onboardingCompleted', 1);
    await db.savePreference('bookStorageDirectory', _storagePath);
    if (_storagePath.isNotEmpty) {
      await syncLibraryWithDisk();
    }

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const MainScreen()),
      );
    }
  }

  Future<void> _setupDownloadsFolder() async {
    if (_creatingFolder) return;
    setState(() => _creatingFolder = true);
    try {
      final granted = widget.requestStoragePermissionOverride != null
          ? await widget.requestStoragePermissionOverride!()
          : await requestStoragePermission(allowManageExternal: true);
      if (!mounted) return;

      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(AppLocalizations.of(context).storagePermissionRequired),
          ),
        );
        return;
      }

      final createdPath = widget.ensureDownloadsFolderOverride != null
          ? await widget.ensureDownloadsFolderOverride!()
          : await AndroidPlatformBridge.ensureDownloadsFolder(
              folderName: 'BookFinder',
            );
      if (!mounted) return;

      if (createdPath != null && createdPath.isNotEmpty) {
        setState(() {
          _storagePath = createdPath;
        });
        if (widget.ensureDownloadsFolderOverride == null) {
          final db = MyLibraryDb.instance;
          await scanAndImportBooks(_storagePath, db, ref);
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(AppLocalizations.of(context).storagePermissionRequired),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _creatingFolder = false);
      }
    }
  }

  Future<void> _selectStorage() async {
    final pickedDirectory = widget.pickSafDirectoryOverride != null
        ? await widget.pickSafDirectoryOverride!()
        : await pickSafOrStorageDirectory();
    if (pickedDirectory != null && pickedDirectory.isNotEmpty) {
      if (Platform.isAndroid && !pickedDirectory.startsWith('content://')) {
        await requestStoragePermission();
      }
      if (!mounted) return;
      setState(() {
        _storagePath = pickedDirectory;
      });
      if (!pickedDirectory.startsWith('content://') &&
          widget.pickSafDirectoryOverride == null) {
        final db = MyLibraryDb.instance;
        await scanAndImportBooks(_storagePath, db, ref);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final einkMode = ref.watch(einkModeProvider);
    final showNotificationPage = Platform.isAndroid || Platform.isIOS;
    // Order: Display Mode (E-Ink first!) -> Storage -> Notifications (mobile).
    final displayPages = [
      _buildThemePage(),
      _buildStoragePage(),
      if (showNotificationPage) _buildNotificationPage(),
    ];

    return Scaffold(
      backgroundColor: einkMode ? Colors.white : null,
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
            _buildBottomBar(displayPages.length, einkMode: einkMode),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(int pageCount, {required bool einkMode}) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: einkMode
          ? const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.black, width: 1)),
            )
          : null,
      child: Row(
        children: [
          Row(
            children: List.generate(pageCount, (index) {
              final active = _currentPage == index;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: einkMode
                      ? (active ? Colors.black : Colors.white)
                      : (active ? scheme.primary : scheme.outlineVariant),
                  border: einkMode
                      ? Border.all(color: Colors.black, width: 1.2)
                      : null,
                ),
              );
            }),
          ),
          const Spacer(),
          if (_currentPage > _displayPageIndex) ...[
            if (einkMode)
              OutlinedButton(
                key: const Key('onboarding-back-button'),
                onPressed: _previousPage,
                child: Text(l10n.previousStep),
              )
            else
              TextButton(
                key: const Key('onboarding-back-button'),
                onPressed: _previousPage,
                child: Text(l10n.previousStep),
              ),
            const SizedBox(width: 8),
          ],
          FilledButton(
            key: const Key('onboarding-next-button'),
            onPressed: _nextPage,
            child: Text(
              _currentPage == pageCount - 1 ? l10n.getStarted : l10n.next,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoragePage() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final isSaf = _storagePath.startsWith('content://');
    final displayPath =
        _storagePath.isEmpty ? '' : formatStorageDirectoryLabel(_storagePath);
    final cardRadius = BorderRadius.circular(einkMode ? 8 : 12);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.folder_open_outlined,
              size: 56,
              color: einkMode ? Colors.black : scheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.whereToStoreBooks,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: einkMode ? Colors.black : null,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              isSaf
                  ? l10n.storageSelectedSafHint
                  : l10n.storageFolderRequiredHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: einkMode ? Colors.black : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              color: einkMode ? Colors.white : scheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: cardRadius,
                side: BorderSide(
                  color: einkMode ? Colors.black : scheme.outlineVariant,
                  width: einkMode ? 1.2 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  displayPath.isEmpty ? l10n.noPathSelected : displayPath,
                  key: const Key('onboarding-storage-path'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: einkMode ? Colors.black : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('onboarding-create-downloads-button'),
              onPressed: _creatingFolder ? null : _setupDownloadsFolder,
              icon: const Icon(Icons.create_new_folder_outlined),
              label: Text(l10n.createDownloadsFolderButton),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('onboarding-pick-other-folder-button'),
              onPressed: _creatingFolder ? null : _selectStorage,
              icon: const Icon(Icons.folder_outlined),
              label: Text(l10n.pickOtherFolderButton),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.storageScanNote,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: einkMode ? Colors.black : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationPage() {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final cardRadius = BorderRadius.circular(einkMode ? 8 : 12);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_outlined,
              size: 56,
              color: einkMode ? Colors.black : scheme.primary,
            ),
            const SizedBox(height: 18),
            Text(
              l10n.stayUpdated,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: einkMode ? Colors.black : null,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              color: einkMode ? Colors.white : scheme.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: cardRadius,
                side: BorderSide(
                  color: einkMode ? Colors.black : scheme.outlineVariant,
                  width: einkMode ? 1.2 : 1,
                ),
              ),
              child: SwitchListTile(
                title: Text(
                  l10n.enableNotifications,
                  style: TextStyle(color: einkMode ? Colors.black : null),
                ),
                subtitle: Text(
                  l10n.notifyOnComplete,
                  style: TextStyle(
                    color: einkMode ? Colors.black : scheme.onSurfaceVariant,
                  ),
                ),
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
      ),
    );
  }

  Future<void> _setDisplayMode({required bool eink}) async {
    final themeNotifier = ref.read(themeModeProvider.notifier);
    ref.read(einkModeProvider.notifier).state = eink;
    DownloadManager().einkThrottleEnabled = eink;
    final bool nextReduceAnimations;
    if (eink) {
      nextReduceAnimations = true;
      ref.read(reduceAnimationsProvider.notifier).state = true;
    } else {
      final totalRam = ref.read(deviceTotalRamBytesProvider);
      nextReduceAnimations = shouldAutoReduceAnimations(
        totalRamBytes: totalRam,
        userOverride: null,
      );
      ref.read(reduceAnimationsProvider.notifier).state = nextReduceAnimations;
    }

    final db = MyLibraryDb.instance;
    await db.savePreference('einkMode', eink ? 1 : 0);
    await db.savePreference(
      'reduceAnimations',
      nextReduceAnimations ? 1 : 0,
    );
    if (eink && mounted) {
      await themeNotifier.setTheme(ThemeMode.light);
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
                color: einkMode ? Colors.black : null,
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
                      key: const Key('onboarding-mode-color'),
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
                      key: const Key('onboarding-mode-eink'),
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
            if (Platform.isAndroid) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('onboarding-mode-lite'),
                onPressed: () async {
                  await MyLibraryDb.instance
                      .savePreference('onboardingCompleted', 1);
                  await AndroidPlatformBridge.openLiteMode();
                },
                icon: const Icon(Icons.bolt_outlined),
                label: Text(l10n.uiVersionLiteOption),
              ),
            ],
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
    super.key,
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
