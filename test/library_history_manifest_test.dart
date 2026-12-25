import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/library_history_manifest.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemoryLibraryDb extends MyLibraryDb {
  _InMemoryLibraryDb() : super.internalForTest();

  final Map<String, MyBook> books = {};
  final Map<String, dynamic> prefs = {};

  @override
  Future<List<MyBook>> getAll() async => books.values.toList();

  @override
  Future<void> insert(MyBook book) async {
    books[book.id] = book;
  }

  @override
  Future<dynamic> getPreference(String key) async => prefs[key];

  @override
  Future<void> savePreference(String key, dynamic value) async {
    prefs[key] = value;
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('exports hidden .bookfinder_history.json and restores books + chapterSync after DB wipe',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('bf_manifest_test_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    // Create actual book files on disk.
    await File('${tempDir.path}/sf_novel.epub').writeAsString('epub-bytes');
    await File('${tempDir.path}/zlib_book.txt').writeAsString('txt-bytes');

    final oldDb = _InMemoryLibraryDb();
    await oldDb.insert(MyBook(
      id: 'sfacg:55555',
      title: 'SF测试轻小说',
      author: '作者甲',
      thumbnail: 'https://img.example/cover.jpg',
      link: 'https://book.sfacg.com/Novel/55555/',
      publisher: 'SF轻小说',
      info: '中文, 轻小说, 分章 · 已下载至：第20章（共 20 章）',
      format: 'epub',
      description: '简介内容',
      fileName: 'sf_novel.epub',
    ));
    await oldDb.insert(MyBook(
      id: 'zlib_999',
      title: 'ZLib整本测试',
      author: '作者乙',
      thumbnail: '',
      link: 'https://z-lib.gd/book/999/abc',
      publisher: 'Z-Library',
      info: 'Chinese, TXT',
      format: 'txt',
      description: '',
      fileName: 'zlib_book.txt',
    ));
    await oldDb.savePreference(
      'chapter_sync_sfacg:55555',
      jsonEncode({
        'chapterCount': 20,
        'lastChapterTitle': '第20章',
        'format': 'epub',
        'mirror': 'chapter://sfacg/55555',
      }),
    );

    final exported = await exportLibraryHistoryManifest(
      db: oldDb,
      storageDir: tempDir.path,
    );
    expect(exported, isTrue);

    final manifestFile = File('${tempDir.path}/$kLibraryHistoryManifestName');
    expect(await manifestFile.exists(), isTrue);

    // Simulate app uninstall + re-sign (fresh empty DB pointing at same folder).
    final freshDb = _InMemoryLibraryDb();
    final restoredCount = await importLibraryHistoryManifest(
      db: freshDb,
      storageDir: tempDir.path,
    );
    expect(restoredCount, 2);
    expect(freshDb.books.keys, containsAll(['sfacg:55555', 'zlib_999']));
    expect(freshDb.books['sfacg:55555']!.link,
        'https://book.sfacg.com/Novel/55555/');
    expect(freshDb.books['sfacg:55555']!.fileName, 'sf_novel.epub');

    final restoredSyncRaw =
        await freshDb.getPreference('chapter_sync_sfacg:55555');
    expect(restoredSyncRaw, isA<String>());
    final restoredSync = jsonDecode(restoredSyncRaw as String) as Map;
    expect(restoredSync['chapterCount'], 20);
    expect(restoredSync['mirror'], 'chapter://sfacg/55555');
  });
}
