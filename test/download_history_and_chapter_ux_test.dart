import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/account/quota_status_capsule.dart';
import 'package:openlib/bookfinder/downloads/chapter_update_service.dart';
import 'package:openlib/core/book_models.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/library_book_details.dart';
import 'package:openlib/services/library_organization.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/book_info_page.dart';
import 'package:openlib/ui/components/file_buttons_widget.dart';
import 'package:openlib/ui/mybook_page.dart';
import 'package:openlib/ui/mylibrary_page.dart';

MyBook _makeBook({
  required String id,
  required String title,
  required String link,
  String author = '测试作者',
  String publisher = '',
  String info = '',
  String format = 'epub',
  String fileName = 'test.epub',
}) {
  return MyBook(
    id: id,
    title: title,
    author: author,
    thumbnail: '',
    link: link,
    publisher: publisher,
    info: info,
    description: '',
    format: format,
    fileName: fileName,
  );
}

class _FakeLibraryBookDetails extends LibraryBookDetails {
  _FakeLibraryBookDetails(this._book);
  final MyBook _book;

  @override
  Future<MyBook?> load(String id) async => _book;

  @override
  Future<MyBook?> refreshDescription(MyBook book) async => null;
}

void main() {
  testWidgets(
      'MyLibraryPage hides sort & zlib quota, shows source filter chips and chapter update button only when chapter books exist',
      (tester) async {
    final sfacgBook = LibraryBook(
      book: _makeBook(
        id: 'sfacg:12345',
        title: 'SF测试轻小说',
        link: 'https://book.sfacg.com/Novel/12345/',
        info: '中文, 轻小说, 分章 · 已下载至：第10章（共 10 章）',
        fileName: 'sf.epub',
      ),
    );
    final zlibBook = LibraryBook(
      book: _makeBook(
        id: 'zlib_abc',
        title: 'ZLib测试书籍',
        link: 'https://z-lib.gd/book/999/abc',
        fileName: 'zlib.epub',
      ),
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        libraryBooksProvider.overrideWith((ref) async => [sfacgBook, zlibBook]),
        libraryTagsProvider.overrideWith((ref) async => {}),
        activeDownloadsProvider.overrideWith((ref) => const Stream.empty()),
      ],
      child: const MaterialApp(
        locale: Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MyLibraryPage(asRoute: true),
      ),
    ));
    await tester.pumpAndSettle();

    // No sort menu and no Z-Library quota prompt.
    expect(find.byIcon(Icons.sort_rounded), findsNothing);
    expect(find.byType(QuotaStatusCapsule), findsNothing);

    // Chapter update button is shown in top-right because SFACG chapter book exists.
    expect(find.byKey(const Key('library-update-chapters-button')),
        findsOneWidget);
    expect(find.text('更新章节'), findsOneWidget);

    // Source filter strip matches search results style and filters list.
    expect(find.byKey(const Key('library-source-tabs')), findsOneWidget);
    expect(find.text('全部 · 2'), findsOneWidget);
    expect(find.text('SF轻小说 · 1'), findsOneWidget);
    expect(find.text('Z-Library · 1'), findsOneWidget);
    expect(find.text('SF测试轻小说'), findsOneWidget);
    expect(find.text('ZLib测试书籍'), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-source-tab-SF轻小说')));
    await tester.pumpAndSettle();
    expect(find.text('SF测试轻小说'), findsOneWidget);
    expect(find.text('ZLib测试书籍'), findsNothing);

    await tester.tap(find.byKey(const Key('library-source-tab-all')));
    await tester.pumpAndSettle();
    expect(find.text('SF测试轻小说'), findsOneWidget);
    expect(find.text('ZLib测试书籍'), findsOneWidget);
  });

  testWidgets(
      'MyLibraryPage hides 更新章节 button when there are no chaptered books',
      (tester) async {
    final zlibBook = LibraryBook(
      book: _makeBook(
        id: 'zlib_only',
        title: '普通整本电子书',
        link: 'https://z-lib.gd/book/123/xyz',
        fileName: 'plain.epub',
      ),
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        libraryBooksProvider.overrideWith((ref) async => [zlibBook]),
        libraryTagsProvider.overrideWith((ref) async => {}),
        activeDownloadsProvider.overrideWith((ref) => const Stream.empty()),
      ],
      child: const MaterialApp(
        locale: Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MyLibraryPage(asRoute: true),
      ),
    ));
    await tester.pumpAndSettle();

    expect(
        find.byKey(const Key('library-update-chapters-button')), findsNothing);
    expect(find.byIcon(Icons.sort_rounded), findsNothing);
    expect(find.byType(QuotaStatusCapsule), findsNothing);
  });

  testWidgets(
      'ActionButtonWidget refreshes to Open/Delete buttons when SFACG chapter download completes even with mutated task reference',
      (tester) async {
    var existsInDb = false;
    final downloadsController =
        StreamController<Map<String, DownloadTask>>.broadcast();
    addTearDown(downloadsController.close);

    final sfData = BookInfoData(
      title: 'SF轻小说测试',
      author: '作者A',
      thumbnail: null,
      link: 'https://book.sfacg.com/Novel/77777/',
      md5: 'sfacg:77777',
      publisher: 'SF轻小说',
      info: '中文, 轻小说, 分章',
      description: null,
      format: 'epub',
      mirror: 'chapter://sfacg/77777',
    );
    final savedBook = _makeBook(
      id: 'sfacg:77777',
      title: 'SF轻小说测试',
      link: 'https://book.sfacg.com/Novel/77777/',
      format: 'epub',
      fileName: 'sf77777.epub',
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        checkIdExists('sfacg:77777').overrideWith((ref) async => existsInDb),
        getBookByIdProvider('sfacg:77777')
            .overrideWith((ref) async => existsInDb ? savedBook : null),
        activeDownloadsProvider.overrideWith((ref) => downloadsController.stream),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ActionButtonWidget(data: sfData)),
      ),
    ));
    await tester.pumpAndSettle();

    // Initially not downloaded: shows 合并下载 EPUB button.
    expect(find.byKey(const Key('chapter-download-epub-button')), findsOneWidget);
    expect(find.byType(FileOpenAndDeleteButtons), findsNothing);

    // Emit downloading state, then mutate the SAME task object to completed
    // (reproducing the original SFACG refresh bug).
    final task = DownloadTask(
      id: 'sfacg:77777_1',
      md5: 'sfacg:77777',
      title: 'SF轻小说测试',
      mirrors: const [],
      format: 'epub',
      link: 'https://book.sfacg.com/Novel/77777/',
      status: DownloadStatus.downloading,
      progress: 0.5,
      statusLabel: '第 5/10 章',
    );
    downloadsController.add({task.id: task.copyWith()});
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('50%'), findsOneWidget);

    existsInDb = true;
    task.status = DownloadStatus.completed;
    task.progress = 1.0;
    downloadsController.add({task.id: task.copyWith()});
    await tester.pump();
    await tester.pumpAndSettle();

    // Now immediately refreshed to Open + Delete buttons!
    expect(find.byType(FileOpenAndDeleteButtons), findsOneWidget);
    expect(find.byKey(const Key('chapter-check-update-button')), findsOneWidget);
  });

  testWidgets(
      'BookPage renders in-place update check & update download without navigating to BookInfoPage',
      (tester) async {
    final chapterBook = _makeBook(
      id: 'sfacg:88888',
      title: '本地分章详情测试',
      link: 'https://book.sfacg.com/Novel/88888/',
      info: '中文, 轻小说, 分章 · 已下载至：第12章（共 12 章）',
      format: 'epub',
      fileName: 'sf88888.epub',
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        libraryBookDetailsProvider
            .overrideWithValue(_FakeLibraryBookDetails(chapterBook)),
        activeDownloadsProvider.overrideWith((ref) => const Stream.empty()),
        chapterUpdateResultsProvider.overrideWith((ref) => {
              'sfacg:88888': const ChapterUpdateCheckResult(
                bookId: 'sfacg:88888',
                latestCount: 15,
                previousCount: 12,
                latestTitle: '第15章 新的开始',
                previousTitle: '第12章',
              ),
            }),
      ],
      child: const MaterialApp(
        locale: Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BookPage(id: 'sfacg:88888'),
      ),
    ));
    await tester.pumpAndSettle();

    // In-place check update and download update buttons are shown directly on BookPage.
    expect(find.text('前往源站详情 · 检测更新'), findsNothing);
    expect(find.byKey(const Key('mybook-check-update-button')), findsOneWidget);
    expect(
        find.byKey(const Key('mybook-download-update-button')), findsOneWidget);
    expect(find.text('发现 3 个新章节（最新：第15章 新的开始）'), findsOneWidget);
  });
}
