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
import 'package:openlib/bookfinder/mirrors/provider_mirror_summary.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/state/state.dart';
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

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    PathProviderPlatform.instance = _FakePathProvider();
    Directory(_FakePathProvider.base).createSync(recursive: true);
  });

  Future<void> pumpPage(WidgetTester tester, {Locale? locale}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          readerPreferenceProvider.overrideWith((ref, format) async => 'ask'),
          installedReadersProvider.overrideWith((ref, format) async => []),
          serviceInstancesProvider
              .overrideWith((ref, service) async => const []),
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
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('renders streamlined MD3 sections, tiles, and hides removed bloat',
      (tester) async {
    await pumpPage(tester);

    for (final label in [
      'Search Providers',
      'Account & Downloads',
      'Reader',
      'Appearance',
      'About',
    ]) {
      expect(find.text(label), findsOneWidget,
          reason: 'section header "$label" must render');
    }

    for (final label in [
      'Z-Library Account & Quota',
      'Storage Location',
      'Verify challenges in background',
      'Manual Download Button',
      "Anna's Archive Donation Key",
      'EPUB reader',
      'PDF reader',
      'Language',
      'Theme',
      'E-Ink Display Mode',
      'Reduce Animations',
      'About OpenlibExtended',
      'Export Logs',
    ]) {
      expect(find.text(label), findsOneWidget,
          reason: 'tile "$label" must render');
    }

    for (final removed in [
      'Volume Keys Turn Pages',
      'Font Size',
      'Check for Updates',
      'Redo Onboarding',
      'Export Backup',
    ]) {
      expect(find.text(removed), findsNothing,
          reason: 'removed tile "$removed" must not render');
    }
  });

  testWidgets(
      'displays mirror status by default, unlocks source switches on Edit, and opens mirror test',
      (tester) async {
    await pumpPage(tester);

    expect(find.byKey(const Key('mirror-test-button')), findsOneWidget);
    expect(find.byKey(const Key('edit-providers-button')), findsOneWidget);

    expect(find.byKey(const Key('provider-status-annasArchive')), findsOneWidget);
    expect(find.byKey(const Key('provider-status-zlibrary')), findsOneWidget);
    expect(find.byKey(const Key('provider-switch-zlibrary')), findsNothing);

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
  });

  testWidgets('renders on compact phone widths without overflowing',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final width in [320.0, 360.0]) {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      await pumpPage(tester);
      expect(tester.takeException(), isNull, reason: 'width $width');
    }
  });

  testWidgets('page title stays pinned while settings scroll beneath it',
      (tester) async {
    await pumpPage(tester);
    final title = find.text('Settings');
    final titleBefore = tester.getTopLeft(title);
    final sectionBefore = tester.getTopLeft(find.text('Search Providers'));

    await tester.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.getTopLeft(title), titleBefore);
    expect(tester.getTopLeft(find.text('Search Providers')).dy,
        lessThan(sectionBefore.dy));
    expect(title.hitTestable(), findsOneWidget);
  });

  testWidgets('theme segmented button updates the provider state',
      (tester) async {
    await pumpPage(tester);

    final selector = find.byKey(const Key('theme-mode-selector'));
    await tester.scrollUntilVisible(
      selector,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Dark theme'));
    await tester.pump(const Duration(milliseconds: 200));

    final element = tester.element(find.byType(SettingsPage));
    final container = ProviderScope.containerOf(element);
    expect(container.read(themeModeProvider), ThemeMode.dark,
        reason: 'selecting Dark theme must update the provider state');
  });

  test('setTheme persists the selected mode', () async {
    final notifier = ThemeModeNotifier(ThemeMode.light);
    await notifier.setTheme(ThemeMode.dark);

    final saved = await MyLibraryDb.instance.getPreference('themeMode');
    expect(saved, 'dark',
        reason: 'setTheme must persist the mode to the preferences table');
  });
}
