// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Project imports:
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';
import 'package:openlib/bookfinder/mirrors/provider_mirror_summary.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/slum_catalogue.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/about_page.dart';
import 'package:openlib/ui/instances_page.dart';
import 'package:openlib/ui/settings_page.dart';
import 'package:openlib/ui/themes.dart';

class _FakePathProvider extends PathProviderPlatform {
  static const base = '/tmp/openlib_settings_test';

  @override
  Future<String?> getApplicationSupportPath() async => base;

  @override
  Future<String?> getApplicationDocumentsPath() async => base;

  @override
  Future<String?> getTemporaryPath() async => base;

  @override
  Future<String?> getLibraryPath() async => base;
}

class _StubZlibQuotaNotifier extends ZlibraryQuotaNotifier {
  _StubZlibQuotaNotifier(this._initial)
      : super(ZlibraryAccountService.instance, autoLoad: false) {
    setQuota(_initial);
  }

  final ZlibraryQuota? _initial;

  @override
  Future<ZlibraryQuota?> refresh({String? origin}) async {
    setQuota(_initial);
    return _initial;
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    PathProviderPlatform.instance = _FakePathProvider();
    Directory(_FakePathProvider.base).createSync(recursive: true);
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    Locale? locale,
    InstanceManager? instanceManager,
    ZlibraryQuota? quota,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (instanceManager != null)
            instanceManagerProvider.overrideWithValue(instanceManager),
          readerPreferenceProvider.overrideWith((ref, format) async => 'ask'),
          installedReadersProvider.overrideWith((ref, format) async => []),
          serviceInstancesProvider
              .overrideWith((ref, service) async => const []),
          zlibCredentialsProvider.overrideWith((ref) async => quota == null
              ? null
              : ZlibraryCredentials(
                  userId: 'u1',
                  userKey: 'k1',
                  savedAt: DateTime.now(),
                )),
          zlibQuotaProvider
              .overrideWith((ref) => _StubZlibQuotaNotifier(quota)),
          searchProviderToggles
              .overrideWith((ref) async => SearchProviderId.values.toSet()),
          providerMirrorSummaryProvider.overrideWith((ref, id) async {
            return ProviderMirrorSummary(
              providerId: id,
              level: ProviderHealthLevel.reachable,
              totalMirrors: 3,
              reachableMirrors: 2,
              bestLatencyMs: 95,
              host: id == SearchProviderId.haodoo
                  ? 'www.haodoo.net'
                  : (id == SearchProviderId.kgbook ? 'kgbook.com' : null),
            );
          }),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: lightTheme,
          darkTheme: darkTheme,
          home: const Scaffold(body: SettingsPage()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets(
      'renders 2x2 source cards without Anna, Z-Lib account inside card, and 3 compact categories',
      (tester) async {
    final quota = ZlibraryQuota(
      userId: 'u1',
      used: 3,
      limit: 10,
      isPremium: false,
      dayKey: localDayKey(DateTime.now()),
      fetchedAt: DateTime.now(),
    );
    await pumpPage(tester, locale: const Locale('zh'), quota: quota);

    expect(find.byKey(const Key('source-cards-grid')), findsOneWidget);
    expect(find.byKey(const Key('provider-card-zlibrary')), findsOneWidget);
    expect(find.byKey(const Key('provider-card-libgen')), findsOneWidget);
    expect(find.byKey(const Key('provider-card-haodoo')), findsOneWidget);
    expect(find.byKey(const Key('provider-card-kgbook')), findsOneWidget);
    expect(find.text("Anna's Archive"), findsNothing);

    // Z-Library quota lives right inside the Z-Library card.
    expect(
      find.descendant(
        of: find.byKey(const Key('provider-card-zlibrary')),
        matching: find.byKey(const Key('zlib-card-account-row')),
      ),
      findsOneWidget,
    );
    expect(find.text('剩 7/10'), findsOneWidget);

    // Only 3 top-level category rows.
    expect(find.byKey(const Key('settings-nav-downloads')), findsOneWidget);
    expect(find.byKey(const Key('settings-nav-display')), findsOneWidget);
    expect(find.byKey(const Key('settings-nav-about')), findsOneWidget);

    // No Anna donation key or removed bloat.
    expect(find.textContaining('Donation'), findsNothing);
    expect(find.text('Volume Keys Turn Pages'), findsNothing);
  });

  testWidgets(
      'edit mode reveals per-card switches and top-right Nodes opens InstancesPage',
      (tester) async {
    await pumpPage(tester);

    expect(find.byKey(const Key('provider-switch-zlibrary')), findsNothing);
    expect(find.byKey(const Key('probe-source-zlibrary')), findsOneWidget);

    await tester.tap(find.byKey(const Key('edit-providers-button')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('provider-switch-zlibrary')), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);

    await tester.tap(find.byKey(const Key('edit-providers-button')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('provider-switch-zlibrary')), findsNothing);

    await tester.tap(find.byKey(const Key('mirror-test-button')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(InstancesPage), findsOneWidget);
    expect(find.byKey(const Key('instances-probe-zlibrary')), findsOneWidget);
    expect(find.byKey(const Key('instances-probe-libgen')), findsOneWidget);
    expect(find.byKey(const Key('instances-probe-welib')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('instances-probe-kgbook')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const Key('instances-probe-haodoo')), findsOneWidget);
    expect(find.byKey(const Key('instances-probe-kgbook')), findsOneWidget);
  });

  testWidgets('navigates into Download, Display, and About sub-pages cleanly',
      (tester) async {
    await pumpPage(tester);

    await tester.ensureVisible(find.byKey(const Key('settings-nav-downloads')));
    await tester.tap(find.byKey(const Key('settings-nav-downloads')));
    await tester.pumpAndSettle();
    expect(find.byType(DownloadSettingsPage), findsOneWidget);
    expect(find.text('Storage Location'), findsOneWidget);
    expect(find.text('EPUB reader'), findsOneWidget);
    expect(find.text('PDF reader'), findsOneWidget);
    expect(find.text('Verify challenges in background'), findsOneWidget);
    expect(find.text('Manual Download Button'), findsOneWidget);

    Navigator.of(tester.element(find.byType(DownloadSettingsPage))).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('settings-nav-display')));
    await tester.tap(find.byKey(const Key('settings-nav-display')));
    await tester.pumpAndSettle();
    expect(find.byType(DisplaySettingsPage), findsOneWidget);
    expect(find.byKey(const Key('theme-mode-selector')), findsOneWidget);
    await tester.tap(find.text('Dark theme'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
        tester.element(find.byType(DisplaySettingsPage)));
    expect(container.read(themeModeProvider), ThemeMode.dark);

    Navigator.of(tester.element(find.byType(DisplaySettingsPage))).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('settings-nav-about')));
    await tester.tap(find.byKey(const Key('settings-nav-about')));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.text('Export Logs'), findsOneWidget);
  });

  testWidgets('renders on compact phone widths without overflowing',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in [320.0, 360.0, 390.0]) {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      await pumpPage(tester);
      expect(tester.takeException(), isNull, reason: 'width $width');
    }
  });

  test('setTheme persists the selected mode', () async {
    final notifier = ThemeModeNotifier(ThemeMode.light);
    await notifier.setTheme(ThemeMode.dark);

    final saved = await MyLibraryDb.instance.getPreference('themeMode');
    expect(saved, 'dark');
  });

  test('probeDirectSite probes only the requested direct host', () async {
    final probed = <String>[];
    final fakeProber = _RecordingProber(probed);
    final manager = InstanceManager.forTest(
      catalogue: SlumCatalogue(store: MemoryPreferenceStore()),
      store: MemoryPreferenceStore(),
      prober: fakeProber,
    );

    final result = await manager.probeDirectSite('haodoo');
    expect(result.reachable, isTrue);
    expect(probed, [InstanceManager.directSiteUrls['haodoo']]);
    expect(manager.directProbeResultFor('haodoo'), isNotNull);
    expect(manager.directProbeResultFor('kgbook'), isNull);
  });
}

class _RecordingProber extends MirrorProber {
  _RecordingProber(this.probed);
  final List<String> probed;

  @override
  Future<ProbeResult> probeGeneric(
    String baseUrl, {
    Stopwatch? stopwatch,
  }) async {
    probed.add(baseUrl);
    return ProbeResult(
      url: baseUrl,
      host: Uri.parse(baseUrl).host,
      status: ProbeStatus.reachable,
      reachable: true,
      latencyMs: 42,
      probedAt: DateTime.now(),
    );
  }
}
