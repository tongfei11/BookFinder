// Real pagination and clickable source-tab filtering tests for ResultPage.

// Dart imports:
import 'dart:async';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/components/book_card_widget.dart';
import 'package:openlib/ui/results_page.dart';

List<BookData> fakePage(int page, {String? source}) {
  return List.generate(
    20,
    (i) => BookData(
      title: 'Book $page-$i',
      author: 'Author $page$i',
      link: 'https://example.com/book/p$page-$i',
      md5: 'md5-p$page-$i',
      source: source,
    ),
  );
}

Future<List<BookData>> fakeSearch(SearchPageKey key) async {
  if (key.page >= 3) return [];
  await Future<void>.delayed(const Duration(milliseconds: 10));
  return fakePage(key.page);
}

Stream<SearchStreamUpdate> _streamFromFuture(Future<List<BookData>> future) {
  return Stream.fromFuture(future.then((books) {
    final source = books.isNotEmpty ? (books.first.source ?? '') : '';
    return SearchStreamUpdate(
      books: books,
      providerStatuses: const {},
      failedProviders: const [],
      isComplete: true,
      resultSource: source,
    );
  }));
}

void main() {
  Future<void> pumpResults(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        searchProviderToggles
            .overrideWith((ref) async => SearchProviderId.values.toSet()),
        searchProvider.overrideWith((ref, key) => fakeSearch(key)),
        searchStreamProvider
            .overrideWith((ref, key) => _streamFromFuture(fakeSearch(key))),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ResultPage(searchQuery: 'docker'),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
      'later-page error stops loading, can dismiss and retry without losing books',
      (tester) async {
    var fail = true;
    final calls = <int>[];
    Future<List<BookData>> load(SearchPageKey key) async {
      calls.add(key.page);
      if (key.page == 1) return fakePage(1);
      if (fail) throw StateError('temporary provider failure');
      return fakePage(key.page);
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [
        searchProviderToggles
            .overrideWith((ref) async => SearchProviderId.values.toSet()),
        searchProvider.overrideWith((ref, key) => load(key)),
        searchStreamProvider
            .overrideWith((ref, key) => _streamFromFuture(load(key))),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ResultPage(searchQuery: 'docker'),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(
        find.byType(CustomScrollView).first, const Offset(0, -4000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('pagination-error')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(BookInfoCard), findsWidgets);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    expect(find.byKey(const Key('pagination-error')), findsNothing);
    expect(find.byType(BookInfoCard), findsWidgets);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls.where((page) => page == 2).length, 2);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('pagination-error')), findsNothing);
  });

  testWidgets('source tabs filter merged results instantaneously and include All',
      (tester) async {
    final books = [
      BookData(
        title: 'Z-Library PIHKAL',
        link: 'https://z-lib.gd/book/1',
        md5: '1',
        source: 'Z-Library',
      ),
      BookData(
        title: 'LibGen PIHKAL',
        link: 'https://libgen.la/ads.php?md5=2',
        md5: '2',
        source: 'Library Genesis',
      ),
    ];

    await tester.pumpWidget(ProviderScope(
      overrides: [
        searchProviderToggles
            .overrideWith((ref) async => SearchProviderId.values.toSet()),
        searchProvider.overrideWith((ref, key) async => []),
        searchStreamProvider.overrideWith(
          (ref, key) => Stream.value(
            SearchStreamUpdate(
              books: books,
              providerStatuses: const {
                'zlibrary': ProviderSearchStatus(
                  providerId: 'zlibrary',
                  displayName: 'Z-Library',
                  phase: ProviderSearchPhase.completed,
                  resultCount: 1,
                ),
                'libgen': ProviderSearchStatus(
                  providerId: 'libgen',
                  displayName: 'Library Genesis',
                  phase: ProviderSearchPhase.completed,
                  resultCount: 1,
                ),
                'haodoo': ProviderSearchStatus(
                  providerId: 'haodoo',
                  displayName: '好读网',
                  phase: ProviderSearchPhase.completed,
                  resultCount: 0,
                ),
              },
              failedProviders: const [],
              isComplete: true,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ResultPage(searchQuery: 'pihkal'),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Old dropdown is gone; tab strip with All + providers is visible.
    expect(find.byKey(const Key('search-source-selector')), findsNothing);
    expect(find.byKey(const Key('source-tab-all')), findsOneWidget);
    expect(find.byKey(const Key('source-tab-zlibrary')), findsOneWidget);
    expect(find.byKey(const Key('source-tab-libgen')), findsOneWidget);
    expect(find.text('全部 · 2'), findsOneWidget);
    expect(find.text('Z-Library PIHKAL'), findsOneWidget);
    expect(find.text('LibGen PIHKAL'), findsOneWidget);

    // Filter to LibGen only.
    await tester.tap(find.byKey(const Key('source-tab-libgen')));
    await tester.pump();
    expect(find.text('LibGen PIHKAL'), findsOneWidget);
    expect(find.text('Z-Library PIHKAL'), findsNothing);

    // Filter to empty source shows empty action button back to All.
    await tester.tap(find.byKey(const Key('source-tab-haodoo')));
    await tester.pump();
    expect(find.text('好读网 暂无匹配结果'), findsOneWidget);
    await tester.tap(find.text('查看全部结果'));
    await tester.pump();
    expect(find.text('Z-Library PIHKAL'), findsOneWidget);
    expect(find.text('LibGen PIHKAL'), findsOneWidget);
  });

  test('page cache separates sources for the same query', () {
    expect(
      const SearchPageKey('pihkal', 1),
      isNot(const SearchPageKey('pihkal', 1, source: SearchProviderId.libgen)),
    );
  });

  testWidgets('renders the first page of results', (tester) async {
    await pumpResults(tester);
    expect(find.text('Book 1-0'), findsOneWidget);
    expect(find.byType(BookInfoCard), findsWidgets);
  });

  testWidgets('scrolling to the bottom loads the next page and appends',
      (tester) async {
    await pumpResults(tester);

    await tester.drag(
        find.byType(CustomScrollView).first, const Offset(0, -4000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final visiblePage2 = find
        .byWidgetPredicate(
            (w) => w is BookInfoCard && w.title.startsWith('Book 2-'))
        .evaluate()
        .length;
    expect(visiblePage2, greaterThan(0),
        reason: 'page 2 items must append after scrolling');
  });

  testWidgets('an empty page ends the pager instead of fetching forever',
      (tester) async {
    await pumpResults(tester);

    await tester.drag(
        find.byType(CustomScrollView).first, const Offset(0, -4000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(
        find.byType(CustomScrollView).first, const Offset(0, -8000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byWidgetPredicate(
          (w) => w is BookInfoCard && w.title.startsWith('Book 3-')),
      findsNothing,
    );
  });

  testWidgets('shows source chip on tagged results without redundant header line',
      (tester) async {
    Future<List<BookData>> fetchTagged(SearchPageKey key) async {
      if (key.page >= 2) return [];
      return fakePage(1, source: 'LibGen');
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [
        searchProviderToggles
            .overrideWith((ref) async => SearchProviderId.values.toSet()),
        searchProvider.overrideWith((ref, key) => fetchTagged(key)),
        searchStreamProvider
            .overrideWith((ref, key) => _streamFromFuture(fetchTagged(key))),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ResultPage(searchQuery: 'docker'),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('LibGen'), findsWidgets);
  });

  testWidgets('streaming updates render fast provider books before slower ones complete',
      (tester) async {
    final controller = StreamController<SearchStreamUpdate>();
    addTearDown(controller.close);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        searchProviderToggles
            .overrideWith((ref) async => SearchProviderId.values.toSet()),
        searchStreamProvider.overrideWith((ref, key) => controller.stream),
        searchProvider.overrideWith((ref, key) async => []),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ResultPage(searchQuery: '三体'),
      ),
    ));
    await tester.pump();

    controller.add(SearchStreamUpdate(
      books: [
        BookData(
          title: 'Z-Library Stream Book',
          link: 'https://z.example/book/1',
          md5: 'stream-1',
          source: 'Z-Library',
        ),
      ],
      providerStatuses: const {
        'zlibrary': ProviderSearchStatus(
          providerId: 'zlibrary',
          displayName: 'Z-Library',
          phase: ProviderSearchPhase.completed,
          resultCount: 1,
        ),
        'libgen': ProviderSearchStatus(
          providerId: 'libgen',
          displayName: 'Library Genesis',
          phase: ProviderSearchPhase.searching,
        ),
      },
      failedProviders: const [],
      isComplete: false,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Z-Library Stream Book'), findsOneWidget);
    expect(find.text('LibGen · Searching'), findsOneWidget);

    controller.add(SearchStreamUpdate(
      books: [
        BookData(
          title: 'Z-Library Stream Book',
          link: 'https://z.example/book/1',
          md5: 'stream-1',
          source: 'Z-Library',
        ),
        BookData(
          title: 'LibGen Stream Book',
          link: 'https://l.example/ads.php?md5=2',
          md5: 'stream-2',
          source: 'Library Genesis',
        ),
      ],
      providerStatuses: const {
        'zlibrary': ProviderSearchStatus(
          providerId: 'zlibrary',
          displayName: 'Z-Library',
          phase: ProviderSearchPhase.completed,
          resultCount: 1,
        ),
        'libgen': ProviderSearchStatus(
          providerId: 'libgen',
          displayName: 'Library Genesis',
          phase: ProviderSearchPhase.completed,
          resultCount: 1,
        ),
      },
      failedProviders: const [],
      isComplete: true,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Z-Library Stream Book'), findsOneWidget);
    expect(find.text('LibGen Stream Book'), findsOneWidget);
  });

  testWidgets(
      'renders clickable challengeRequired chips instead of 0 results in Chinese locale',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        searchProviderToggles
            .overrideWith((ref) async => SearchProviderId.values.toSet()),
        resultCoverProvider.overrideWith((ref, url) async => null),
        searchProvider.overrideWith((ref, key) async => []),
        searchStreamProvider.overrideWith(
          (ref, key) => Stream.value(
            SearchStreamUpdate(
              books: [
                BookData(
                  title: '活着',
                  author: '余华',
                  link: 'https://z.example/book/1',
                  md5: '123',
                  source: 'Z-Library',
                ),
              ],
              providerStatuses: const {
                'zlibrary': ProviderSearchStatus(
                  providerId: 'zlibrary',
                  displayName: 'Z-Library',
                  phase: ProviderSearchPhase.challengeRequired,
                  blockedUrl: 'https://z-lib.gd/s/%E4%BD%99%E5%8D%8E',
                ),
                'libgen': ProviderSearchStatus(
                  providerId: 'libgen',
                  displayName: 'Library Genesis',
                  phase: ProviderSearchPhase.challengeRequired,
                  blockedUrl: 'https://libgen.la/index.php?req=%E4%BD%99%E5%8D%8E',
                ),
              },
              failedProviders: const ['Z-Library', 'Library Genesis'],
              isComplete: true,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ResultPage(searchQuery: '余华'),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Z-Library · 需验证'), findsOneWidget);
    expect(find.text('LibGen · 需验证'), findsOneWidget);
    expect(find.text('Z-Library · 0'), findsNothing);
    expect(find.byIcon(Icons.verified_user_outlined), findsNWidgets(2));
    expect(find.text('语言: 未知'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
