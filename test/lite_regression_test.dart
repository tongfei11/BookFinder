import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/recommendations/locale_recommendations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/files.dart' as files;
import 'package:openlib/services/library_history_manifest.dart';

class _Db extends MyLibraryDb {
  _Db(this.dir) : super.internalForTest();
  final Directory dir;
  String? storageOverride;
  final deleted = <String>[];
  final cleared = <String>[];

  @override
  Future<dynamic> getPreference(String key) async => storageOverride ?? dir.path;
  @override
  Future<void> delete(String id) async {
    deleted.add(id);
  }

  @override
  Future<void> deleteBookState(String name) async {
    cleared.add(name);
  }

  @override
  Future<List<MyBook>> getAll() async => [];
}

void main() {
  group('library deletion', () {
    late _Db db;
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('bf_delete_');
      final original = files.dataBase;
      files.dataBase = db = _Db(dir);
      addTearDown(() async {
        files.dataBase = original;
        if (await dir.exists()) await dir.delete(recursive: true);
      });
    });

    test('manifest failure is distinct from a failed book deletion', () async {
      await Directory(dir.path + '/' + kLibraryHistoryManifestName).create();
      final file = await File(dir.path + '/id.epub').create();
      expect(await files.deleteLibraryBook('id', 'epub'), isFalse);
      expect(await file.exists(), isFalse);
      expect(db.deleted, ['id']);
    });

    test('failed file and SAF deletes preserve the record and reading state',
        () async {
      await Directory('${dir.path}/book.epub').create();
      for (final name in [
        'book.epub',
        'content://provider/book',
        '../other.epub'
      ]) {
        await expectLater(files.deleteLibraryBook('id', 'epub', fileName: name),
            throwsA(isA<FileSystemException>()));
      }
      expect(db.deleted, isEmpty);
      expect(db.cleared, isEmpty);
    });

    test('clears stale local entries after changing to SAF storage', () async {
      final original = await File('${dir.path}/id.epub').create();
      db.storageOverride = 'content://provider/tree/books';
      await files.deleteLibraryBook('id', 'epub');
      expect(db.deleted, ['id']);
      expect(db.cleared, ['id.epub']);
      expect(await original.exists(), isTrue);
    });

    test('clears stale entries when the local directory is gone', () async {
      await dir.delete(recursive: true);
      await files.deleteLibraryBook('id', 'epub');
      expect(db.deleted, ['id']);
      expect(db.cleared, ['id.epub']);
    });

    test('removes file and state, including stale entries', () async {
      final file = await File('${dir.path}/id.epub').create();
      await files.deleteLibraryBook('id', 'epub');
      expect(await file.exists(), isFalse);
      await files.deleteLibraryBook('missing', 'txt');
      expect(db.deleted, ['id', 'missing']);
      expect(db.cleared, ['id.epub', 'missing.txt']);
      final manifest = File('${dir.path}/$kLibraryHistoryManifestName');
      expect(jsonDecode(await manifest.readAsString())['books'], isEmpty);
    });
  });

  test('Douban Top 250 uses aligned offsets and a shorter last batch',
      () async {
    final dio = Dio();
    final requests = <(int, int)>[];
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      final query = options.uri.queryParameters;
      final start = int.parse(query['start']!);
      final count = int.parse(query['count']!);
      requests.add((start, count));
      handler.resolve(Response(
          requestOptions: options,
          statusCode: 200,
          data: jsonEncode({
            'subject_collection_items': [
              for (var i = 0; i < count; i++) {'title': 'Book ${start + i}'},
            ]
          })));
    }));
    final titles = <String?>[];
    for (var page = 0; page < 14; page++) {
      final batch = await fetchCategoryPageForTag('douban:book_top250',
          page: page, pageSize: 18, dio: dio);
      titles.addAll(batch.items.map((item) => item.title));
      expect(batch.hasMore, page < 13);
    }
    expect(requests.last, (234, 16));
    expect(titles, List.generate(250, (i) => 'Book $i'));
  });
}
