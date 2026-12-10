import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/account/quota_status_capsule.dart';
import 'package:openlib/bookfinder/mirrors/provider_mirror_summary.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/main.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/categories_page.dart';
import 'package:openlib/ui/home_page.dart';
import 'package:openlib/ui/mylibrary_page.dart';
import 'package:openlib/ui/rankings_page.dart';
import 'package:openlib/ui/search_page.dart';
import 'package:openlib/ui/settings_page.dart';
import 'package:openlib/ui/themes.dart';
import 'package:openlib/ui/trending_page.dart';

InstanceView _view({
  required String host,
  bool enabled = true,
  SlumStatus status = SlumStatus.up,
  ProbeResult? probe,
  bool isCircuitOpen = false,
}) {
  return InstanceView(
    site: SlumSite(
      service: MirrorService.zlibrary,
      url: 'https://$host',
      host: host,
      status: status,
      protection: status == SlumStatus.protected
          ? Protection.cloudflare
          : Protection.none,
    ),
    enabled: enabled,
    probeResult: probe,
    isCircuitOpen: isCircuitOpen,
  );
}

void main() {
  group('ProviderMirrorSummary', () {
    test('fromInstances classifies empty, reachable, challenge, online, unavailable',
        () {
      expect(
        ProviderMirrorSummary.fromInstances(
          SearchProviderId.zlibrary,
          const [],
        ).level,
        ProviderHealthLevel.untested,
      );

      final reachable = ProviderMirrorSummary.fromInstances(
        SearchProviderId.zlibrary,
        [
          _view(
            host: 'fast.zlib.example',
            probe: ProbeResult(
              url: 'https://fast.zlib.example',
              host: 'fast.zlib.example',
              status: ProbeStatus.reachable,
              reachable: true,
              latencyMs: 88,
              probedAt: DateTime(2026, 1, 1),
            ),
          ),
          _view(
            host: 'slower.zlib.example',
            probe: ProbeResult(
              url: 'https://slower.zlib.example',
              host: 'slower.zlib.example',
              status: ProbeStatus.reachable,
              reachable: true,
              latencyMs: 210,
              probedAt: DateTime(2026, 1, 1),
            ),
          ),
          _view(host: 'disabled.zlib.example', enabled: false),
        ],
      );
      expect(reachable.level, ProviderHealthLevel.reachable);
      expect(reachable.reachableMirrors, 2);
      expect(reachable.totalMirrors, 3);
      expect(reachable.bestLatencyMs, 88);

      final challenge = ProviderMirrorSummary.fromInstances(
        SearchProviderId.annasArchive,
        [_view(host: 'aa.example', status: SlumStatus.protected)],
      );
      expect(challenge.level, ProviderHealthLevel.challenge);
      expect(challenge.challengeMirrors, 1);

      final online = ProviderMirrorSummary.fromInstances(
        SearchProviderId.libgen,
        [_view(host: 'lg.example', status: SlumStatus.up)],
      );
      expect(online.level, ProviderHealthLevel.online);
      expect(online.onlineMirrors, 1);

      final unavailable = ProviderMirrorSummary.fromInstances(
        SearchProviderId.zlibrary,
        [
          _view(host: 'down.example', status: SlumStatus.down),
          _view(host: 'tripped.example', isCircuitOpen: true),
        ],
      );
      expect(unavailable.level, ProviderHealthLevel.unavailable);
    });

    test('fromDirectProbe classifies null, reachable, challenge, and error', () {
      expect(
        ProviderMirrorSummary.fromDirectProbe(
          SearchProviderId.haodoo,
          'www.haodoo.net',
          null,
        ).level,
        ProviderHealthLevel.untested,
      );

      final ok = ProviderMirrorSummary.fromDirectProbe(
        SearchProviderId.kgbook,
        'kgbook.com',
        ProbeResult(
          url: 'https://kgbook.com',
          host: 'kgbook.com',
          status: ProbeStatus.reachable,
          reachable: true,
          latencyMs: 65,
          probedAt: DateTime(2026, 1, 1),
        ),
      );
      expect(ok.level, ProviderHealthLevel.reachable);
      expect(ok.bestLatencyMs, 65);
      expect(ok.host, 'kgbook.com');

      final challenge = ProviderMirrorSummary.fromDirectProbe(
        SearchProviderId.haodoo,
        'www.haodoo.net',
        ProbeResult(
          url: 'https://www.haodoo.net',
          host: 'www.haodoo.net',
          status: ProbeStatus.challengeSolvable,
          reachable: false,
          probedAt: DateTime(2026, 1, 1),
        ),
      );
      expect(challenge.level, ProviderHealthLevel.challenge);

      final err = ProviderMirrorSummary.fromDirectProbe(
        SearchProviderId.kgbook,
        'kgbook.com',
        ProbeResult(
          url: 'https://kgbook.com',
          host: 'kgbook.com',
          status: ProbeStatus.timeout,
          reachable: false,
          probedAt: DateTime(2026, 1, 1),
        ),
      );
      expect(err.level, ProviderHealthLevel.unavailable);
    });
  });

  group('MD3 Navigation, Home, and Rankings Layout', () {
    testWidgets(
        'MainScreen has 3 tabs, Home switches Search <-> History with quota at top of History, Rankings switches Trending <-> Categories',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            getTrendingBooks.overrideWith((ref) async => const []),
            activeDownloadsProvider.overrideWith((ref) => Stream.value({})),
            libraryBooksProvider.overrideWith((ref) async => const []),
            libraryTagsProvider.overrideWith((ref) async => const {}),
            zlibCredentialsProvider.overrideWith((ref) async => null),
            readerPreferenceProvider
                .overrideWith((ref, format) async => 'ask'),
            installedReadersProvider.overrideWith((ref, format) async => []),
            searchProviderToggles
                .overrideWith((ref) async => SearchProviderId.values.toSet()),
            providerMirrorSummaryProvider.overrideWith(
              (ref, id) async => ProviderMirrorSummary(
                providerId: id,
                level: ProviderHealthLevel.online,
                totalMirrors: 2,
                onlineMirrors: 2,
              ),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            theme: lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const MainScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // 3 bottom tabs in MD3 NavigationBar
      expect(find.byType(NavigationDestination), findsNWidgets(3));
      expect(find.text('首页'), findsOneWidget);
      expect(find.text('榜单'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);

      // Home starts on Search tab, and QuotaStatusCapsule is NOT inside SearchPage.
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byKey(const Key('home-top-switcher')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SearchPage),
          matching: find.byType(QuotaStatusCapsule),
        ),
        findsNothing,
      );

      // Switch Home top segmented control to Download History.
      await tester.tap(find.text('下载历史'));
      await tester.pumpAndSettle();

      // QuotaStatusCapsule sits at the top of Download History.
      expect(
        find.descendant(
          of: find.byType(MyLibraryPage),
          matching: find.byType(QuotaStatusCapsule),
        ),
        findsOneWidget,
      );

      // Switch bottom navigation to Rankings tab.
      await tester.tap(find.text('榜单'));
      await tester.pumpAndSettle();
      expect(find.byType(RankingsPage), findsOneWidget);
      expect(find.byKey(const Key('rankings-top-switcher')), findsOneWidget);
      expect(find.byType(TrendingPage), findsOneWidget);

      await tester.tap(find.text('分类浏览'));
      await tester.pumpAndSettle();
      expect(find.byType(GenresPage), findsOneWidget);

      // Switch bottom navigation to Settings tab.
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byKey(const Key('mirror-test-button')), findsOneWidget);
      expect(find.byKey(const Key('edit-providers-button')), findsOneWidget);

      // Flush MainScreen's 1-second startup mirror refresh timer cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
