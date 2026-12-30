// Dart imports:
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// Package imports:
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';

void main() {
  group('ChapterBookBuilder', () {
    const metadata = ChapterBookMetadata(
      title: '輕小說測試',
      author: '作者甲',
      description: '一段簡介',
    );
    const chapters = [
      ChapterEntry(title: '第一章 開始', content: '第一段\n第二段'),
      ChapterEntry(title: '第二章 結束', content: '最後一段 & <特殊符號>'),
    ];

    test('buildTxt formats chapters and optionally converts to Simplified', () {
      final txt = ChapterBookBuilder.buildTxt(
        metadata,
        chapters,
        convertToSimplified: true,
      );
      expect(txt, contains('轻小说测试'));
      expect(txt, contains('第一章 开始'));
      expect(txt, contains('第二章 结束'));
      expect(txt, contains('一段简介'));
    });

    test('EPUB puts a full-page image before the book details and chapters',
        () {
      final bytes = ChapterBookBuilder.buildEpub(
        ChapterBookMetadata(
          title: 'A & B',
          author: 'Author',
          description: 'Summary',
          coverBytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]),
        ),
        chapters,
      );
      final text = utf8.decode(bytes, allowMalformed: true);
      final start = text.indexOf('OEBPS/cover.xhtml');
      final cover = text.substring(start, text.indexOf('</html>', start));
      expect(cover, contains('src="cover.jpg" alt="A &amp; B"'));
      expect(cover, contains('@page { margin: 0; }'));
      expect(cover, contains('width: 100%; height: 100%; object-fit: contain'));
      expect(cover, isNot(contains('<h1>')));
      expect(cover, isNot(contains('Summary')));
      expect(text, contains('<p class="desc">Summary</p>'));
      expect(text, contains('properties="cover-image"'));
      expect(text, contains('<meta name="cover" content="cover-image"/>'));
      expect(text, contains('<reference type="cover"'));
      expect(
          text,
          contains(
              '<itemref idref="cover"/>\n    <itemref idref="book-info"/>\n    <itemref idref="ch_0001"/>'));
    });

    test('buildEpub produces stored ZIP with mimetype first and valid entries',
        () {
      final bytes = ChapterBookBuilder.buildEpub(
        metadata,
        chapters,
        convertToSimplified: true,
      );
      // Local file header signature PK\x03\x04
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4b);
      expect(bytes[2], 0x03);
      expect(bytes[3], 0x04);
      // Method = 0 (STORE)
      expect(bytes[8], 0);
      expect(bytes[9], 0);

      final ascii = utf8.decode(bytes, allowMalformed: true);
      expect(ascii, contains('mimetypeapplication/epub+zip'));
      expect(ascii, contains('META-INF/container.xml'));
      expect(ascii, contains('OEBPS/content.opf'));
      expect(ascii, isNot(contains('cover.xhtml')));
      expect(ascii, isNot(contains('book-info.xhtml')));
      expect(ascii, contains('OEBPS/toc.ncx'));
      expect(ascii, contains('OEBPS/nav.xhtml'));
      expect(ascii, contains('OEBPS/chapter_0001.xhtml'));
      expect(ascii, contains('轻小说测试'));
      expect(ascii, contains('&amp; &lt;特殊符号&gt;'));
    });
  });

  group('ChapterBookDownloader', () {
    test(
        'fetches chapters concurrently, retries transient failures, and writes file',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('chapter_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final attempts = <String, int>{};
      final progressEvents = <ChapterDownloadProgress>[];
      final downloader =
          ChapterBookDownloader(maxConcurrency: 2, maxRetries: 2);

      final outFile = await downloader.downloadAndExport(
        metadata: const ChapterBookMetadata(title: '测试书', author: '作者'),
        toc: const [
          ChapterRef(title: 'Ch 1', url: 'https://t/1'),
          ChapterRef(title: 'Ch 2', url: 'https://t/2'),
        ],
        fetchChapterText: (ref) async {
          final count = (attempts[ref.url] ?? 0) + 1;
          attempts[ref.url] = count;
          if (ref.url == 'https://t/2' && count == 1) {
            throw const SocketException('transient');
          }
          return 'Body of ${ref.title}';
        },
        outputPath: '${tempDir.path}/book.txt',
        format: ChapterExportFormat.txt,
        onProgress: progressEvents.add,
      );

      expect(await outFile.exists(), isTrue);
      final text = await outFile.readAsString();
      expect(text, contains('Body of Ch 1'));
      expect(text, contains('Body of Ch 2'));
      expect(attempts['https://t/2'], 2);
      expect(progressEvents.length, 2);
      expect(progressEvents.last.failedCount, 0);
    });
  });
}
