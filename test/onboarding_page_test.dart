import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/onboarding/onboarding_page.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakePathProvider extends PathProviderPlatform {
  Future<String> _dir(String name) async {
    final dir = Directory('/tmp/openlib_onboarding_test/$name');
    await dir.create(recursive: true);
    return dir.path;
  }

  @override
  Future<String?> getApplicationSupportPath() => _dir('support');

  @override
  Future<String?> getApplicationDocumentsPath() => _dir('documents');

  @override
  Future<String?> getTemporaryPath() => _dir('temp');

  @override
  Future<String?> getLibraryPath() => _dir('library');

  @override
  Future<String?> getExternalStoragePath() => _dir('external');
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    PathProviderPlatform.instance = _FakePathProvider();
    await MyLibraryDb.instance.database;
  });

  testWidgets(
      'starts on Display Mode page, adapts subsequent pages to E-Ink, and creates Download/BookFinder without deep default fallback',
      (tester) async {
    var permissionRequested = false;
    var downloadsFolderRequested = false;

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OnboardingPage(
            requestStoragePermissionOverride: () async {
              permissionRequested = true;
              return true;
            },
            ensureDownloadsFolderOverride: () async {
              downloadsFolderRequested = true;
              return '/storage/emulated/0/Download/BookFinder';
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 0 must be Display Mode & Theme (E-Ink choice first).
    expect(find.text('选择屏幕适配模式'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-mode-color')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-mode-eink')), findsOneWidget);
    expect(find.text('选择界面主题'), findsOneWidget);

    // Selecting E-Ink switches onboarding into E-Ink mode immediately and hides
    // the light/dark theme selector.
    await tester.tap(find.byKey(const Key('onboarding-mode-eink')));
    await tester.pumpAndSettle();
    expect(container.read(einkModeProvider), isTrue);
    expect(container.read(reduceAnimationsProvider), isTrue);
    expect(find.text('选择界面主题'), findsNothing);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, Colors.white);

    // Advance to Step 1 (Storage): jumps without animation in E-Ink mode.
    await tester.tap(find.byKey(const Key('onboarding-next-button')));
    await tester.pumpAndSettle();

    expect(find.text('书籍保存在哪里？'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-create-downloads-button')),
        findsOneWidget);
    expect(find.byKey(const Key('onboarding-pick-other-folder-button')),
        findsOneWidget);
    // Deep app-private default folder fallback must be gone.
    expect(find.text('暂用应用默认目录'), findsNothing);
    // Back button is available in E-Ink mode.
    expect(find.byKey(const Key('onboarding-back-button')), findsOneWidget);

    // Tapping primary CTA requests permission and creates Download/BookFinder.
    await tester
        .tap(find.byKey(const Key('onboarding-create-downloads-button')));
    await tester.pumpAndSettle();
    expect(permissionRequested, isTrue);
    expect(downloadsFolderRequested, isTrue);
    expect(
      find.text('/storage/emulated/0/Download/BookFinder'),
      findsOneWidget,
    );

    // Back button returns cleanly to Display Mode page.
    await tester.tap(find.byKey(const Key('onboarding-back-button')));
    await tester.pumpAndSettle();
    expect(find.text('选择屏幕适配模式'), findsOneWidget);

    // Ensure DB preference persisted (allow FFI SQLite worker to flush).
    final persisted = await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        try {
          return await MyLibraryDb.instance.getPreference('einkMode');
        } catch (_) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      }
      return null;
    });
    expect(persisted, 1);
  });
}
