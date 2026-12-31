/// Shared catalog book result and detail models across all search providers.
class BookData {
  final String title;
  final String? author;
  final String? thumbnail;
  final String link;
  final String md5;
  final String? publisher;
  final String? info;
  final String? format;

  /// Which catalog produced this result, for UI labelling. Null on
  /// records that predate tagging (trending rows, older caches).
  final String? source;

  BookData({
    required this.title,
    this.author,
    this.thumbnail,
    required this.link,
    required this.md5,
    this.publisher,
    this.info,
    this.format,
    this.source,
  });

  BookData copyWith({String? source, String? thumbnail}) => BookData(
        title: title,
        author: author,
        thumbnail: thumbnail ?? this.thumbnail,
        link: link,
        md5: md5,
        publisher: publisher,
        info: info,
        format: format,
        source: source ?? this.source,
      );
}

class BookInfoData extends BookData {
  String? mirror;
  final String? description;
  bool isFastDownload;

  BookInfoData({
    required super.title,
    required super.author,
    required super.thumbnail,
    required super.publisher,
    required super.info,
    required super.link,
    required super.md5,
    required super.format,
    required this.mirror,
    required this.description,
    this.isFastDownload = false,
  });

  BookInfoData withCoverFallback(String? candidate) {
    final fallback = candidate?.trim() ?? '';
    if ((thumbnail?.trim().isNotEmpty ?? false) || fallback.isEmpty) return this;
    return BookInfoData(
      title: title,
      author: author,
      thumbnail: fallback,
      publisher: publisher,
      info: info,
      link: link,
      md5: md5,
      format: format,
      mirror: mirror,
      description: description,
      isFastDownload: isFastDownload,
    );
  }
}
