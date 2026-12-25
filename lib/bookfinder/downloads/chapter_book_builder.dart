// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io';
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
  });

  final String title;
  final String author;
  final String description;
  final String language;
  final String publisher;
  final String? identifier;
}

/// One fetched chapter ready to be merged into TXT or EPUB.
class ChapterEntry {
  const ChapterEntry({
    required this.title,
    required this.content,
    this.url,
  });

  final String title;
  final String content;
  final String? url;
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
      ncxPoints.writeln('''    <navPoint id="np_$num" playOrder="${i + 1}">
      <navLabel><text>${_escapeXml(chTitle)}</text></navLabel>
      <content src="$fileName"/>
    </navPoint>''');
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
$descElement    <meta property="dcterms:modified">${DateTime.now().toUtc().toIso8601String().split('.').first}Z</meta>
  </metadata>
  <manifest>
$manifestItems  </manifest>
  <spine toc="ncx">
$spineItems  </spine>
</package>'''),
    ));

    return _buildStoredZip(entries);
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
  });

  final int completed;
  final int total;
  final int failedCount;
  final String currentTitle;

  double get fraction => total == 0 ? 0 : completed / total;
}

/// One item in a book's table of contents to fetch.
class ChapterRef {
  const ChapterRef({required this.title, required this.url});
  final String title;
  final String url;
}

/// Bounded-concurrency chapter downloader with retries and TXT/EPUB export.
class ChapterBookDownloader {
  ChapterBookDownloader({
    this.maxConcurrency = 4,
    this.maxRetries = 2,
  });

  final int maxConcurrency;
  final int maxRetries;

  Future<File> downloadAndExport({
    required ChapterBookMetadata metadata,
    required List<ChapterRef> toc,
    required Future<String> Function(ChapterRef chapter) fetchChapterText,
    required String outputPath,
    ChapterExportFormat format = ChapterExportFormat.epub,
    bool convertToSimplified = false,
    void Function(ChapterDownloadProgress progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final results = List<ChapterEntry?>.filled(toc.length, null);
    var nextIndex = 0;
    var completed = 0;
    var failed = 0;

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() == true) return;
        final idx = nextIndex++;
        if (idx >= toc.length) return;
        final ref = toc[idx];
        String? text;
        Object? lastError;
        for (var attempt = 0; attempt <= maxRetries; attempt++) {
          if (isCancelled?.call() == true) return;
          try {
            text = await fetchChapterText(ref);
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
