// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

// Project imports:
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';

/// Metadata describing a book assembled from individual chapters.
class ChapterBookMetadata {
  const ChapterBookMetadata({
    required this.title,
    this.author = 'Unknown',
    this.description = '',
    this.language = 'zh',
    this.publisher = 'BookFinder',
    this.identifier,
    this.coverBytes,
    this.coverMediaType = 'image/jpeg',
  });

  final String title;
  final String author;
  final String description;
  final String language;
  final String publisher;
  final String? identifier;
  final Uint8List? coverBytes;
  final String coverMediaType;
}

/// An inline illustration embedded in a chapter.
class ChapterImage {
  const ChapterImage({
    required this.filename,
    required this.bytes,
    this.mediaType = 'image/jpeg',
  });

  final String filename;
  final Uint8List bytes;
  final String mediaType;
}

/// One fetched chapter ready to be merged into TXT or EPUB.
class ChapterEntry {
  const ChapterEntry({
    required this.title,
    required this.content,
    this.url,
    this.images = const [],
  });

  final String title;
  final String content;
  final String? url;
  final List<ChapterImage> images;
}

/// Output format for chapter-merged books.
enum ChapterExportFormat {
  epub,
  txt,
}

/// Pure-Dart assembler that merges fetched chapters into TXT or valid EPUB.
///
/// Zero external package dependencies: writes an uncompressed EPUB ZIP where
/// `mimetype` is the very first entry per the OCF specification, with valid
/// CRC-32 checksums, `META-INF/container.xml`, `OEBPS/content.opf`,
/// `OEBPS/toc.ncx`, `OEBPS/nav.xhtml`, and one XHTML file per chapter.
class ChapterBookBuilder {
  ChapterBookBuilder._();

  /// Builds a clean UTF-8 plain text book.
  static String buildTxt(
    ChapterBookMetadata metadata,
    List<ChapterEntry> chapters, {
    bool convertToSimplified = false,
  }) {
    String norm(String s) =>
        convertToSimplified ? ChineseScriptConverter.toSimplified(s) : s;

    final buf = StringBuffer();
    buf.writeln(norm(metadata.title));
    if (metadata.author.trim().isNotEmpty) {
      buf.writeln('作者：${norm(metadata.author.trim())}');
    }
    if (metadata.description.trim().isNotEmpty) {
      buf.writeln();
      buf.writeln('简介：${norm(metadata.description.trim())}');
    }
    buf.writeln();
    buf.writeln('=' * 40);
    for (var i = 0; i < chapters.length; i++) {
      final ch = chapters[i];
      buf.writeln();
      buf.writeln(norm(ch.title.trim()));
      buf.writeln();
      final lines = _splitParagraphs(norm(ch.content));
      for (final p in lines) {
        buf.writeln(p);
        buf.writeln();
      }
    }
    return buf.toString();
  }

  /// Builds a valid EPUB 3 archive (with NCX fallback for older readers).
  static Uint8List buildEpub(
    ChapterBookMetadata metadata,
    List<ChapterEntry> chapters, {
    bool convertToSimplified = false,
  }) {
    String norm(String s) =>
        convertToSimplified ? ChineseScriptConverter.toSimplified(s) : s;

    final bookTitle = norm(metadata.title.trim().isEmpty ? 'Untitled' : metadata.title.trim());
    final author = norm(metadata.author.trim().isEmpty ? 'Unknown' : metadata.author.trim());
    final desc = norm(metadata.description.trim());
    final publisher = norm(metadata.publisher.trim());
    final lang = metadata.language.trim().isEmpty ? 'zh' : metadata.language.trim();
    final id = metadata.identifier ??
        'urn:bookfinder:${bookTitle.hashCode.toRadixString(16)}-${DateTime.now().millisecondsSinceEpoch}';

    final entries = <_ZipEntry>[];
    // EPUB spec requires `mimetype` first and uncompressed.
    entries.add(_ZipEntry(
      'mimetype',
      utf8.encode('application/epub+zip'),
    ));

    entries.add(_ZipEntry(
      'META-INF/container.xml',
      utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>'''),
    ));

    entries.add(_ZipEntry(
      'OEBPS/style.css',
      utf8.encode('''body { font-family: serif; line-height: 1.7; margin: 1em; }
h1 { font-size: 1.35em; margin-bottom: 1em; }
p { text-indent: 2em; margin: 0.6em 0; }
.book-info { text-align: center; margin-top: 1.5em; }
.book-info .author { text-indent: 0; color: #555; margin-bottom: 1em; }
.book-info .desc { text-align: left; font-size: 0.92em; color: #333; }
.illus { text-align: center; margin: 1em 0; text-indent: 0; }
.illus img { max-width: 100%; height: auto; }
'''),
    ));

    final manifestItems = StringBuffer()
      ..writeln(
          '    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>')
      ..writeln(
          '    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>')
      ..writeln(
          '    <item id="style" href="style.css" media-type="text/css"/>');
    final spineItems = StringBuffer();
    final navItems = StringBuffer();
    final ncxPoints = StringBuffer();

    final hasCover =
        metadata.coverBytes != null && metadata.coverBytes!.isNotEmpty;
    var playOrder = 1;
    if (hasCover) {
      final coverExt = _extensionForMediaType(metadata.coverMediaType);
      final coverHref = 'cover.$coverExt';
      entries.add(_ZipEntry('OEBPS/$coverHref', metadata.coverBytes!));
      manifestItems.writeln(
          '    <item id="cover-image" href="$coverHref" media-type="${_escapeXml(metadata.coverMediaType)}" properties="cover-image"/>');
      final descHtml = desc.isNotEmpty
          ? '  <p class="desc">${_escapeXml(desc)}</p>\n'
          : '';
      entries.add(_ZipEntry(
        'OEBPS/cover.xhtml',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="${_escapeXml(lang)}" lang="${_escapeXml(lang)}">
<head>
  <meta charset="UTF-8"/>
  <title>${_escapeXml(bookTitle)}</title>
  <style type="text/css">
    @page { margin: 0; }
    html, body { margin: 0; padding: 0; width: 100%; height: 100%; line-height: 0; }
    img { display: block; width: 100%; height: 100%; object-fit: contain; object-position: center; }
  </style>
</head>
<body xmlns:epub="http://www.idpf.org/2007/ops" epub:type="cover">
  <img src="$coverHref" alt="${_escapeXml(bookTitle)}"/>
</body>
</html>'''),
      ));
      entries.add(_ZipEntry(
        'OEBPS/book-info.xhtml',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="${_escapeXml(lang)}">
<head>
  <title>${_escapeXml(bookTitle)}</title>
  <link rel="stylesheet" type="text/css" href="style.css"/>
</head>
<body class="book-info">
  <h1>${_escapeXml(bookTitle)}</h1>
  <p class="author">${_escapeXml(author)}</p>
$descHtml</body>
</html>'''),
      ));
      manifestItems.writeln(
          '    <item id="cover" href="cover.xhtml" media-type="application/xhtml+xml"/>');
      manifestItems.writeln(
          '    <item id="book-info" href="book-info.xhtml" media-type="application/xhtml+xml"/>');
      spineItems.writeln('    <itemref idref="cover"/>');
      spineItems.writeln('    <itemref idref="book-info"/>');
      navItems.writeln('      <li><a href="cover.xhtml">封面</a></li>');
      ncxPoints.writeln('''    <navPoint id="np_cover" playOrder="$playOrder">
      <navLabel><text>封面</text></navLabel>
      <content src="cover.xhtml"/>
    </navPoint>''');
      playOrder++;
    }

    var imgCounter = 0;
    for (var i = 0; i < chapters.length; i++) {
      final num = (i + 1).toString().padLeft(4, '0');
      final chId = 'ch_$num';
      final fileName = 'chapter_$num.xhtml';
      final chTitle = norm(chapters[i].title.trim().isEmpty
          ? '第 ${i + 1} 章'
          : chapters[i].title.trim());
      final paragraphs = _splitParagraphs(norm(chapters[i].content));

      final bodyHtml = StringBuffer();
      for (final p in paragraphs) {
        bodyHtml.writeln('  <p>${_escapeXml(p)}</p>');
      }
      for (final img in chapters[i].images) {
        if (img.bytes.isEmpty) continue;
        imgCounter++;
        final imgExt = _extensionForMediaType(img.mediaType);
        final imgHref = 'images/img_${imgCounter.toString().padLeft(4, '0')}.$imgExt';
        entries.add(_ZipEntry('OEBPS/$imgHref', img.bytes));
        manifestItems.writeln(
            '    <item id="img_$imgCounter" href="$imgHref" media-type="${_escapeXml(img.mediaType)}"/>');
        bodyHtml.writeln(
            '  <div class="illus"><img src="$imgHref" alt=""/></div>');
      }

      entries.add(_ZipEntry(
        'OEBPS/$fileName',
        utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="${_escapeXml(lang)}" lang="${_escapeXml(lang)}">
<head>
  <meta charset="UTF-8"/>
  <title>${_escapeXml(chTitle)}</title>
  <link rel="stylesheet" type="text/css" href="style.css"/>
</head>
<body>
  <h1>${_escapeXml(chTitle)}</h1>
$bodyHtml</body>
</html>'''),
      ));

      manifestItems.writeln(
          '    <item id="$chId" href="$fileName" media-type="application/xhtml+xml"/>');
      spineItems.writeln('    <itemref idref="$chId"/>');
      navItems.writeln(
          '      <li><a href="$fileName">${_escapeXml(chTitle)}</a></li>');
      ncxPoints.writeln('''    <navPoint id="np_$num" playOrder="$playOrder">
      <navLabel><text>${_escapeXml(chTitle)}</text></navLabel>
      <content src="$fileName"/>
    </navPoint>''');
      playOrder++;
    }

    entries.add(_ZipEntry(
      'OEBPS/nav.xhtml',
      utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="${_escapeXml(lang)}">
<head><meta charset="UTF-8"/><title>目录</title></head>
<body>
  <nav epub:type="toc" id="toc">
    <h1>目录</h1>
    <ol>
$navItems    </ol>
  </nav>
</body>
</html>'''),
    ));

    entries.add(_ZipEntry(
      'OEBPS/toc.ncx',
      utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head>
    <meta name="dtb:uid" content="${_escapeXml(id)}"/>
    <meta name="dtb:depth" content="1"/>
  </head>
  <docTitle><text>${_escapeXml(bookTitle)}</text></docTitle>
  <navMap>
$ncxPoints  </navMap>
</ncx>'''),
    ));

    final descElement = desc.isNotEmpty
        ? '    <dc:description>${_escapeXml(desc)}</dc:description>\n'
        : '';
    entries.add(_ZipEntry(
      'OEBPS/content.opf',
      utf8.encode('''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="uid">${_escapeXml(id)}</dc:identifier>
    <dc:title>${_escapeXml(bookTitle)}</dc:title>
    <dc:creator>${_escapeXml(author)}</dc:creator>
    <dc:language>${_escapeXml(lang)}</dc:language>
    <dc:publisher>${_escapeXml(publisher)}</dc:publisher>
$descElement${hasCover ? '    <meta name="cover" content="cover-image"/>\n' : ''}    <meta property="dcterms:modified">${DateTime.now().toUtc().toIso8601String().split('.').first}Z</meta>
  </metadata>
  <manifest>
$manifestItems  </manifest>
  <spine toc="ncx">
$spineItems  </spine>
${hasCover ? '  <guide><reference type="cover" title="封面" href="cover.xhtml"/></guide>\n' : ''}</package>'''),
    ));

    return _buildStoredZip(entries);
  }

  static String _extensionForMediaType(String mediaType) {
    final lower = mediaType.toLowerCase();
    if (lower.contains('png')) return 'png';
    if (lower.contains('webp')) return 'webp';
    if (lower.contains('gif')) return 'gif';
    return 'jpg';
  }

  static List<String> _splitParagraphs(String text) {
    return text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static Uint8List _buildStoredZip(List<_ZipEntry> entries) {
    final fileParts = BytesBuilder(copy: false);
    final centralDir = BytesBuilder(copy: false);
    var offset = 0;

    for (final entry in entries) {
      final nameBytes = utf8.encode(entry.name);
      final data = entry.bytes;
      final crc = _crc32(data);

      // Local file header (30 bytes + name)
      final localHeader = ByteData(30);
      localHeader.setUint32(0, 0x04034b50, Endian.little);
      localHeader.setUint16(4, 20, Endian.little); // version needed
      localHeader.setUint16(6, 0x0800, Endian.little); // UTF-8 flag
      localHeader.setUint16(8, 0, Endian.little); // STORE (uncompressed)
      localHeader.setUint16(10, 0, Endian.little); // mod time
      localHeader.setUint16(12, 0, Endian.little); // mod date
      localHeader.setUint32(14, crc, Endian.little);
      localHeader.setUint32(18, data.length, Endian.little);
      localHeader.setUint32(22, data.length, Endian.little);
      localHeader.setUint16(26, nameBytes.length, Endian.little);
      localHeader.setUint16(28, 0, Endian.little); // extra len

      fileParts.add(localHeader.buffer.asUint8List());
      fileParts.add(nameBytes);
      fileParts.add(data);

      // Central directory header (46 bytes + name)
      final cdHeader = ByteData(46);
      cdHeader.setUint32(0, 0x02014b50, Endian.little);
      cdHeader.setUint16(4, 20, Endian.little); // version made by
      cdHeader.setUint16(6, 20, Endian.little); // version needed
      cdHeader.setUint16(8, 0x0800, Endian.little); // UTF-8 flag
      cdHeader.setUint16(10, 0, Endian.little); // STORE
      cdHeader.setUint16(12, 0, Endian.little);
      cdHeader.setUint16(14, 0, Endian.little);
      cdHeader.setUint32(16, crc, Endian.little);
      cdHeader.setUint32(20, data.length, Endian.little);
      cdHeader.setUint32(24, data.length, Endian.little);
      cdHeader.setUint16(28, nameBytes.length, Endian.little);
      cdHeader.setUint16(30, 0, Endian.little);
      cdHeader.setUint16(32, 0, Endian.little);
      cdHeader.setUint16(34, 0, Endian.little);
      cdHeader.setUint16(36, 0, Endian.little);
      cdHeader.setUint32(38, 0, Endian.little);
      cdHeader.setUint32(42, offset, Endian.little);

      centralDir.add(cdHeader.buffer.asUint8List());
      centralDir.add(nameBytes);

      offset += 30 + nameBytes.length + data.length;
    }

    final cdBytes = centralDir.toBytes();
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054b50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, entries.length, Endian.little);
    eocd.setUint16(10, entries.length, Endian.little);
    eocd.setUint32(12, cdBytes.length, Endian.little);
    eocd.setUint32(16, offset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);

    final out = BytesBuilder(copy: false);
    out.add(fileParts.toBytes());
    out.add(cdBytes);
    out.add(eocd.buffer.asUint8List());
    return out.toBytes();
  }

  static final List<int> _crcTable = List<int>.generate(256, (i) {
    var c = i;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
    }
    return c;
  }, growable: false);

  static int _crc32(List<int> bytes) {
    var crc = 0xffffffff;
    for (final b in bytes) {
      crc = _crcTable[(crc ^ b) & 0xff] ^ (crc >>> 8);
    }
    return (crc ^ 0xffffffff) & 0xffffffff;
  }
}

class _ZipEntry {
  const _ZipEntry(this.name, this.bytes);
  final String name;
  final List<int> bytes;
}

/// Progress snapshot emitted by [ChapterBookDownloader].
class ChapterDownloadProgress {
  const ChapterDownloadProgress({
    required this.completed,
    required this.total,
    required this.failedCount,
    this.currentTitle = '',
    this.restoringCache = false,
  });

  final int completed;
  final int total;
  final int failedCount;
  final String currentTitle;
  final bool restoringCache;

  double get fraction => total == 0 ? 0 : completed / total;
}

/// One item in a book's table of contents to fetch.
class ChapterRef {
  const ChapterRef({required this.title, required this.url});
  final String title;
  final String url;
}

/// Bounded-concurrency chapter downloader with retries, polite rate-limit
/// jitter, persistent chapter disk cache (for fast incremental updates),
/// and TXT/EPUB export.
class ChapterBookDownloader {
  ChapterBookDownloader({
    this.maxConcurrency = 4,
    this.maxRetries = 2,
    this.minDelay = Duration.zero,
    this.maxDelay = Duration.zero,
    this.retryBaseDelay = Duration.zero,
  });

  final int maxConcurrency;
  final int maxRetries;
  final Duration minDelay;
  final Duration maxDelay;
  final Duration retryBaseDelay;

  static String _cacheKey(ChapterRef ref) {
    var hash = 0x811c9dc5;
    for (final unit in utf8.encode(ref.url)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return 'ch_${hash.toRadixString(16).padLeft(8, '0')}.txt';
  }

  Future<File> downloadAndExport({
    required ChapterBookMetadata metadata,
    required List<ChapterRef> toc,
    required Future<String> Function(ChapterRef chapter) fetchChapterText,
    required String outputPath,
    ChapterExportFormat format = ChapterExportFormat.epub,
    bool convertToSimplified = false,
    String? cacheDir,
    void Function(ChapterDownloadProgress progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final results = List<ChapterEntry?>.filled(toc.length, null);
    var nextIndex = 0;
    var completed = 0;
    var failed = 0;
    final rng = Random();

    Directory? cacheFolder;
    if (cacheDir != null && cacheDir.trim().isNotEmpty) {
      cacheFolder = Directory(cacheDir);
      try {
        await cacheFolder.create(recursive: true);
      } catch (_) {
        cacheFolder = null;
      }
    }

    // Pre-load any locally cached chapters first so resumed downloads show a
    // clear "reading local progress" state and jump straight to the resumed
    // chapter instead of looking like they restarted from chapter 1.
    if (cacheFolder != null && toc.isNotEmpty) {
      var restoredCount = 0;
      for (var i = 0; i < toc.length; i++) {
        if (isCancelled?.call() == true) break;
        final ref = toc[i];
        final cacheFile = File('${cacheFolder.path}/${_cacheKey(ref)}');
        try {
          if (await cacheFile.exists()) {
            final cached = await cacheFile.readAsString(encoding: utf8);
            if (cached.trim().isNotEmpty) {
              results[i] = ChapterEntry(
                title: ref.title,
                content: cached,
                url: ref.url,
              );
              completed++;
              restoredCount++;
              if (restoredCount == 1 || restoredCount % 40 == 0) {
                onProgress?.call(ChapterDownloadProgress(
                  completed: completed,
                  total: toc.length,
                  failedCount: failed,
                  currentTitle: ref.title,
                  restoringCache: true,
                ));
              }
            }
          }
        } catch (_) {}
      }
      if (restoredCount > 0) {
        onProgress?.call(ChapterDownloadProgress(
          completed: completed,
          total: toc.length,
          failedCount: failed,
          currentTitle: toc.last.title,
          restoringCache: true,
        ));
      }
    }

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() == true) return;
        final idx = nextIndex++;
        if (idx >= toc.length) return;
        if (results[idx] != null) continue;
        final ref = toc[idx];
        String? text;

        File? cacheFile;
        if (cacheFolder != null) {
          cacheFile = File('${cacheFolder.path}/${_cacheKey(ref)}');
        }

        Object? lastError;
        for (var attempt = 0; attempt <= maxRetries; attempt++) {
          if (isCancelled?.call() == true) return;
          if (attempt > 0 && retryBaseDelay > Duration.zero) {
            await Future<void>.delayed(retryBaseDelay * attempt);
          } else if (attempt == 0 && maxDelay > Duration.zero) {
            final minMs = minDelay.inMilliseconds;
            final maxMs = maxDelay.inMilliseconds;
            final waitMs = maxMs > minMs
                ? minMs + rng.nextInt(maxMs - minMs + 1)
                : minMs;
            if (waitMs > 0) {
              await Future<void>.delayed(Duration(milliseconds: waitMs));
            }
          }
          try {
            final fetched = await fetchChapterText(ref);
            if (fetched.trim().isEmpty) {
              throw const HttpException('Empty chapter body');
            }
            text = fetched;
            if (cacheFile != null) {
              try {
                await cacheFile.writeAsString(fetched, encoding: utf8);
              } catch (_) {}
            }
            break;
          } catch (e) {
            lastError = e;
          }
        }

        if (text != null) {
          results[idx] = ChapterEntry(
            title: ref.title,
            content: text,
            url: ref.url,
          );
        } else {
          failed++;
          results[idx] = ChapterEntry(
            title: ref.title,
            content: '[章节抓取失败：$lastError]',
            url: ref.url,
          );
        }
        completed++;
        onProgress?.call(ChapterDownloadProgress(
          completed: completed,
          total: toc.length,
          failedCount: failed,
          currentTitle: ref.title,
        ));
      }
    }

    final workerCount =
        toc.length < maxConcurrency ? toc.length : maxConcurrency;
    await Future.wait([for (var i = 0; i < workerCount; i++) worker()]);

    if (isCancelled?.call() == true) {
      throw const HttpException('Chapter download cancelled');
    }

    final chapters = [
      for (final entry in results)
        if (entry != null) entry,
    ];

    final file = File(outputPath);
    await file.parent.create(recursive: true);
    if (format == ChapterExportFormat.txt) {
      final txt = ChapterBookBuilder.buildTxt(
        metadata,
        chapters,
        convertToSimplified: convertToSimplified,
      );
      await file.writeAsString(txt, encoding: utf8);
    } else {
      final epubBytes = ChapterBookBuilder.buildEpub(
        metadata,
        chapters,
        convertToSimplified: convertToSimplified,
      );
      await file.writeAsBytes(epubBytes, flush: true);
    }
    return file;
  }
}
