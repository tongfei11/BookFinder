// Dart imports:
import 'dart:io';

// Flutter imports:
import 'package:flutter/services.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

// Project imports:
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/state/state.dart'
    show libraryBooksProvider, libraryTagsProvider, myLibraryProvider;

MyLibraryDb dataBase = MyLibraryDb.instance;

// Generate a safe filename: Title.extension
String generateBookFileName({
  required String title,
  String? author,
  String? info,
  required String format,
  required String md5,
}) {
  // Remove emojis/pictographs/symbols while preserving Unicode/CJK letters.
  String stripEmojis(String text) {
    return text
        .replaceAll(RegExp(r'[\u{1F300}-\u{1FAFF}]', unicode: true), '')
        .replaceAll(RegExp(r'[\u{2600}-\u{27BF}]', unicode: true), '')
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
        .trim();
  }

  final cleanedUnicode = stripEmojis(title);
  final hasNonAscii = RegExp(r'[^\x00-\x7F]').hasMatch(cleanedUnicode);
  if (hasNonAscii) {
    var safeUnicode = cleanedUnicode
        .replaceAll(RegExp(r'[<>:"/\\|?*·,;]+'), ' ')
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[()（）\[\]【】]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^[_\.]+|[_\.]+$'), '');
    if (safeUnicode.length > 120) {
      safeUnicode = safeUnicode.substring(0, 120).replaceAll(RegExp(r'_+$'), '');
    }
    if (safeUnicode.isEmpty) {
      safeUnicode = md5.length >= 8 ? md5.substring(0, 8) : md5;
    }
    return '$safeUnicode.$format';
  }

  // ASCII path: keep PascalCase naming for backwards compatibility.
  String removeSpecialChars(String text) {
    return text
        .replaceAll(RegExp(r'[\u{1F300}-\u{1F9FF}]', unicode: true), '')
        .replaceAll(RegExp(r'[\u{2600}-\u{26FF}]', unicode: true), '')
        .replaceAll(RegExp(r'[\u{2700}-\u{27BF}]', unicode: true), '')
        .replaceAll(RegExp(r'[^\x00-\x7F]+'), '')
        .trim();
  }

  // Extract text from parentheses and combine with main title
  String extractAndCombineTitle(String text) {
    String cleaned = removeSpecialChars(text);

    // Extract content inside parentheses
    List<String> parentheticalContent = [];
    RegExp parenRegex = RegExp(r'\(([^)]+)\)');
    for (var match in parenRegex.allMatches(cleaned)) {
      String content = match.group(1)?.trim() ?? '';
      if (content.isNotEmpty) {
        parentheticalContent.add(content);
      }
    }

    // Remove parentheses and their content from main title
    String mainTitle = cleaned.replaceAll(parenRegex, ' ');

    // Remove brackets and their content
    mainTitle = mainTitle.replaceAll(RegExp(r'\[[^\]]*\]'), '');

    // Remove numbering patterns like "- 184"
    mainTitle = mainTitle.replaceAll(RegExp(r'\s*-\s*\d+\s*'), ' ');

    // Remove special characters
    mainTitle = mainTitle.replaceAll(RegExp(r'[<>:"/\\|?*·,;]'), '').trim();

    // Convert main title to PascalCase
    String toPascalCase(String input) {
      List<String> words = input.split(RegExp(r'\s+'));
      words = words.where((w) => w.isNotEmpty).map((w) {
        String lower = w.toLowerCase();
        if (lower.length > 1) {
          return lower[0].toUpperCase() + lower.substring(1);
        }
        return lower.toUpperCase();
      }).toList();
      return words.join('');
    }

    String result = toPascalCase(mainTitle);

    // Add parenthetical content as separate parts
    for (var content in parentheticalContent) {
      String cleanedContent =
          content.replaceAll(RegExp(r'[<>:"/\\|?*·,;]'), '').trim();
      String pascalContent = toPascalCase(cleanedContent);
      if (pascalContent.isNotEmpty) {
        result = "${result}_$pascalContent";
      }
    }

    return result;
  }

  // Truncate string to max length
  String truncate(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    return text.substring(0, maxLength);
  }

  String safeTitle = extractAndCombineTitle(title);

  // Ensure filename is not too long (max 200 chars before extension)
  String baseName = truncate(safeTitle, 200);

  // Remove trailing underscores
  baseName = baseName.replaceAll(RegExp(r'_+$'), '');

  // Fallback to md5 if title is empty
  if (baseName.isEmpty) {
    baseName = md5.length >= 8 ? md5.substring(0, 8) : md5;
  }

  return "$baseName.$format";
}

String mimeTypeForFormat(String format) {
  switch (format.toLowerCase()) {
    case 'epub':
      return 'application/epub+zip';
    case 'pdf':
      return 'application/pdf';
    case 'cbr':
      return 'application/vnd.comicbook-rar';
    case 'cbz':
      return 'application/vnd.comicbook+zip';
    case 'mobi':
      return 'application/x-mobipocket-ebook';
    default:
      return 'application/octet-stream';
  }
}

/// Converts Android SAF tree/document URIs into concise human-readable paths.
String formatStorageDirectoryLabel(String storedPath) {
  if (storedPath.isEmpty) return '';
  if (!storedPath.startsWith('content://')) return storedPath;
  try {
    final uri = Uri.tryParse(storedPath);
    if (uri == null) return storedPath;
    final segments = uri.pathSegments;
    if (segments.isEmpty) return storedPath;

    // Uri.pathSegments already percent-decodes UTF-8 segments (including CJK
    // folder names); decoding again throws ArgumentError on non-ASCII chars.
    final last = segments.last;
    final colonIdx = last.indexOf(':');
    if (colonIdx >= 0 && colonIdx + 1 < last.length) {
      return last.substring(colonIdx + 1);
    }
    if (colonIdx >= 0 && last.startsWith('primary:')) {
      return 'Internal Storage';
    }
    return last;
  } catch (_) {
    return storedPath;
  }
}

/// Picks a storage directory via SAF on Android or standard directory picker
/// on other platforms.
Future<String?> pickSafOrStorageDirectory() async {
  if (AndroidPlatformBridge.isAndroidSupported) {
    try {
      return await AndroidPlatformBridge.pickSafDirectory();
    } on MissingPluginException {
      return pickBookStorageDirectory();
    } on PlatformException catch (e) {
      if (e.code == 'saf_unavailable') {
        return pickBookStorageDirectory();
      }
      return null;
    }
  }
  return pickBookStorageDirectory();
}

/// Lets the user pick the folder books are stored in.
///
/// On iOS the native folder picker can end up unusable (the Open button
/// greyed out on some document providers), so a cancelled pick falls
/// back to the app's Documents directory instead of leaving the user
/// stuck. Returns null only when a real pick succeeded and was applied.
Future<String?> pickBookStorageDirectory({bool? isIOS}) async {
  final onIOS = isIOS ?? Platform.isIOS;
  try {
    final picked = await FilePicker.getDirectoryPath();
    // null means the user cancelled - not an error, no fallback.
    return picked;
  } catch (e) {
    if (onIOS) {
      // The picker itself is broken (greyed-out Open button on some
      // document providers): fall back to the app's Documents
      // directory, which is always writable and shows up in the
      // Files app through UIFileSharingEnabled.
      return getApplicationDocumentsDirectory().then((dir) => dir.path);
    }
    rethrow;
  }
}

Future<String> get getBookStorageDefaultDirectory async {
  if (Platform.isAndroid) {
    final directory = await getExternalStorageDirectory();
    return directory!.path;
  } else {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }
}

Future<void> moveFilesToAndroidInternalStorage() async {
  try {
    final directory = await getApplicationDocumentsDirectory();
    final directoryExternal = await getExternalStorageDirectory();
    List<FileSystemEntity> files = Directory(directory.path).listSync();
    for (var element in files) {
      if ((element.path.contains('pdf')) || element.path.contains('epub')) {
        String fileName = element.path.split('/').last;
        File file = File(element.path);
        file.copySync('${directoryExternal!.path}/$fileName');
        file.deleteSync();
      }
    }
  } catch (e) {
    // ignore: avoid_print
    print(e);
  }
}

Future<void> moveLibraryFiles(String sourcePath, String destinationPath) async {
  if (sourcePath.isEmpty ||
      destinationPath.isEmpty ||
      sourcePath.startsWith('content://') ||
      destinationPath.startsWith('content://')) {
    return;
  }
  final source = Directory(sourcePath);
  if (!await source.exists()) return;

  // Allowed extensions for books
  final allowedExtensions = ['.pdf', '.epub', '.cbr', '.cbz'];

  await for (final entity in source.list(recursive: false)) {
    if (entity is File) {
      final path = entity.path.toLowerCase();
      if (allowedExtensions.any((ext) => path.endsWith(ext))) {
        try {
          final fileName = entity.path.split(Platform.pathSeparator).last;
          final newPath = '$destinationPath${Platform.pathSeparator}$fileName';

          // Ensure destination directory exists
          final destDir = Directory(destinationPath);
          if (!await destDir.exists()) {
            await destDir.create(recursive: true);
          }

          final destFile = File(newPath);
          if (!await destFile.exists()) {
            await entity.copy(newPath);
            await entity.delete();
          }
        } catch (e) {
          // ignore: avoid_print
          print("Error moving file: ${entity.path} -> $e");
        }
      }
    }
    // We intentionally ignore directories to avoid moving unwanted folders
  }
}

Future<bool> isFileExists(String filePath) async {
  if (filePath.startsWith('content://')) {
    return AndroidPlatformBridge.existsSafDocument(filePath);
  }
  return await File(filePath).exists();
}

Future<void> deleteFile(String filePath) async {
  if (filePath.startsWith('content://')) {
    await AndroidPlatformBridge.deleteSafDocument(filePath);
    return;
  }
  if (await isFileExists(filePath) == true) {
    await File(filePath).delete();
  }
}

Future<String> getFilePath(String fileName) async {
  if (fileName.startsWith('content://')) {
    final exists = await AndroidPlatformBridge.existsSafDocument(fileName);
    if (exists) return fileName;
    throw "File Not Exists";
  }
  final bookStorageDirectory =
      await dataBase.getPreference('bookStorageDirectory');
  String filePath = '$bookStorageDirectory/$fileName';
  bool isExists = await isFileExists(filePath);
  if (isExists == true) {
    return filePath;
  }
  throw "File Not Exists";
}

Future<void> deleteFileWithDbData(Ref ref, String md5, String format,
    {String? fileName}) async {
  try {
    // Use provided fileName or fall back to md5.format
    String actualFileName = fileName ?? '$md5.$format';
    if (actualFileName.startsWith('content://')) {
      await deleteFile(actualFileName);
    } else {
      final bookStorageDirectory =
          await dataBase.getPreference('bookStorageDirectory');
      await deleteFile('$bookStorageDirectory/$actualFileName');
    }
    await dataBase.delete(md5);
    await dataBase.deleteBookState(actualFileName);
    // ignore: unused_result
    ref.refresh(myLibraryProvider);
    // ignore: unused_result
    ref.refresh(libraryBooksProvider);
    // ignore: unused_result
    ref.refresh(libraryTagsProvider);
  } catch (e) {
    // print(e);
    rethrow;
  }
}

// Syncs the library database with actual files on disk
// Removes entries for files that no longer exist and adds new files found
// Returns the number of changes made
Future<int> syncLibraryWithDisk() async {
  int changes = 0;
  try {
    final rawDir = await dataBase.getPreference('bookStorageDirectory');
    final storageStr = rawDir?.toString() ?? '';
    if (storageStr.isEmpty) return 0;

    if (storageStr.startsWith('content://')) {
      final entries = await AndroidPlatformBridge.listSafBooks(storageStr);
      if (entries == null) return 0;
      final booksInDb = await dataBase.getAll();
      final byUri = {for (final e in entries) e.uri: e.name};
      final byName = {for (final e in entries) e.name: e.uri};

      for (final book in booksInDb) {
        final stored = book.getFileName();
        if (!byUri.containsKey(stored) && !byName.containsKey(stored)) {
          await dataBase.delete(book.id);
          await dataBase.deleteBookState(stored);
          changes++;
        }
      }
      return changes;
    }

    final directory = Directory(storageStr);

    if (!await directory.exists()) {
      return 0;
    }

    // Get all books from database
    final booksInDb = await dataBase.getAll();

    // Get all book files on disk
    final filesOnDisk = <String>{};
    final files = directory.listSync(recursive: false);
    for (var entity in files) {
      if (entity is File) {
        final fileName = entity.path.split('/').last;
        final extension = fileName.split('.').last.toLowerCase();
        if (extension == 'epub' ||
            extension == 'pdf' ||
            extension == 'cbr' ||
            extension == 'cbz') {
          filesOnDisk.add(fileName);
        }
      }
    }

    // Remove database entries for files that no longer exist
    for (var book in booksInDb) {
      // Use actual fileName from database if available, otherwise fall back to id.format
      final fileName = book.getFileName();
      if (!filesOnDisk.contains(fileName)) {
        await dataBase.delete(book.id);
        await dataBase.deleteBookState(fileName);
        changes++;
      }
    }

    // Add new files that are not in database (only for legacy md5.format named files)
    final existingFileNames = booksInDb.map((b) => b.getFileName()).toSet();
    for (var fileName in filesOnDisk) {
      if (!existingFileNames.contains(fileName)) {
        final parts = fileName.split('.');
        if (parts.length >= 2) {
          final extension = parts.last.toLowerCase();
          // Try to extract md5 from filename (either pure md5 or as suffix after last underscore)
          String md5 = parts.sublist(0, parts.length - 1).join('.');

          // For new format files, try to extract md5 suffix
          if (md5.contains('_')) {
            final lastUnderscore = md5.lastIndexOf('_');
            final possibleMd5 = md5.substring(lastUnderscore + 1);
            // MD5 is 32 characters, but we only store 8 in the filename
            if (possibleMd5.length == 8) {
              md5 = possibleMd5;
            }
          }

          // Create a minimal book entry for the new file
          final book = MyBook(
            id: md5,
            title: md5,
            author: "Unknown",
            thumbnail: "",
            link: "",
            publisher: "",
            info: "",
            description: "",
            format: extension,
            fileName: fileName,
          );
          await dataBase.insert(book);
          changes++;
        }
      }
    }
  } catch (e) {
    // Silently fail
  }
  return changes;
}
