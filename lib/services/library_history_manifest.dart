// Dart imports:
import 'dart:convert';
import 'dart:io';

// Project imports:
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/files.dart' show formatStorageDirectoryLabel;

/// Hidden manifest file stored inside the user's book storage directory so
/// download history (including source links and chapter sync state) survives
/// uninstall / re-signing / storage folder re-selection.
const String kLibraryHistoryManifestName = '.bookfinder_history.json';

String _displayNameForStoredFile(String storedFileName) {
  if (storedFileName.isEmpty) return '';
  final label = formatStorageDirectoryLabel(storedFileName);
  if (label.contains('/')) return label.split('/').last;
  if (label.contains('\\')) return label.split('\\').last;
  return label;
}

/// Serializes all downloaded books (plus chapter sync metadata) from [db]
/// into `.bookfinder_history.json` inside [storageDir] (defaults to the saved
/// `bookStorageDirectory` preference).
Future<bool> exportLibraryHistoryManifest({
  MyLibraryDb? db,
  String? storageDir,
}) async {
  try {
    final database = db ?? MyLibraryDb.instance;
    final dirStr = (storageDir ??
            (await database.getPreference('bookStorageDirectory'))
                ?.toString() ??
            '')
        .trim();
    if (dirStr.isEmpty) return false;

    final books = await database.getAll();
    final entries = <Map<String, dynamic>>[];
    for (final book in books) {
      final storedName = book.getFileName();
      Map<String, dynamic>? chapterSync;
      try {
        final rawSync =
            await database.getPreference('chapter_sync_${book.id}');
        if (rawSync is String && rawSync.isNotEmpty) {
          final decoded = jsonDecode(rawSync);
          if (decoded is Map<String, dynamic>) {
            chapterSync = decoded;
          } else if (decoded is Map) {
            chapterSync = decoded.map((k, v) => MapEntry(k.toString(), v));
          }
        }
      } catch (_) {}

      entries.add({
        'id': book.id,
        'title': book.title,
        'author': book.author ?? '',
        'thumbnail': book.thumbnail ?? '',
        'link': book.link,
        'publisher': book.publisher ?? '',
        'info': book.info ?? '',
        'format': book.format ?? '',
        'description': book.description ?? '',
        'fileName': storedName,
        if (book.downloadedAt != null) 'downloadedAt': book.downloadedAt,
        'displayName': _displayNameForStoredFile(storedName),
        if (chapterSync != null) 'chapterSync': chapterSync,
      });
    }

    final payload = const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'updatedAt': DateTime.now().toIso8601String(),
      'books': entries,
    });

    if (dirStr.startsWith('content://')) {
      return await AndroidPlatformBridge.writeSafTextFile(
        treeUri: dirStr,
        fileName: kLibraryHistoryManifestName,
        content: payload,
      );
    }

    final directory = Directory(dirStr);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final file = File('$dirStr/$kLibraryHistoryManifestName');
    await file.writeAsString(payload, flush: true);
    return true;
  } catch (_) {
    return false;
  }
}

/// Restores missing download history entries from `.bookfinder_history.json`
/// inside [storageDir] into [db], matching each entry against actual files
/// present on disk or in the SAF directory.
///
/// Returns the number of newly restored books.
Future<int> importLibraryHistoryManifest({
  MyLibraryDb? db,
  String? storageDir,
  List<SafBookEntry>? safEntries,
}) async {
  try {
    final database = db ?? MyLibraryDb.instance;
    final dirStr = (storageDir ??
            (await database.getPreference('bookStorageDirectory'))
                ?.toString() ??
            '')
        .trim();
    if (dirStr.isEmpty) return 0;

    String? rawJson;
    Map<String, String>? safByUri;
    Map<String, String>? safByName;

    if (dirStr.startsWith('content://')) {
      rawJson = await AndroidPlatformBridge.readSafTextFile(
        treeUri: dirStr,
        fileName: kLibraryHistoryManifestName,
      );
      if (rawJson == null || rawJson.trim().isEmpty) return 0;
      final entries =
          safEntries ?? await AndroidPlatformBridge.listSafBooks(dirStr);
      if (entries == null) return 0;
      safByUri = {for (final e in entries) e.uri: e.uri};
      safByName = {for (final e in entries) e.name: e.uri};
    } else {
      final file = File('$dirStr/$kLibraryHistoryManifestName');
      if (!await file.exists()) return 0;
      rawJson = await file.readAsString();
      if (rawJson.trim().isEmpty) return 0;
    }

    final decoded = jsonDecode(rawJson);
    if (decoded is! Map) return 0;
    final rawBooks = decoded['books'];
    if (rawBooks is! List) return 0;

    final existingBooks = await database.getAll();
    final existingIds = {for (final b in existingBooks) b.id};
    final existingFiles = {for (final b in existingBooks) b.getFileName()};
    var restored = 0;

    for (final item in rawBooks) {
      if (item is! Map) continue;
      final id = item['id']?.toString().trim() ?? '';
      final title = item['title']?.toString().trim() ?? '';
      if (id.isEmpty || title.isEmpty) continue;

      final storedFileName = item['fileName']?.toString().trim() ?? '';
      final displayName = item['displayName']?.toString().trim() ??
          _displayNameForStoredFile(storedFileName);

      String? resolvedFileName;
      if (dirStr.startsWith('content://')) {
        resolvedFileName = (safByUri != null ? safByUri[storedFileName] : null) ??
            (displayName.isNotEmpty && safByName != null
                ? safByName[displayName]
                : null);
      } else {
        final candidateName =
            displayName.isNotEmpty ? displayName : storedFileName;
        if (candidateName.isNotEmpty &&
            await File('$dirStr/$candidateName').exists()) {
          resolvedFileName = candidateName;
        }
      }
      if (resolvedFileName == null || resolvedFileName.isEmpty) continue;

      if (!existingIds.contains(id) &&
          !existingFiles.contains(resolvedFileName)) {
        await database.insert(MyBook(
          id: id,
          title: title,
          author: item['author']?.toString() ?? 'Unknown',
          thumbnail: item['thumbnail']?.toString() ?? '',
          link: item['link']?.toString() ?? '',
          publisher: item['publisher']?.toString() ?? '',
          info: item['info']?.toString() ?? '',
          format: item['format']?.toString() ?? '',
          description: item['description']?.toString() ?? '',
          fileName: resolvedFileName,
          downloadedAt: int.tryParse(item['downloadedAt'].toString()),
        ));
        existingIds.add(id);
        existingFiles.add(resolvedFileName);
        restored++;
      }

      final chapterSync = item['chapterSync'];
      if (chapterSync is Map && chapterSync.isNotEmpty) {
        final existingSync =
            await database.getPreference('chapter_sync_$id');
        if (existingSync == null || existingSync.toString().isEmpty) {
          await database.savePreference(
            'chapter_sync_$id',
            jsonEncode(chapterSync),
          );
        }
      }
    }

    return restored;
  } catch (_) {
    return 0;
  }
}
