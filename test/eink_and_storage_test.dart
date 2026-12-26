// Unit & widget tests for M2 E-Ink display mode, low-RAM animation reduction,
// 3-second download progress throttle, CJK filenames, SAF labels, and pagination.

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openlib/bookfinder/account/quota_status_capsule.dart';
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';
import 'package:openlib/bookfinder/display/display_settings.dart';
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/files.dart'
    show formatStorageDirectoryLabel, generateBookFileName;
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/book_info_page.dart';
import 'package:openlib/ui/components/book_card_widget.dart';
import 'package:openlib/ui/components/book_info_widget.dart';
import 'package:openlib/ui/results_page.dart';
import 'package:openlib/ui/settings_page.dart';
import 'package:openlib/ui/themes.dart';

class _FakeBookInfo {
  final String md5 = '7b2e2c05501894b229e309e39ec0d05d';
  final String link = 'https://z-lib.gd/book/7b2e2c0550/structure.html';
  final String title = 'Structure of Scientific Revolutions';
  final String author = 'Thomas S. Kuhn';
  final String publisher = 'University of Chicago Press';
  final String info = 'English [en], EPUB, 1.5MB, 2012';
  final String format = 'epub';
  final String? thumbnail = '';
  final String description = List.filled(40, 'Long book description line.').join('\n');
}

void main() {
  test('shouldAutoReduceAnimations checks 6 GiB boundary and manual override',
      () {
    const oneGiB = 1024 * 1024 * 1024;
    expect(shouldAutoReduceAnimations(totalRamBytes: 4 * oneGiB), isTrue);
    expect(shouldAutoReduceAnimations(totalRamBytes: 6 * oneGiB), isFalse);
    expect(shouldAutoReduceAnimations(totalRamBytes: 8 * oneGiB), isFalse);
    expect(shouldAutoReduceAnimations(totalRamBytes: null), isFalse);

    expect(
      shouldAutoReduceAnimations(totalRamBytes: 2 * oneGiB, userOverride: false),
      isFalse,
    );
    expect(
      shouldAutoReduceAnimations(totalRamBytes: 12 * oneGiB, userOverride: true),
      isTrue,
    );
  });

  test('shouldAutoEnableLowSpecMode checks 1.5 GiB boundary and manual override',
      () {
    const oneMiB = 1024 * 1024;
    expect(shouldAutoEnableLowSpecMode(totalRamBytes: 512 * oneMiB), isTrue);
    expect(shouldAutoEnableLowSpecMode(totalRamBytes: 1024 * oneMiB), isTrue);
    expect(shouldAutoEnableLowSpecMode(totalRamBytes: 1536 * oneMiB), isFalse);
    expect(shouldAutoEnableLowSpecMode(totalRamBytes: 2048 * oneMiB), isFalse);
    expect(shouldAutoEnableLowSpecMode(totalRamBytes: null), isFalse);

    expect(
      shouldAutoEnableLowSpecMode(
          totalRamBytes: 512 * oneMiB, userOverride: false),
      isFalse,
    );
    expect(
      shouldAutoEnableLowSpecMode(
          totalRamBytes: 4096 * oneMiB, userOverride: true),
      isTrue,
    );
  });

  testWidgets('configureImageCacheForDevice caps cache in lowSpecMode',
      (tester) async {
    configureImageCacheForDevice(lowSpecMode: true);
    expect(PaintingBinding.instance.imageCache.maximumSize, 20);
    expect(
      PaintingBinding.instance.imageCache.maximumSizeBytes,
      10 * 1024 * 1024,
    );
    configureImageCacheForDevice(lowSpecMode: false);
    expect(PaintingBinding.instance.imageCache.maximumSize, 1000);
    expect(
      PaintingBinding.instance.imageCache.maximumSizeBytes,
      100 * 1024 * 1024,
    );
  });

  test('einkTheme is pure black & white with zero splash or page transitions',
      () {
    expect(einkTheme.scaffoldBackgroundColor, Colors.white);
    expect(einkTheme.colorScheme.secondary, Colors.black);
    expect(einkTheme.splashFactory, NoSplash.splashFactory);
    expect(
      einkTheme.pageTransitionsTheme.builders[TargetPlatform.android],
      isA<NoTransitionsBuilder>(),
    );
  });

  test(
      'DownloadManager E-Ink progress throttle emits <= 1x per 3s and cancels immediately',
      () async {
    final dm = DownloadManager();
    var now = DateTime(2026, 6, 15, 12, 0, 0);
    dm.configureProgressThrottleForTest(
      enabled: true,
      interval: const Duration(seconds: 3),
      clock: () => now,
    );
    addTearDown(() => dm.configureProgressThrottleForTest(enabled: false));

    const taskId = 'throttle-task-1';
    final emitted = <List<DownloadTask>>[];
    final sub = dm.downloadsStream.listen((map) {
      emitted.add(map.values.toList());
    });
    addTearDown(sub.cancel);

    dm.putTaskForTest(DownloadTask(
      id: taskId,
      md5: 'abc123',
      title: 'Test Book',
      mirrors: const ['https://example.com/book.epub'],
      format: 'epub',
      link: 'https://example.com/md5/abc123',
      status: DownloadStatus.downloading,
    ));

    // Initial progress event emits immediately.
    dm.recordProgressForTest(taskId, 0.10, 100, 1000);
    await Future<void>.delayed(Duration.zero);
    expect(emitted.length, 1);

    // Burst inside 3 seconds must not trigger redraws.
    now = now.add(const Duration(seconds: 1));
    dm.recordProgressForTest(taskId, 0.25, 250, 1000);
    now = now.add(const Duration(seconds: 1));
    dm.recordProgressForTest(taskId, 0.40, 400, 1000);
    await Future<void>.delayed(Duration.zero);
    expect(emitted.length, 1);

    // At 3s boundary with changed integer %, emits once.
    now = now.add(const Duration(seconds: 1));
    dm.recordProgressForTest(taskId, 0.50, 500, 1000);
    await Future<void>.delayed(Duration.zero);
    expect(emitted.length, 2);

    // Even after 4 more seconds, identical rounded percentage (50%) does not emit.
    now = now.add(const Duration(seconds: 4));
    dm.recordProgressForTest(taskId, 0.50, 500, 1000);
    await Future<void>.delayed(Duration.zero);
    expect(emitted.length, 2);

    // Completion (100%) emits without waiting for interval.
    now = now.add(const Duration(milliseconds: 200));
    dm.recordProgressForTest(taskId, 1.0, 1000, 1000);
    await Future<void>.delayed(Duration.zero);
    expect(emitted.length, 3);

    // Cancel removes & emits immediately without waiting for any interval.
    now = now.add(const Duration(milliseconds: 100));
    dm.cancelDownload(taskId);
    await Future<void>.delayed(Duration.zero);
    expect(emitted.length, 4);
    expect(emitted.last, isEmpty);
  });

  test('generateBookFileName preserves CJK characters and ASCII PascalCase',
      () {
    expect(
      generateBookFileName(
        title: '三体（精校版）',
        format: 'epub',
        md5: '1234567890abcdef1234567890abcdef',
      ),
      '三体_精校版.epub',
    );
    expect(
      generateBookFileName(
        title: 'Clean Code (A Handbook)',
        format: 'epub',
        md5: '1234567890abcdef1234567890abcdef',
      ),
      'CleanCode_AHandbook.epub',
    );
  });

  test('formatStorageDirectoryLabel parses SAF content tree URIs cleanly', () {
    expect(
      formatStorageDirectoryLabel(
        'content://com.android.externalstorage.documents/tree/primary%3ABooks%2FBookFinder',
      ),
      'Books/BookFinder',
    );
    expect(
      formatStorageDirectoryLabel(
        'content://com.android.externalstorage.documents/tree/primary%3A%E7%94%B5%E5%AD%90%E4%B9%A6',
      ),
      '电子书',
    );
    expect(
      formatStorageDirectoryLabel(
        'content://com.android.externalstorage.documents/tree/primary%3ABooks%2F%E7%94%B5%E5%AD%90%E4%B9%A6',
      ),
      'Books/电子书',
    );
    expect(
      formatStorageDirectoryLabel(
        'content://com.android.externalstorage.documents/tree/primary%3A%E7%94%B5%E5%AD%90%E4%B9%A6%2F100%25',
      ),
      '电子书/100%',
    );
    expect(
      formatStorageDirectoryLabel('/storage/emulated/0/Books'),
      '/storage/emulated/0/Books',
    );
  });

  testWidgets('BookInfoCard hides covers and shows monochrome Downloaded badge',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          einkModeProvider.overrideWith((ref) => true),
          einkHideCoversProvider.overrideWith((ref) => true),
          checkIdExists.overrideWith((ref, id) async => true),
        ],
        child: MaterialApp(
          theme: einkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: BookInfoCard(
              title: 'Dune',
              author: 'Frank Herbert',
              publisher: 'Chilton Books',
              thumbnail: 'https://example.com/cover.jpg',
              info: 'English [en], EPUB, 2.0MB',
              link: 'https://example.com/md5/abc',
              md5: 'abc',
              source: 'Z-Library',
              onClick: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('Downloaded'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);
  });

  testWidgets(
      'BookInfoWidget places Play Books action button above collapsible description',
      (tester) async {
    tester.view.physicalSize = const Size(400, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final data = _FakeBookInfo();
    final actionKey = GlobalKey();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          einkModeProvider.overrideWith((ref) => true),
          einkHideCoversProvider.overrideWith((ref) => true),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          theme: einkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: BookInfoWidget(
              data: data,
              child: FilledButton(
                key: actionKey,
                onPressed: () {},
                child: const Text('下载'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('关于此电子书'), findsOneWidget);
    expect(find.byType(Card), findsNothing);
    final actionY = tester.getTopLeft(find.byKey(actionKey)).dy;
    final descY = tester.getTopLeft(find.text('关于此电子书')).dy;
    expect(actionY, lessThan(descY));

    // Collapsible toggle hides/shows description text cleanly.
    expect(find.text(data.description), findsOneWidget);
    await tester.tap(find.byKey(const Key('about-ebook-toggle')));
    await tester.pump();
    expect(find.text(data.description), findsNothing);
    await tester.tap(find.byKey(const Key('about-ebook-toggle')));
    await tester.pump();
    expect(find.text(data.description), findsOneWidget);
  });

  testWidgets(
      'ResultPage E-Ink pagination steps with Prev/Next buttons',
      (tester) async {
    tester.view.physicalSize = const Size(400, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final books = List.generate(
      12,
      (i) => BookData(
        title: 'E-Ink Book $i',
        author: 'Author $i',
        link: 'https://example.com/book/$i',
        md5: 'md5-$i',
        source: 'LibGen',
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          einkModeProvider.overrideWith((ref) => true),
          einkHideCoversProvider.overrideWith((ref) => true),
          reduceAnimationsProvider.overrideWith((ref) => true),
          checkIdExists.overrideWith((ref, id) async => false),
          searchStreamProvider.overrideWith(
            (ref, key) => Stream.value(SearchStreamUpdate(
              books: books,
              providerStatuses: const {},
              failedProviders: const [],
              isComplete: true,
              resultSource: 'LibGen',
            )),
          ),
        ],
        child: MaterialApp(
          theme: einkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ResultPage(searchQuery: 'dune'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('eink-page-indicator')), findsOneWidget);
    expect(find.textContaining('Page 1 /'), findsOneWidget);

    await tester.tap(find.byKey(const Key('eink-next-page')));
    await tester.pump();
    expect(find.textContaining('Page 2 /'), findsOneWidget);

    await tester.tap(find.byKey(const Key('eink-prev-page')));
    await tester.pump();
    expect(find.textContaining('Page 1 /'), findsOneWidget);
  });

  testWidgets('QuotaStatusCapsule renders guest, quota, exhausted, and cooldown',
      (tester) async {
    Future<void> pumpCapsule(Widget widget) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: widget),
          ),
        ),
      );
      await tester.pump();
    }

    await pumpCapsule(QuotaStatusCapsule(onTapOverride: () {}));
    expect(find.textContaining('Guest mode'), findsOneWidget);

    final creds = ZlibraryCredentials(
      userId: '1',
      userKey: 'k',
      savedAt: DateTime.now(),
    );
    await pumpCapsule(
      QuotaStatusCapsule(
        credentialsOverride: creds,
        quotaOverride: ZlibraryQuota(
          userId: '1',
          used: 3,
          limit: 10,
          isPremium: false,
          dayKey: localDayKey(DateTime.now()),
          fetchedAt: DateTime.now(),
        ),
        onTapOverride: () {},
      ),
    );
    expect(find.textContaining('Remaining: 7 / 10'), findsOneWidget);

    await pumpCapsule(
      QuotaStatusCapsule(
        credentialsOverride: creds,
        quotaOverride: ZlibraryQuota(
          userId: '1',
          used: 10,
          limit: 10,
          isPremium: false,
          dayKey: localDayKey(DateTime.now()),
          fetchedAt: DateTime.now(),
        ),
        onTapOverride: () {},
      ),
    );
    expect(find.textContaining('quota exhausted'), findsOneWidget);

    await pumpCapsule(
      QuotaStatusCapsule(
        rateLimitRemainingOverride: const Duration(seconds: 45),
        onTapOverride: () {},
      ),
    );
    expect(find.textContaining('45s'), findsOneWidget);
  });

  test('ThemeData.lerp succeeds across light/dark/eink themes', () {
    for (final pair in [
      (lightTheme, einkTheme),
      (einkTheme, lightTheme),
      (darkTheme, einkTheme),
      (einkTheme, darkTheme),
    ]) {
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final lerped = ThemeData.lerp(pair.$1, pair.$2, t);
        expect(lerped.colorScheme, isNotNull);
      }
    }
  });

  testWidgets(
      'toggling E-Ink mode on DisplaySettingsPage interpolates cleanly with no ErrorWidget',
      (tester) async {
    Future<void> pumpHarness({required ThemeMode initialTheme}) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            einkModeProvider.overrideWith((ref) => false),
            reduceAnimationsProvider.overrideWith((ref) => false),
            themeModeProvider.overrideWith(
              (ref) => ThemeModeNotifier(initialTheme),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              final einkMode = ref.watch(einkModeProvider);
              final reduceAnimations = ref.watch(reduceAnimationsProvider);
              final effectiveReduceMotion = einkMode || reduceAnimations;
              return MaterialApp(
                locale: const Locale('zh'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                theme: einkMode ? einkTheme : lightTheme,
                darkTheme: einkMode ? einkTheme : darkTheme,
                themeMode: einkMode
                    ? ThemeMode.light
                    : ref.watch(themeModeProvider),
                themeAnimationDuration: effectiveReduceMotion
                    ? Duration.zero
                    : kThemeAnimationDuration,
                home: Scaffold(
                  body: Column(
                    children: [
                      const Expanded(child: DisplaySettingsPage()),
                      Wrap(
                        children: [
                          FilledButton(
                            onPressed: () {},
                            child: const Text('Filled'),
                          ),
                          ElevatedButton(
                            onPressed: () {},
                            child: const Text('Elevated'),
                          ),
                          OutlinedButton(
                            onPressed: () {},
                            child: const Text('Outlined'),
                          ),
                          TextButton(
                            onPressed: () {},
                            child: const Text('Text'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
    }

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      await pumpHarness(initialTheme: mode);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DisplaySettingsPage)),
      );

      // OFF -> ON
      container.read(einkModeProvider.notifier).state = true;
      container.read(reduceAnimationsProvider.notifier).state = true;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull, reason: '$mode OFF->ON frame $i');
        expect(find.byType(ErrorWidget), findsNothing,
            reason: '$mode OFF->ON frame $i');
      }

      // ON -> OFF
      container.read(einkModeProvider.notifier).state = false;
      container.read(reduceAnimationsProvider.notifier).state = false;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull, reason: '$mode ON->OFF frame $i');
        expect(find.byType(ErrorWidget), findsNothing,
            reason: '$mode ON->OFF frame $i');
      }

      expect(find.byKey(const Key('theme-mode-selector')), findsOneWidget);
      expect(find.text('跟随系统'), findsOneWidget);
      expect(find.text('浅色主题'), findsOneWidget);
      expect(find.text('深色主题'), findsOneWidget);
    }
  });

  test('einkHideCoversProvider defaults to false so E-Ink shows covers', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(einkHideCoversProvider), isFalse);
  });

  testWidgets(
      'BookInfoWidget always renders cover box even when einkHideCovers is true and hides Open in site',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          einkModeProvider.overrideWith((ref) => true),
          einkHideCoversProvider.overrideWith((ref) => true),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          theme: einkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: BookInfoWidget(
              data: _FakeBookInfo(),
              child: const SizedBox(height: 48),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('book-detail-cover')), findsOneWidget);
    expect(find.byKey(const Key('book-detail-no-cover')), findsOneWidget);
    expect(find.text('无封面'), findsOneWidget);
    expect(find.text('在网页中打开'), findsNothing);
    expect(find.text('Open in site'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'BookInfoPage AppBar merges share/open into 复制地址 button and copies URL',
      (tester) async {
    String? copiedText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<dynamic, dynamic>;
        copiedText = args['text'] as String?;
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    const testUrl = 'https://z-lib.gd/book/abc123/dune.html';
    final info = BookInfoData(
      title: 'Dune',
      author: 'Frank Herbert',
      thumbnail: '',
      publisher: 'Chilton Books',
      info: 'English [en], EPUB, 2.0MB, 1965',
      link: testUrl,
      md5: 'abc123',
      format: 'epub',
      mirror: null,
      description: 'Sci-fi classic.',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookInfoProvider.overrideWith((ref, url) async => info),
          checkIdExists.overrideWith((ref, id) async => false),
          getBookByIdProvider.overrideWith((ref, id) async => null),
          activeDownloadsProvider.overrideWith((ref) => Stream.value({})),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const BookInfoPage(url: testUrl),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.share_outlined), findsNothing);
    expect(find.byKey(const Key('copy-book-link-button')), findsOneWidget);
    expect(find.text('复制地址'), findsOneWidget);

    await tester.tap(find.byKey(const Key('copy-book-link-button')));
    await tester.pump();
    expect(copiedText, testUrl);
    expect(find.text('已复制书籍链接'), findsOneWidget);
  });
}
