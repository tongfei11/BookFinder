// Dart imports:
import 'dart:convert' show latin1, utf8;
import 'dart:io';

// Flutter imports:
import 'package:flutter/services.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

// Project imports:
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/library_history_manifest.dart';
import 'package:openlib/state/state.dart'
    show
        checkIdExists,
        getBookByIdProvider,
        libraryBooksProvider,
        libraryTagsProvider,
        myLibraryProvider;

MyLibraryDb dataBase = MyLibraryDb.instance;

const Set<String> kKnownBookExtensions = {
  'epub',
  'pdf',
  'mobi',
  'azw',
  'azw3',
  'fb2',
  'djvu',
  'txt',
  'cbz',
  'cbr',
  'rtf',
  'doc',
  'docx',
  'lit',
  'lrf',
  'pdb',
  'prc',
  'updb',
};

const Set<String> _kLibraryFileExtensions = {
  'epub',
  'pdf',
  'mobi',
  'azw',
  'azw3',
  'fb2',
  'djvu',
  'cbr',
  'cbz',
  'txt',
};

/// Normalizes a book format string into a clean lowercase extension without a
/// leading dot (or `''` if empty/invalid).
String normalizeBookFormat(String? raw) {
  if (raw == null) return '';
  var cleaned = raw.trim();
  if (cleaned.isEmpty) return '';
  while (cleaned.startsWith('.')) {
    cleaned = cleaned.substring(1).trim();
  }
  final match = RegExp(r'^([A-Za-z0-9]{2,8})\b').firstMatch(cleaned);
  if (match == null) return '';
  final token = match.group(1)!.toLowerCase();
  if (RegExp(r'^\d+$').hasMatch(token)) return '';
  return token;
}

String _extensionFromPathString(String rawPath) {
  var decoded = rawPath;
  try {
    decoded = Uri.decodeFull(rawPath);
  } catch (_) {
    // Preserve raw value if percent-encoding is malformed.
  }
  final cleanPath = decoded.split('?').first.split('#').first;
  final base = cleanPath.split('/').last.split('\\').last.trim();
  final dot = base.lastIndexOf('.');
  if (dot <= 0 || dot == base.length - 1) return '';
  final ext = normalizeBookFormat(base.substring(dot + 1));
  return kKnownBookExtensions.contains(ext) ? ext : '';
}

/// Extracts a known book extension from a filename or URL path/query params.
String inferFormatFromFilenameOrUrl(String? value) {
  if (value == null) return '';
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '';
  final parsed = Uri.tryParse(trimmed);
  if (parsed != null) {
    final pathExt = _extensionFromPathString(parsed.path);
    if (pathExt.isNotEmpty) return pathExt;

    final paramFilename =
        parsed.queryParameters['filename'] ?? parsed.queryParameters['file'];
    if (paramFilename != null && paramFilename.isNotEmpty) {
      final paramFileExt = _extensionFromPathString(paramFilename);
      if (paramFileExt.isNotEmpty) return paramFileExt;
    }

    final qExt = normalizeBookFormat(
      parsed.queryParameters['extension'] ??
          parsed.queryParameters['ext'] ??
          parsed.queryParameters['format'],
    );
    if (kKnownBookExtensions.contains(qExt)) return qExt;
  }
  return _extensionFromPathString(trimmed);
}

/// Extracts a known book extension from an HTTP `Content-Disposition` header.
String inferFormatFromContentDisposition(String? header) {
  if (header == null || header.trim().isEmpty) return '';
  final starMatch = RegExp(
    r"""filename\*\s*=\s*(?:[^']*')?[^']*'?([^;\r\n"]+)""",
    caseSensitive: false,
  ).firstMatch(header);
  if (starMatch != null) {
    final fromStar = inferFormatFromFilenameOrUrl(starMatch.group(1)?.trim());
    if (fromStar.isNotEmpty) return fromStar;
  }
  final quotedMatch = RegExp(
    r'''filename\s*=\s*"([^"]+)"''',
    caseSensitive: false,
  ).firstMatch(header);
  if (quotedMatch != null) {
    final fromQuoted =
        inferFormatFromFilenameOrUrl(quotedMatch.group(1)?.trim());
    if (fromQuoted.isNotEmpty) return fromQuoted;
  }
  final unquotedMatch = RegExp(
    r'''filename\s*=\s*([^;\r\n"]+)''',
    caseSensitive: false,
  ).firstMatch(header);
  if (unquotedMatch != null) {
    return inferFormatFromFilenameOrUrl(unquotedMatch.group(1)?.trim());
  }
  return '';
}

/// Maps an HTTP `Content-Type` header value to a canonical book format.
String inferFormatFromMimeType(String? contentType) {
  if (contentType == null) return '';
  final mime = contentType.split(';').first.trim().toLowerCase();
  switch (mime) {
    case 'application/epub+zip':
      return 'epub';
    case 'application/pdf':
      return 'pdf';
    case 'application/x-mobipocket-ebook':
    case 'application/vnd.amazon.mobi8-ebook':
      return 'mobi';
    case 'application/vnd.comicbook+zip':
    case 'application/x-cbz':
      return 'cbz';
    case 'application/vnd.comicbook-rar':
    case 'application/x-cbr':
      return 'cbr';
    case 'application/x-fictionbook+xml':
    case 'application/x-fictionbook':
      return 'fb2';
    case 'image/vnd.djvu':
    case 'image/x-djvu':
      return 'djvu';
    case 'text/plain':
      return 'txt';
    case 'application/rtf':
    case 'text/rtf':
      return 'rtf';
    default:
      return '';
  }
}

/// Inspects file header magic bytes to identify an e-book format.
String sniffFormatFromBytes(List<int> bytes) {
  if (bytes.length < 4) return '';
  // PDF: %PDF-
  if (bytes.length >= 5 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46 &&
      bytes[4] == 0x2D) {
    return 'pdf';
  }
  // CBR (RAR): Rar!
  if (bytes[0] == 0x52 &&
      bytes[1] == 0x61 &&
      bytes[2] == 0x72 &&
      bytes[3] == 0x21) {
    return 'cbr';
  }
  // DjVu: AT&TFORM
  if (bytes.length >= 8 &&
      latin1.decode(bytes.sublist(0, 8), allowInvalid: true) == 'AT&TFORM') {
    return 'djvu';
  }
  // MOBI / PalmDOC at offset 60..68
  if (bytes.length >= 68) {
    final marker = latin1.decode(bytes.sublist(60, 68), allowInvalid: true);
    if (marker == 'BOOKMOBI' || marker == 'TEXtREAd') {
      return 'mobi';
    }
  }
  // EPUB (ZIP archive containing application/epub+zip or META-INF/container.xml)
  if (bytes[0] == 0x50 &&
      bytes[1] == 0x4B &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04) {
    final sample = latin1.decode(
      bytes.length > 4096 ? bytes.sublist(0, 4096) : bytes,
      allowInvalid: true,
    );
    if (sample.contains('application/epub+zip') ||
        sample.contains('META-INF/container.xml')) {
      return 'epub';
    }
  }
  // FB2 XML document
  final textSample = utf8
      .decode(
        bytes.length > 1024 ? bytes.sublist(0, 1024) : bytes,
        allowMalformed: true,
      )
      .toLowerCase();
  if (textSample.contains('<fictionbook')) {
    return 'fb2';
  }
  return '';
}

/// Reads up to 4096 bytes of [filePath] and sniffs its e-book format.
Future<String> sniffFormatFromFile(String filePath) async {
  try {
    final file = File(filePath);
    if (!await file.exists()) return '';
    final raf = await file.open();
    try {
      final bytes = await raf.read(4096);
      return sniffFormatFromBytes(bytes);
    } finally {
      await raf.close();
    }
  } catch (_) {
    return '';
  }
}

// Generate a safe filename: Title.extension
String generateBookFileName({
  required String title,
  String? author,
  String? info,
  required String format,
  required String md5,
}) {
  final ext = normalizeBookFormat(format);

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
    return ext.isEmpty ? safeUnicode : '$safeUnicode.$ext';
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

  return ext.isEmpty ? baseName : "$baseName.$ext";
}

String mimeTypeForFormat(String format) {
  switch (normalizeBookFormat(format)) {
    case 'epub':
      return 'application/epub+zip';
    case 'pdf':
      return 'application/pdf';
    case 'cbr':
      return 'application/vnd.comicbook-rar';
    case 'cbz':
      return 'application/vnd.comicbook+zip';
    case 'mobi':
    case 'prc':
    case 'azw':
    case 'azw3':
      return 'application/x-mobipocket-ebook';
    case 'fb2':
      return 'application/x-fictionbook+xml';
    case 'djvu':
      return 'image/vnd.djvu';
    case 'txt':
      return 'text/plain';
    case 'rtf':
      return 'application/rtf';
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

/// Picks a storage directory via SAF on Android.
Future<String?> pickSafOrStorageDirectory() async {
  if (AndroidPlatformBridge.isAndroidSupported) {
    try {
      return await AndroidPlatformBridge.pickSafDirectory();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
  return null;
}

Future<String> get getBookStorageDefaultDirectory async {
  if (Platform.isAndroid) {
    final directory = await getExternalStorageDirectory();
    return directory!.path;
  } else if ((Platform.isMacOS || Platform.isWindows) &&
      !Platform.environment.containsKey('FLUTTER_TEST')) {
    final downloads = await getDownloadsDirectory();
    if (downloads != null) {
      final bookFinderDir =
          Directory('${downloads.path}${Platform.pathSeparator}BookFinder');
      try {
        await bookFinderDir.create(recursive: true);
        return bookFinderDir.path;
      } catch (_) {
        return downloads.path;
      }
    }
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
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
  final allowedExtensions = [
    for (final ext in _kLibraryFileExtensions) '.$ext',
  ];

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
    if (!await AndroidPlatformBridge.deleteSafDocument(filePath)) {
      throw FileSystemException('无法删除文件，请检查目录授权', filePath);
    }
    return;
  }
  try {
    await File(filePath).delete();
  } on PathNotFoundException {
    // A book removed outside the app may still have a library entry.
    // This also covers a storage directory that was removed externally.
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

/// Returns whether the history manifest was refreshed after deletion.
Future<bool> deleteLibraryBook(String id, String format, {String? fileName}) async {
  final name = fileName == null || fileName.isEmpty ? '$id.$format' : fileName;
  if (name.startsWith('content://')) {
    await deleteFile(name);
  } else {
    if (name.contains('/') || name.contains(r'\') || name == '..') {
      throw const FileSystemException('无效的书籍文件名');
    }
    final directory =
        (await dataBase.getPreference('bookStorageDirectory'))?.toString() ?? '';
    // A legacy local filename cannot identify a document in a new SAF tree.
    // Never remove a same-named file there.
    if (directory.isNotEmpty && !directory.startsWith('content://')) {
      await deleteFile('$directory/$name');
    }
  }
  await dataBase.delete(id);
  await dataBase.deleteBookState(name);
  return exportLibraryHistoryManifest(db: dataBase);
}

Future<bool> deleteFileWithDbData(Ref ref, String md5, String format,
    {String? fileName}) async {
  final synced = await deleteLibraryBook(md5, format, fileName: fileName);
  ref.invalidate(checkIdExists(md5));
  ref.invalidate(getBookByIdProvider(md5));
  // ignore: unused_result
  ref.refresh(myLibraryProvider);
  // ignore: unused_result
  ref.refresh(libraryBooksProvider);
  // ignore: unused_result
  ref.refresh(libraryTagsProvider);
  return synced;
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
      changes += await importLibraryHistoryManifest(
        storageDir: storageStr,
        safEntries: entries,
      );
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

      // Import any existing SAF book files not yet recorded in DB or manifest.
      final refreshed = await dataBase.getAll();
      final knownRefs = <String>{
        for (final b in refreshed) ...[
          b.getFileName(),
          formatStorageDirectoryLabel(b.getFileName()).split('/').last,
        ],
      };
      for (final e in entries) {
        if (knownRefs.contains(e.uri) || knownRefs.contains(e.name)) continue;
        final dot = e.name.lastIndexOf('.');
        final ext = dot > 0 ? e.name.substring(dot + 1).toLowerCase() : '';
        final title = dot > 0 ? e.name.substring(0, dot) : e.name;
        if (title.isEmpty) continue;
        await dataBase.insert(MyBook(
          id: 'saf_${e.name.hashCode.toUnsigned(32).toRadixString(16)}',
          title: title,
          author: 'Unknown',
          thumbnail: '',
          link: '',
          publisher: '',
          info: '',
          description: '',
          format: ext,
          fileName: e.uri,
        ));
        changes++;
      }

      await exportLibraryHistoryManifest(storageDir: storageStr);
      return changes;
    }

    final directory = Directory(storageStr);

    if (!await directory.exists()) {
      return 0;
    }

    changes += await importLibraryHistoryManifest(storageDir: storageStr);

    // Get all books from database
    final booksInDb = await dataBase.getAll();

    // Get all book files on disk
    final filesOnDisk = <String>{};
    final files = directory.listSync(recursive: false);
    for (var entity in files) {
      if (entity is File) {
        final fileName = entity.path.split(Platform.pathSeparator).last;
        if (fileName.startsWith('.')) continue;
        final extension = fileName.split('.').last.toLowerCase();
        if (_kLibraryFileExtensions.contains(extension)) {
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
    await exportLibraryHistoryManifest(storageDir: storageStr);
  } catch (e) {
    // Silently fail
  }
  return changes;
}
