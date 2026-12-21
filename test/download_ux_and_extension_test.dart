import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/annas_archieve.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/download_manager.dart';
import 'package:openlib/services/library_organization.dart';
import 'package:openlib/state/state.dart';
import 'package:openlib/ui/book_info_page.dart';
import 'package:openlib/ui/mylibrary_page.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestPaths extends PathProviderPlatform {
  static final String base =
      '/tmp/openlib_dl_ux_test_${DateTime.now().millisecondsSinceEpoch}_$pid';

  Future<String> _dir(String name) async {
    final dir = Directory('$base/$name');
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
}

class _SlowDownloadManager implements DownloadManager {
  final StreamController<Map<String, DownloadTask>> controller =
      StreamController<Map<String, DownloadTask>>.broadcast();
  Completer<bool>? gate;
  int calls = 0;

  @override
  Stream<Map<String, DownloadTask>> get downloadsStream => controller.stream;

  @override
  Map<String, DownloadTask> get activeDownloads => const {};

  @override
  Future<bool> addDownloadWithMirrorUrl(
      DownloadTask task, String mirrorUrl) async {
    calls++;
    if (gate != null) {
      return gate!.future;
    }
    return true;
  }

  @override
  Future<bool> addDownload(DownloadTask task) async {
    calls++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory saveDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final paths = _TestPaths();
    PathProviderPlatform.instance = paths;
    saveDir = Directory(await paths.getTemporaryPath() ?? '/tmp')
      ..createSync(recursive: true);
    await MyLibraryDb.instance
        .savePreference('bookStorageDirectory', saveDir.path);
  });

  group('Download button feedback & double-tap lockout', () {
    BookInfoData directBook() => BookInfoData(
          title: 'Designing Data-Intensive Applications',
          author: 'Martin Kleppmann',
          thumbnail: null,
          publisher: "O'Reilly",
          info: 'English [en], EPUB, 12.4 MB',
          link: 'https://example.org/book/ddia',
          md5: 'ddia_md5_lock_test',
          format: 'epub',
          mirror: 'https://cdn.example/ddia.epub',
          description: null,
          isFastDownload: true,
        );

    testWidgets(
        'renders Download / 下载, locks rapid double-taps, and reflects live progress',
        (tester) async {
      final manager = _SlowDownloadManager();
      addTearDown(manager.controller.close);
      final gate = Completer<bool>();
      manager.gate = gate;

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            checkIdExists.overrideWith((ref, id) async => false),
            getBookByIdProvider.overrideWith((ref, id) async => null),
            showManualDownloadButtonProvider.overrideWith((ref) => false),
            downloadManagerProvider.overrideWithValue(manager),
            activeDownloadsProvider
                .overrideWith((ref) => manager.controller.stream),
            myLibraryProvider.overrideWith((ref) async => const <MyBook>[]),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ActionButtonWidget(data: directBook())),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Add To My Library'), findsNothing);

      await tester.tap(find.text('Download'));
      await tester.pump();

      // Immediate preparing state + snackbar + button disabled.
      expect(find.text('Preparing...'), findsOneWidget);
      expect(find.text('Preparing download link, please wait...'),
          findsOneWidget);
      expect(manager.calls, 1);

      // Rapid second tap while blocked is ignored cleanly.
      await tester.tap(find.text('Preparing...'));
      await tester.pump();
      expect(manager.calls, 1);

      gate.complete(true);
      await tester.pump();
      await tester.pump();
      expect(find.text('Fast download started in background'), findsOneWidget);

      // Emit active downloading task with 45% progress.
      manager.controller.add({
        't1': DownloadTask(
          id: 't1',
          md5: 'ddia_md5_lock_test',
          title: 'Designing Data-Intensive Applications',
          mirrors: const ['https://cdn.example/ddia.epub'],
          format: 'epub',
          link: 'https://example.org/book/ddia',
          status: DownloadStatus.downloading,
          progress: 0.45,
          downloadedBytes: 45,
          totalBytes: 100,
        ),
      });
      await tester.pump();
      await tester.pump();
      expect(find.text('Downloading 45%'), findsOneWidget);

      // Fresh ProviderScope for Chinese locale check.
      final zhManager = _SlowDownloadManager();
      addTearDown(zhManager.controller.close);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            checkIdExists.overrideWith((ref, id) async => false),
            getBookByIdProvider.overrideWith((ref, id) async => null),
            showManualDownloadButtonProvider.overrideWith((ref) => false),
            downloadManagerProvider.overrideWithValue(zhManager),
            activeDownloadsProvider
                .overrideWith((ref) => zhManager.controller.stream),
            myLibraryProvider.overrideWith((ref) async => const <MyBook>[]),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: ActionButtonWidget(data: directBook())),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('下载'), findsOneWidget);
      expect(find.text('加入我的书库'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Downloads History UI & direct external reader open', () {
    testWidgets(
        'renders localized 下载历史 empty state and concise tap-to-open rows',
        (tester) async {
      // Empty state in Chinese
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            libraryBooksProvider.overrideWith((ref) async => []),
            libraryTagsProvider.overrideWith((ref) async => {}),
            activeDownloadsProvider.overrideWith((ref) => Stream.value({})),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: MyLibraryPage()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('下载历史'), findsOneWidget);
      expect(find.text('暂无下载记录'), findsOneWidget);

      // Populated Downloads History row with missing book.format but `.epub` filename
      final testFile = File('${saveDir.path}/三体_下载测试.epub')
        ..writeAsStringSync('epub bytes');
      addTearDown(() {
        if (testFile.existsSync()) testFile.deleteSync();
      });

      final readerCalls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('openlib/readers'),
        (call) async {
          readerCalls.add(call);
          return null;
        },
      );
      addTearDown(() => messenger.setMockMethodCallHandler(
          const MethodChannel('openlib/readers'), null));

      final rowBook = LibraryBook(
        book: MyBook(
          id: 'hist1',
          title: '三体',
          author: '刘慈欣',
          thumbnail: 'https://example.org/cover.jpg',
          link: 'https://example.org/book/santi',
          publisher: '重庆出版社',
          info: 'Chinese, 2.4 MB',
          format: '',
          description: '',
          fileName: '三体_下载测试.epub',
        ),
        tags: const {},
        status: ReadingStatus.unread,
        fileSizeBytes: 2516582,
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            libraryBooksProvider.overrideWith((ref) async => [rowBook]),
            libraryTagsProvider.overrideWith((ref) async => {}),
            activeDownloadsProvider.overrideWith((ref) => Stream.value({})),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: MyLibraryPage()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.text('EPUB'), findsOneWidget);
      expect(find.text('三体'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('三体'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      final openCalls =
          readerCalls.where((c) => c.method == 'open').toList();
      expect(openCalls, hasLength(1));
      expect(openCalls.single.arguments['mimeType'], 'application/epub+zip');
      expect(openCalls.single.arguments['path'], testFile.path);
    });
  });
}
