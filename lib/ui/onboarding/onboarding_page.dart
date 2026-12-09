import 'dart:io';

import 'package:flutter/material.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:openlib/main.dart' show MainScreen;
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/settings_page.dart'
    show scanAndImportBooks, requestStoragePermission;
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  String _storagePath = '';
  bool _enableAutoUpdate = true;
  bool _enableBetaUpdates = false;
  bool _enableNotifications = false;
  final TextEditingController _donationKeyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (!Platform.isAndroid) {
      _loadDefaultStorage();
    }
    _loadDonationKey();
    _loadBetaUpdatesPref();
  }

  Future<void> _loadBetaUpdatesPref() async {
    final db = MyLibraryDb.instance;
    try {
      final value = await db.getPreference('includePrereleaseUpdates');
      if (mounted) {
        setState(() {
          _enableBetaUpdates = value == 1;
        });
      }
    } catch (_) {
      // default false
    }
  }

  Future<void> _loadDonationKey() async {
    final db = MyLibraryDb.instance;
    final key = await db.getPreference('donationKey');
    if (key != null && key.isNotEmpty) {
      if (mounted) {
        setState(() {
          _donationKeyController.text = key;
        });
        ref.read(donationKeyProvider.notifier).state = key;
      }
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
    } catch (e) {
      // ignore
    }
  }

  void _nextPage() {
    if (_currentPage == 1 && _storagePath.isEmpty) {
      // Force storage selection
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                AppLocalizations.of(context).selectStorageToContinue)),
      );
      return;
    }

    // Page count adjusted for platform
    final platformPages = (Platform.isAndroid || Platform.isIOS) ? 7 : 6;

    if (_currentPage < platformPages - 1) {
      if (ref.read(reduceAnimationsProvider)) {
        _pageController.jumpToPage(_currentPage + 1);
      } else {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 300),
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
    await db.savePreference('enableAutoUpdate', _enableAutoUpdate ? 1 : 0);
    await db.savePreference(
        'includePrereleaseUpdates', _enableBetaUpdates ? 1 : 0);
    await db.savePreference('donationKey', _donationKeyController.text);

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

      // Scan new directory when it is a normal filesystem folder.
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
  Widget build(BuildContext context) {
    // Only show notification page on mobile
    final showNotificationPage = Platform.isAndroid || Platform.isIOS;
    final displayPages = [
      _buildWelcomePage(),
      _buildStoragePage(),
      _buildUpdatePage(),
      _buildDonationPage(),
      _buildSponsorPage(),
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
    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Dots indicator
          Row(
            children: List.generate(pageCount, (index) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _currentPage == index
                      ? Theme.of(context).colorScheme.secondary
                      : Theme.of(context)
                          .colorScheme
                          .secondary
                          .withValues(alpha: 0.2),
                ),
              );
            }),
          ),
          ElevatedButton(
            onPressed: _nextPage,
            child: Text(_currentPage == pageCount - 1
                ? AppLocalizations.of(context).getStarted
                : AppLocalizations.of(context).next),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomePage() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.library_books,
              size: 80, color: Theme.of(context).colorScheme.secondary),
          const SizedBox(height: 30),
          Text(
            AppLocalizations.of(context).welcomeTitle,
            style: Theme.of(context).textTheme.displayLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).welcomeSubtitle,
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildStoragePage() {
    final l10n = AppLocalizations.of(context);
    final isSaf = _storagePath.startsWith('content://');
    final displayPath =
        _storagePath.isEmpty ? '' : formatStorageDirectoryLabel(_storagePath);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.folder_open, size: 60),
            const SizedBox(height: 16),
            Text(
              l10n.whereToStoreBooks,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              isSaf ? l10n.storageSelectedSafHint : l10n.storageFolderRequiredHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                displayPath.isEmpty ? l10n.noPathSelected : displayPath,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _selectStorage,
                icon: const Icon(Icons.edit),
                label: Text(l10n.selectFolder),
                style: ElevatedButton.styleFrom(
                  // Ensure visible colors regardless of theme defaults
                  backgroundColor: Theme.of(context).colorScheme.secondary,
                  foregroundColor: Colors.white,
                ),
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
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpdatePage() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.system_update, size: 60),
          const SizedBox(height: 20),
          Text(AppLocalizations.of(context).automaticUpdates,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 30),
          Material(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    title: Text(
                        AppLocalizations.of(context).enableAutoUpdates),
                    subtitle: Text(AppLocalizations.of(context)
                        .autoUpdatesFdroidNote),
                    activeThumbColor: Theme.of(context).colorScheme.secondary,
                    activeTrackColor: Theme.of(context)
                        .colorScheme
                        .secondary
                        .withValues(alpha: 0.5),
                    inactiveThumbColor: Colors.grey,
                    inactiveTrackColor: Colors.grey.withValues(alpha: 0.5),
                    value: _enableAutoUpdate,
                    onChanged: (val) async {
                      setState(() {
                        _enableAutoUpdate = val;
                      });
                      if (val && Platform.isAndroid) {
                        // Request install permission if they enable it
                        final status =
                            await Permission.requestInstallPackages.status;
                        if (!status.isGranted) {
                          await Permission.requestInstallPackages.request();
                        }
                      }
                    },
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: Text(
                        AppLocalizations.of(context)
                            .enableBetaUpdatesOnboarding),
                    subtitle: Text(
                        AppLocalizations.of(context).betaUpdatesNote),
                    activeThumbColor: Colors.orange,
                    activeTrackColor: Colors.orangeAccent,
                    inactiveThumbColor: Colors.grey,
                    inactiveTrackColor: Colors.grey.withValues(alpha: 0.5),
                    value: _enableBetaUpdates,
                    onChanged: (val) async {
                      setState(() {
                        _enableBetaUpdates = val;
                      });
                      final db = MyLibraryDb.instance;
                      await db.savePreference(
                          'includePrereleaseUpdates', val ? 1 : 0);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDonationPage() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.favorite, size: 60, color: Colors.red),
          const SizedBox(height: 20),
          Text(AppLocalizations.of(context).supportAnnasArchive,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 20),
          Text(
            AppLocalizations.of(context).donationPitch,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _donationKeyController,
            decoration: InputDecoration(
              labelText:
                  AppLocalizations.of(context).annasSecretKey,
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) {
              ref.read(donationKeyProvider.notifier).state = value;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSponsorPage() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.code, size: 60),
          const SizedBox(height: 20),
          Text(AppLocalizations.of(context).supportThisApp,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 30),
          Text(
            AppLocalizations.of(context).sponsorPitch,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () =>
                launchUrl(Uri.parse('https://github.com/sponsors/warreth')),
            icon: const Icon(Icons.open_in_new),
            label: Text(AppLocalizations.of(context).sponsorOnGithub),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationPage() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.notifications, size: 60),
          const SizedBox(height: 20),
          Text(AppLocalizations.of(context).stayUpdated,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 30),
          SwitchListTile(
            title: Text(
                AppLocalizations.of(context).enableNotifications),
            subtitle: Text(
                AppLocalizations.of(context).notifyOnComplete),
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

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.palette, size: 56),
            const SizedBox(height: 16),
            Text(
              l10n.displayModeSetupTitle,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _ThemeCard(
                    title: l10n.displayModeColorOption,
                    icon: Icons.phone_android,
                    selected: !einkMode,
                    onTap: () => _setDisplayMode(eink: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ThemeCard(
                    title: l10n.displayModeEinkOption,
                    icon: Icons.chrome_reader_mode_outlined,
                    selected: einkMode,
                    onTap: () => _setDisplayMode(eink: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              l10n.chooseTheme,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ThemeCard(
                    title: l10n.lightThemeShort,
                    icon: Icons.light_mode,
                    selected: mode == ThemeMode.light,
                    onTap: () {
                      ref
                          .read(themeModeProvider.notifier)
                          .setTheme(ThemeMode.light);
                    }),
                const SizedBox(width: 20),
                _ThemeCard(
                    title: l10n.darkThemeShort,
                    icon: Icons.dark_mode,
                    selected: mode == ThemeMode.dark,
                    onTap: () {
                      ref
                          .read(themeModeProvider.notifier)
                          .setTheme(ThemeMode.dark);
                    }),
              ],
            ),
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
  final VoidCallback onTap;

  const _ThemeCard({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 100),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.secondary.withValues(alpha: 0.1)
              : null,
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.secondary
                : Colors.grey,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon,
                size: 30,
                color:
                    selected ? Theme.of(context).colorScheme.secondary : null),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
