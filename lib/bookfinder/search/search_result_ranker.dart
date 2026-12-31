// Project imports:
import 'package:openlib/bookfinder/search/chinese_script_converter.dart';
import 'package:openlib/core/book_models.dart';

/// Multi-source search result deduplication, similarity scoring, and optional
/// content-level Simplified Chinese normalization.
class SearchResultRanker {
  SearchResultRanker._();

  static final RegExp _punctuationPattern = RegExp(
    r'''[\s\-_:：,，.。;；!！?？'"“”‘’()（）\[\]【】《》<>·/\\]+''',
  );

  /// Normalizes text for cross-source comparison (lowercase, Simplified CJK,
  /// stripped whitespace and punctuation).
  static String normalizeForMatch(String input) {
    if (input.isEmpty) return '';
    final simp = ChineseScriptConverter.toSimplified(input).toLowerCase();
    return simp.replaceAll(_punctuationPattern, '');
  }

  /// Extracts a normalized format token (`epub`, `txt`, `pdf`, etc.) from
  /// [BookData.info] if recognizable.
  static String extractFormatHint(String? info) {
    if (info == null || info.isEmpty) return '';
    final lower = info.toLowerCase();
    for (final ext in const ['epub', 'txt', 'pdf', 'azw3', 'mobi', 'cbz', 'cbr']) {
      if (RegExp(r'\b' + ext + r'\b').hasMatch(lower)) return ext;
    }
    return '';
  }

  static String _formatKey(BookData book) {
    final ext = book.format?.trim().replaceFirst(RegExp(r'^\.+'), '').toLowerCase();
    return ext == null || ext.isEmpty ? extractFormatHint(book.info) : ext;
  }

  /// Deduplicates results across providers:
  /// 1. Same non-empty lowercase MD5 -> keep first (or richer record).
  /// 2. Same normalized `(title, author, format)` when both title and author
  ///    are non-empty and not "unknown" -> keep richer record.
  /// 3. Fallback by exact [BookData.link] so distinct md5-less entries survive.
  ///
  /// When [queryText] is provided and non-empty, results are stably sorted by
  /// relevance score (exact title > prefix > substring > character overlap).
  static List<BookData> dedupeAndRank(
    List<BookData> books, {
    String queryText = '',
    bool convertToSimplified = false,
    Set<String> preferredSources = const {},
    String sort = '',
  }) {
    final result = <BookData>[];
    final md5Index = <String, int>{};
    final linkIndex = <String, int>{};
    final sigIndex = <String, int>{};

    for (final raw in books) {
      final book = convertToSimplified ? toSimplifiedBook(raw) : raw;
      final md5Key = book.md5.trim().toLowerCase();
      final linkKey = book.link.trim();
      final normTitle = normalizeForMatch(book.title);
      final normAuthor = normalizeForMatch(book.author ?? '');
      final hasAuthor = normAuthor.isNotEmpty &&
          normAuthor != 'unknown' &&
          normAuthor != '佚名';
      final fmt = _formatKey(book);
      final srcKey = (book.source ?? '').trim().toLowerCase();
      // Only collapse title+author duplicates within the same source so
      // switching to another source tab never hides its own result.
      final sigKey = (normTitle.isNotEmpty && hasAuthor)
          ? '$srcKey|$normTitle|$normAuthor|$fmt'
          : '';

      int? existingIdx;
      if (md5Key.isNotEmpty && md5Index.containsKey(md5Key)) {
        existingIdx = md5Index[md5Key];
      } else if (linkKey.isNotEmpty && linkIndex.containsKey(linkKey)) {
        existingIdx = linkIndex[linkKey];
      } else if (sigKey.isNotEmpty && sigIndex.containsKey(sigKey)) {
        existingIdx = sigIndex[sigKey];
      }

      if (existingIdx != null) {
        if (_richnessScore(book) > _richnessScore(result[existingIdx])) {
          result[existingIdx] = book;
        }
        continue;
      }

      final idx = result.length;
      result.add(book);
      if (md5Key.isNotEmpty) md5Index[md5Key] = idx;
      if (linkKey.isNotEmpty) linkIndex[linkKey] = idx;
      if (sigKey.isNotEmpty) sigIndex[sigKey] = idx;
    }

    final normQuery = normalizeForMatch(queryText);
    if ((normQuery.isEmpty && preferredSources.isEmpty && sort.isEmpty) ||
        result.length <= 1) {
      return result;
    }

    final indexed = [
      for (var i = 0; i < result.length; i++)
        (
          index: i,
          book: result[i],
          score: relevanceScore(result[i], normQuery) +
              (preferredSources.contains(result[i].source) ? 400 : 0),
          year: _extractYear(result[i].info),
          sizeBytes: _extractSizeBytes(result[i].info),
        ),
    ];
    indexed.sort((a, b) {
      // Keep matching content-type sources ahead regardless of sort mode.
      final prefA = preferredSources.contains(a.book.source) ? 0 : 1;
      final prefB = preferredSources.contains(b.book.source) ? 0 : 1;
      if (prefA != prefB) return prefA.compareTo(prefB);

      if (sort == 'newest' || sort == 'oldest') {
        final ya = a.year;
        final yb = b.year;
        if (ya != null && yb != null && ya != yb) {
          return sort == 'newest' ? yb.compareTo(ya) : ya.compareTo(yb);
        }
        if (ya != null && yb == null) return -1;
        if (ya == null && yb != null) return 1;
      } else if (sort == 'largest' || sort == 'smallest') {
        final sa = a.sizeBytes;
        final sb = b.sizeBytes;
        if (sa != null && sb != null && sa != sb) {
          return sort == 'largest' ? sb.compareTo(sa) : sa.compareTo(sb);
        }
        if (sa != null && sb == null) return -1;
        if (sa == null && sb != null) return 1;
      }

      final cmp = b.score.compareTo(a.score);
      if (cmp != 0) return cmp;
      return a.index.compareTo(b.index);
    });
    return [for (final item in indexed) item.book];
  }

  static int? _extractYear(String? info) {
    if (info == null || info.isEmpty) return null;
    final m = RegExp(r'\b(19\d{2}|20\d{2})\b').firstMatch(info);
    return m != null ? int.tryParse(m.group(1)!) : null;
  }

  static double? _extractSizeBytes(String? info) {
    if (info == null || info.isEmpty) return null;
    final m = RegExp(
      r'(\d+(?:\.\d+)?)\s*(GB|MB|KB|B)\b',
      caseSensitive: false,
    ).firstMatch(info);
    if (m == null) return null;
    final value = double.tryParse(m.group(1)!);
    if (value == null) return null;
    return switch (m.group(2)!.toUpperCase()) {
      'GB' => value * 1024 * 1024 * 1024,
      'MB' => value * 1024 * 1024,
      'KB' => value * 1024,
      _ => value,
    };
  }

  /// Computes a lightweight relevance score for [book] against a pre-normalized
  /// [normQuery]. Higher is better.
  static int relevanceScore(BookData book, String normQuery) {
    if (normQuery.isEmpty) return 0;
    final normTitle = normalizeForMatch(book.title);
    final normAuthor = normalizeForMatch(book.author ?? '');
    var score = 0;

    if (normTitle == normQuery) {
      score += 1000;
    } else if (normTitle.startsWith(normQuery)) {
      score += 700;
    } else if (normTitle.contains(normQuery)) {
      score += 500;
    } else {
      final overlap = _bigramOverlap(normQuery, normTitle);
      score += (overlap * 300).round();
    }

    if (normAuthor.isNotEmpty && normAuthor.contains(normQuery)) {
      score += 200;
    }

    // Gentle tie-breakers for richer metadata / reader-friendly formats.
    if ((book.thumbnail ?? '').isNotEmpty) score += 15;
    final fmt = _formatKey(book);
    if (fmt == 'epub') score += 10;
    if (fmt == 'txt') score += 5;
    return score;
  }

  static double _bigramOverlap(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0;
    if (a.length == 1) return b.contains(a) ? 1.0 : 0.0;
    final setA = <String>{};
    for (var i = 0; i + 1 < a.length; i++) {
      setA.add(a.substring(i, i + 2));
    }
    var hits = 0;
    for (final gram in setA) {
      if (b.contains(gram)) hits++;
    }
    return hits / setA.length;
  }

  static int _richnessScore(BookData book) {
    var score = 0;
    if ((book.thumbnail ?? '').isNotEmpty) score += 3;
    if ((book.info ?? '').trim().isNotEmpty) score += 2;
    if ((book.author ?? '').trim().isNotEmpty &&
        book.author!.toLowerCase() != 'unknown') {
      score += 2;
    }
    if ((book.publisher ?? '').trim().isNotEmpty) score += 1;
    if (book.md5.trim().isNotEmpty) score += 1;
    return score;
  }

  /// Converts display metadata of [book] to Simplified Chinese.
  static BookData toSimplifiedBook(BookData book) {
    return BookData(
      title: ChineseScriptConverter.toSimplified(book.title),
      author: book.author != null
          ? ChineseScriptConverter.toSimplified(book.author!)
          : null,
      thumbnail: book.thumbnail,
      link: book.link,
      md5: book.md5,
      publisher: book.publisher != null
          ? ChineseScriptConverter.toSimplified(book.publisher!)
          : null,
      info: book.info,
      format: book.format,
      source: book.source,
    );
  }
}
