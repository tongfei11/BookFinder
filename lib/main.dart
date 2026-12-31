// Dart imports:
import 'dart:async';
import 'dart:io' show Platform;

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Project imports:
import 'package:openlib/bookfinder/update/automatic_update.dart';
import 'package:openlib/ui/about_page.dart' show showReleaseDialog;
import 'package:openlib/bookfinder/display/display_settings.dart';
import 'package:openlib/bookfinder/downloads/chapter_update_service.dart';
import 'package:openlib/bookfinder/lite/lite_bridge.dart';
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/l10n/locale_resolution.dart';
import 'package:openlib/services/challenge_html_cache.dart';
import 'package:openlib/services/database.dart' show MyLibraryDb;
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/download_notification.dart';
import 'package:openlib/services/files.dart'
    show moveFilesToAndroidInternalStorage;
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/platform_utils.dart';
import 'package:openlib/services/webview_challenge_solver.dart';
import 'package:openlib/state/state.dart'
    show
        ThemeModeNotifier,
        backgroundVerificationProvider,
        cookieProvider,
        deviceTotalRamBytesProvider,
        einkHideCoversProvider,
        einkModeProvider,
        installedReadersProvider,
        localeOverrideProvider,
        lowSpecModeProvider,
        mirrorStatusRevisionProvider,
        reduceAnimationsProvider,
        selectedFileTypeState,
        selectedIndexProvider,
        selectedLanguageState,
        selectedSortState,
        selectedTypeState,
        selectedYearState,
        showManualDownloadButtonProvider,
        syncTraditionalSimplifiedProvider,
        themeModeProvider,
        userAgentProvider,
        zlibQuotaProvider;
import 'package:openlib/ui/challenge_solver_page.dart';
import 'package:openlib/ui/components/app_navigation_bar.dart';
import 'package:openlib/ui/components/md3_transitions.dart';
import 'package:openlib/ui/home_page.dart';
import 'package:openlib/ui/onboarding/onboarding_page.dart';
import 'package:openlib/ui/rankings_page.dart';
import 'package:openlib/ui/settings_page.dart';
import 'package:openlib/ui/themes.dart';

/// Headless Dart entrypoint used by native Android [LiteActivity] on
/// <1.5 GiB RAM / SwiftShader E-Ink devices so no FlutterView is attached.
@pragma('vm:entry-point')
Future<void> liteMain() async {
  await runLiteBridge();
}

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  MyLibraryDb dataBase = MyLibraryDb.instance;

  await NetworkConfigService.instance.load();
  await InstanceManager().loadDirectSiteOverrides();
  DownloadManager().chapterSourceResolver = resolveChapterSource;
  await DownloadManager().initialize();

  ThemeMode startThemeMode = await ThemeModeNotifier.getInitialTheme();

  bool showManualDownloadButton = await dataBase
              .getPreference('showManualDownloadButton')
              .catchError((e) => null) ==
          0
      ? false
      : true;

  final totalRamBytes = await AndroidPlatformBridge.getTotalRamBytes();
  final einkPrefRaw =
      await dataBase.getPreference('einkMode').catchError((e) => null);
  final bool einkMode = einkPrefRaw == 1 || einkPrefRaw == true;

  final lowSpecPrefRaw =
      await dataBase.getPreference('lowSpecMode').catchError((e) => null);
  final bool? lowSpecOverride = lowSpecPrefRaw == null
      ? null
      : (lowSpecPrefRaw == 1 || lowSpecPrefRaw == true);
  final bool lowSpecMode = shouldAutoEnableLowSpecMode(
    totalRamBytes: totalRamBytes,
    userOverride: lowSpecOverride,
  );
  configureImageCacheForDevice(lowSpecMode: lowSpecMode);

  final bool syncTraditionalSimplified = !lowSpecMode;

  final reduceAnimPrefRaw =
      await dataBase.getPreference('reduceAnimations').catchError((e) => null);
  final bool? reduceOverride = reduceAnimPrefRaw == null
      ? null
      : (reduceAnimPrefRaw == 1 || reduceAnimPrefRaw == true);
  final bool reduceAnimations = einkMode ||
      lowSpecMode ||
      shouldAutoReduceAnimations(
        totalRamBytes: totalRamBytes,
        userOverride: reduceOverride,
      );

  final hideCoversRaw =
      await dataBase.getPreference('einkHideCovers').catchError((e) => null);
  final bool einkHideCovers = hideCoversRaw == null
      ? lowSpecMode
      : (hideCoversRaw == 1 || hideCoversRaw == true);

  DownloadManager().einkThrottleEnabled = einkMode || lowSpecMode;

  // Stored as 0 = off; 1 = on; missing defaults to OFF on ultra-low-RAM
  // devices (Chromium HeadlessWebView eats 150-250 MB) and ON otherwise.
  final bgVerifyRaw = await dataBase
      .getPreference('backgroundVerification')
      .catchError((e) => null);
  bool backgroundVerification = bgVerifyRaw == null
      ? !lowSpecMode
      : (bgVerifyRaw != 0 && bgVerifyRaw != false);
  WebviewChallengeSolver.headlessEnabled = backgroundVerification;

  String browserUserAgent = await dataBase.getBrowserOptions('userAgent');
  String browserCookie = await dataBase.getBrowserOptions('cookie');

  // Load search filter preferences
  String savedType = await dataBase
          .getPreference('filterType')
          .catchError((e) => 'All') as String? ??
      'All';
  String savedSort = await dataBase
          .getPreference('filterSort')
          .catchError((e) => 'Most Relevant') as String? ??
      'Most Relevant';
  String savedFileType = await dataBase
          .getPreference('filterFileType')
          .catchError((e) => 'All') as String? ??
      'All';
  String savedLanguage = await dataBase
          .getPreference('filterLanguage')
          .catchError((e) => 'All') as String? ??
      'All';
  String savedYear = await dataBase
          .getPreference('filterYear')
          .catchError((e) => 'All') as String? ??
      'All';

  // Load saved language override; empty or unknown values follow the
  // system locale.
  final savedLocaleCode = await dataBase
          .getPreference('locale')
          .catchError((e) => '') as String? ??
      '';
  final startLocale = savedAppLocale(savedLocaleCode, AppLocalizations.supportedLocales);

  // Check onboarding status
  bool onboardingCompleted = await dataBase
          .getPreference('onboardingCompleted')
          .catchError((e) => 0) ==
      1;

  if (Platform.isAndroid) {
    // Android-specific setup for system UI overlay colors
    ThemeModeNotifier.updateSystemUi(einkMode ? ThemeMode.light : startThemeMode);
    await moveFilesToAndroidInternalStorage();
  }

  // When the invisible (headless) DDoS solve fails on mobile, show the
  // solver as a visible page instead - the user watches the check clear
  // and the app closes the page as soon as the HTML is captured.
  WebviewChallengeSolver.visibleSolverFallback = (url) async {
    final context = _navigatorKey.currentContext;
    if (context == null) return null;
    final solved = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChallengeSolverPage(url: url)),
    );
    return solved == true ? ChallengeHtmlCache.get(url) : null;
  };

  runApp(
    ProviderScope(
      overrides: [
        themeModeProvider
            .overrideWith((ref) => ThemeModeNotifier(startThemeMode)),
        localeOverrideProvider.overrideWith((ref) => startLocale),
        showManualDownloadButtonProvider
            .overrideWith((ref) => showManualDownloadButton),
        backgroundVerificationProvider
            .overrideWith((ref) => backgroundVerification),
        userAgentProvider.overrideWith((ref) => browserUserAgent),
        cookieProvider.overrideWith((ref) => browserCookie),
        selectedTypeState.overrideWith((ref) => savedType),
        selectedSortState.overrideWith((ref) => savedSort),
        selectedFileTypeState.overrideWith((ref) => savedFileType),
        selectedLanguageState.overrideWith((ref) => savedLanguage),
        selectedYearState.overrideWith((ref) => savedYear),
        syncTraditionalSimplifiedProvider
            .overrideWith((ref) => syncTraditionalSimplified),
        deviceTotalRamBytesProvider.overrideWith((ref) => totalRamBytes),
        einkModeProvider.overrideWith((ref) => einkMode),
        lowSpecModeProvider.overrideWith((ref) => lowSpecMode),
        reduceAnimationsProvider.overrideWith((ref) => reduceAnimations),
        einkHideCoversProvider.overrideWith((ref) => einkHideCovers),
      ],
      child: MyApp(
        onboardingCompleted: onboardingCompleted,
      ),
    ),
  );
}

/// Scrolling tuned for the snappy complaint on newer Androids: touch
/// input gets momentum-based physics with a clamped stop at the edges
/// (no iOS-style bounce-back), so lists decelerate naturally instead of
/// halting on a dime when the finger lifts.
class _SmoothScrollBehavior extends MaterialScrollBehavior {
  const _SmoothScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      decelerationRate: ScrollDecelerationRate.fast,
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}

class _EinkScrollBehavior extends MaterialScrollBehavior {
  const _EinkScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}

/// Global navigator so the challenge-solver fallback (a service, not a
/// widget) can push the visible solver page from anywhere.
final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends ConsumerWidget {
  final bool onboardingCompleted;
  const MyApp({super.key, this.onboardingCompleted = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final einkMode = ref.watch(einkModeProvider);
    final lowSpecMode = ref.watch(lowSpecModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final effectiveReduceMotion = einkMode || lowSpecMode || reduceAnimations;
    final activeLight = einkMode
        ? einkTheme
        : (effectiveReduceMotion ? applyReducedMotion(lightTheme) : lightTheme);
    final activeDark = einkMode
        ? einkTheme
        : (effectiveReduceMotion ? applyReducedMotion(darkTheme) : darkTheme);
    final effectiveThemeMode =
        einkMode ? ThemeMode.light : ref.watch(themeModeProvider);

    return MaterialApp(
      navigatorKey: _navigatorKey,
      scrollBehavior: effectiveReduceMotion
          ? const _EinkScrollBehavior()
          : const _SmoothScrollBehavior(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      localeListResolutionCallback: resolveAppLocale,
      locale: ref.watch(localeOverrideProvider),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: effectiveReduceMotion,
          ),
          child: child!,
        );
      },
      debugShowCheckedModeBanner: false,
      title: 'BookFinder',
      theme: activeLight,
      darkTheme: activeDark,
      themeMode: effectiveThemeMode,
      themeAnimationDuration:
          effectiveReduceMotion ? Duration.zero : kThemeAnimationDuration,
      home: !onboardingCompleted
          ? const OnboardingPage()
          : const MainScreen(),
    );
  }
}

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen>
    with WidgetsBindingObserver {
  static const List<Widget> _widgetOptions = <Widget>[
    HomePage(),
    RankingsPage(),
    SettingsPage(),
  ];

  final Set<int> _visitedTabs = {0};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleUpdate();
    InstanceManager().statusRevision.addListener(_onMirrorStatusChanged);
    // Request notification permission after first frame (only on mobile)
    if (PlatformUtils.isMobile) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkAndRequestNotificationPermission();
      });
    }
    // Pull the mirror list from open-slum.org so the first search does
    // not wait on it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshMirrorsOnStartup();
    });
  }

  Timer? _updateTimer;
  bool get _canPrompt => mounted &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      ModalRoute.isCurrentOf(context) == true;

  void _scheduleUpdate() {
    _updateTimer?.cancel();
    _updateTimer = Timer(const Duration(seconds: 10), () async {
      if (!_canPrompt) return;
      final result = await AutomaticUpdate.instance.check();
      if (result != null && mounted && _canPrompt) {
        await showReleaseDialog(context, result, automatic: true);
      }
    });
  }

  @override
  void didHaveMemoryPressure() {
    super.didHaveMemoryPressure();
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android suspends the process soon after the user leaves the app,
    // which cuts sockets mid-download ("Connection closed while
    // receiving data"). Coming back to the foreground, every paused or
    // failed download continues from its partial file instead of dying.
    if (state == AppLifecycleState.resumed) {
      _scheduleUpdate();
      ref.invalidate(installedReadersProvider);
      DownloadManager().resumeInterruptedDownloads();
    }
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    InstanceManager().statusRevision.removeListener(_onMirrorStatusChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onMirrorStatusChanged() {
    if (!mounted) return;
    ref.read(mirrorStatusRevisionProvider.notifier).state++;
  }

  Future<void> _refreshMirrorsOnStartup() async {
    // On <1.5 GiB / weak-CPU devices, skip eager startup mirror probing so
    // the single-core CPU stays free for user input; mirrors load lazily on
    // first search or manual refresh.
    if (ref.read(lowSpecModeProvider)) return;
    // Small delay to let the UI settle first.
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    await InstanceManager().refreshOnStartup();
    if (!mounted) return;
    ref.read(mirrorStatusRevisionProvider.notifier).state++;
    await ref.read(zlibQuotaProvider.notifier).refresh();
  }

  Future<void> _checkAndRequestNotificationPermission() async {
    // Skip on desktop platforms
    if (PlatformUtils.isDesktop) return;

    // Check if we should show the permission dialog
    final prefs = MyLibraryDb.instance;
    final hasAskedBefore = await prefs
        .getPreference('hasAskedNotificationPermission')
        .catchError((_) => 0);

    if (hasAskedBefore == 0) {
      // Check current permission status
      final notificationService = DownloadNotificationService();
      final currentStatus =
          await notificationService.checkNotificationPermission();

      if (!currentStatus && mounted) {
        // Show the contextual dialog first
        _showNotificationPermissionDialog();
      } else {
        // Already granted, just mark as asked
        await prefs.savePreference('hasAskedNotificationPermission', 1);
      }
    }
  }

  void _showNotificationPermissionDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final theme = Theme.of(context);
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          icon: Icon(
            Icons.notifications_active_outlined,
            color: theme.colorScheme.primary,
          ),
          title: Text(l10n.enableNotifications),
          content: Text(
            l10n.notificationsExplanation,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // Don't mark as asked so we can ask again later
              },
              child: Text(l10n.maybeLater),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop();
                // Request permission when user clicks Enable
                await DownloadNotificationService()
                    .requestNotificationPermission();
                // Mark that we've asked
                await MyLibraryDb.instance
                    .savePreference('hasAskedNotificationPermission', 1);
              },
              child: Text(l10n.enable),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex =
        ref.watch(selectedIndexProvider).clamp(0, _widgetOptions.length - 1);
    final lowSpecMode = ref.watch(lowSpecModeProvider);
    final noMotion = ref.watch(einkModeProvider) ||
        lowSpecMode ||
        ref.watch(reduceAnimationsProvider);
    _visitedTabs.add(selectedIndex);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ClipRect(
          child: Md3TabFadeThrough(
            activeIndex: selectedIndex,
            noMotion: noMotion,
            child: IndexedStack(
              index: selectedIndex,
              children: [
                for (var i = 0; i < _widgetOptions.length; i++)
                  _visitedTabs.contains(i)
                      ? _widgetOptions[i]
                      : const SizedBox.shrink(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: AppNavigationBar(
        selectedIndex: selectedIndex,
        onSelected: (index) {
          ref.read(selectedIndexProvider.notifier).state = index;
        },
      ),
    );
  }
}
