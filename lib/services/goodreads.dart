// Flutter imports:
import 'package:flutter/foundation.dart';

// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' show parse;

// Project imports:
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/logger.dart';

class CategoryBookData {
  final String? title;
  final String? thumbnail;
  final String? link;
  final String? author;
  final String? searchQuery;
  final Map<String, String>? coverHeaders;

  CategoryBookData({
    this.title,
    this.thumbnail,
    this.link,
    this.author,
    this.searchQuery,
    this.coverHeaders,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CategoryBookData &&
        other.title == title &&
        other.thumbnail == thumbnail &&
        other.link == link;
  }

  @override
  int get hashCode {
    return title.hashCode ^
        thumbnail.hashCode ^
        link.hashCode; // Using XOR to combine hash codes
  }
}

String baseUrl = "https://www.goodreads.com/";

class SubCategoriesTypeList {
  @visibleForTesting
  List<CategoryBookData> parseHtml(String html) => _parser(html);

  List<CategoryBookData> _parser(dynamic data) {
    var document = parse(data.toString());
    var categoryList = document.querySelectorAll('.listImgs a');
    List<CategoryBookData> categoriesBooks = [];
    for (var element in categoryList) {
      final img = element.querySelector('img');
      final title = img?.attributes['title'];
      final thumbnail = img?.attributes['src'];
      if (title != null && title.trim().isNotEmpty && thumbnail != null) {
        final link = element.attributes['href'] ?? '';
        categoriesBooks.add(
          CategoryBookData(
            title: title.trim(),
            thumbnail: thumbnail
                .replaceAll("._SY75_.", "._SY225_.")
                .replaceAll("._SX50_.", "._SX148_."),
            link: link,
          ),
        );
      }
    }
    return categoriesBooks;
  }

  Future<List<CategoryBookData>> categoriesBooks({required String url}) async {
    final logger = AppLogger();
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 6),
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                    '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
          },
        ),
      );
      final response = await dio.get('$baseUrl$url');
      final response1 = await dio.get('$baseUrl$url?page=2');
      return _parser('${response.data.toString()}${response1.data.toString()}');
    } on DioException catch (e) {
      logger.error('Failed to fetch categories',
          tag: 'GoodReads', error: e.message ?? e.error);
      throw NetworkError.fromException(e,
          responseBody: e.response?.data?.toString());
    }
  }
}
