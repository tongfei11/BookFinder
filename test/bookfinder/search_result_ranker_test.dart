// Package imports:
import 'package:flutter_test/flutter_test.dart';

// Project imports:
import 'package:openlib/bookfinder/search/search_result_ranker.dart';
import 'package:openlib/core/book_models.dart';

void main() {
  group('SearchResultRanker', () {
    test('deduplicates Simplified and Traditional matches keeping richer record',
        () {
      final books = [
        BookData(
          title: '三體',
          author: '劉慈欣',
          link: 'https://haodoo.net/1',
          md5: '',
          info: 'EPUB',
        ),
        BookData(
          title: '三体',
          author: '刘慈欣',
          link: 'https://zlib.test/2',
          md5: 'abc123',
          thumbnail: 'https://img.test/cover.jpg',
          info: 'Chinese, EPUB, 1.2 MB',
        ),
        BookData(
          title: '三体',
          author: '刘慈欣',
          link: 'https://libgen.test/3',
          md5: 'def456',
          info: 'Chinese, PDF, 5 MB',
        ),
      ];

      final result = SearchResultRanker.dedupeAndRank(
        books,
        queryText: '三体',
        convertToSimplified: true,
      );
      expect(result.length, 2);
      expect(result.first.thumbnail, 'https://img.test/cover.jpg');
      expect(result.first.title, '三体');
      expect(result[1].info, contains('PDF'));
    });

    test('ranks exact title ahead of prefix and substring matches', () {
      final books = [
        BookData(title: '深入理解三体世界', author: '甲', link: 'https://a/1', md5: '1'),
        BookData(title: '三体前传', author: '乙', link: 'https://a/2', md5: '2'),
        BookData(title: '三体', author: '刘慈欣', link: 'https://a/3', md5: '3'),
      ];

      final ranked = SearchResultRanker.dedupeAndRank(books, queryText: '三体');
      expect(ranked.map((b) => b.title).toList(), ['三体', '三体前传', '深入理解三体世界']);
    });

    test('preserves distinct links when md5 and author are empty', () {
      final books = [
        BookData(title: 'Z1', link: 'https://z/1', md5: ''),
        BookData(title: 'Z1', link: 'https://z/2', md5: ''),
      ];
      final result = SearchResultRanker.dedupeAndRank(books);
      expect(result.length, 2);
    });

    test('boosts preferredSources when content type targets light/web novels',
        () {
      final books = [
        BookData(
          title: '某轻小说',
          author: 'A',
          link: 'https://z/1',
          md5: '1',
          source: 'Z-Library',
        ),
        BookData(
          title: '某轻小说',
          author: 'B',
          link: 'https://c/2',
          md5: '2',
          source: 'CopyManga 轻小说',
        ),
      ];
      final ranked = SearchResultRanker.dedupeAndRank(
        books,
        queryText: '某轻小说',
        preferredSources: {'CopyManga 轻小说'},
      );
      expect(ranked.first.source, 'CopyManga 轻小说');
    });

    test('supports newest/oldest/largest/smallest client-side sorting', () {
      final books = [
        BookData(title: 'A', author: 'X', link: 'https://a/1', md5: '1', info: 'EPUB, 500 KB, 2020'),
        BookData(title: 'B', author: 'Y', link: 'https://a/2', md5: '2', info: 'EPUB, 3.2 MB, 2024'),
        BookData(title: 'C', author: 'Z', link: 'https://a/3', md5: '3', info: 'PDF, 1.5 MB, 2018'),
      ];
      expect(
        SearchResultRanker.dedupeAndRank(books, sort: 'newest').first.title,
        'B',
      );
      expect(
        SearchResultRanker.dedupeAndRank(books, sort: 'oldest').first.title,
        'C',
      );
      expect(
        SearchResultRanker.dedupeAndRank(books, sort: 'largest').first.title,
        'B',
      );
      expect(
        SearchResultRanker.dedupeAndRank(books, sort: 'smallest').first.title,
        'A',
      );
    });
  });
}
