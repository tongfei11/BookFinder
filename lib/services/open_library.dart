// Package imports:
import 'package:dio/dio.dart';
import 'package:html/parser.dart' show parse;

// Project imports:
import 'package:openlib/services/logger.dart';

class TrendingBookData {
  final String? title;
  final String? thumbnail;
  final String? author;
  final String? searchQuery;
  final Map<String, String>? coverHeaders;

  TrendingBookData({
    this.title,
    this.thumbnail,
    this.author,
    this.searchQuery,
    this.coverHeaders,
  });
}

abstract class TrendingBooksImpl {
  static const Map<String, String> _defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/125.0 Safari/537.36',
  };

  String url = '';
  int timeOutDuration = 8;
  final AppLogger _logger = AppLogger();
  List<TrendingBookData> _parser(dynamic data);

  Future<List<TrendingBookData>> trendingBooks() async {
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: Duration(seconds: timeOutDuration),
          sendTimeout: const Duration(seconds: 6),
          headers: _defaultHeaders,
        ),
      );
      final response = await dio.get(url);
      return _parser(response.data.toString());
    } on DioException catch (e) {
      _logger.warning('Failed to fetch trending books',
          tag: 'TrendingBooks', metadata: {'url': url, 'error': e.message});
      return [];
    } catch (e) {
      _logger.warning('Failed to fetch trending books',
          tag: 'TrendingBooks', metadata: {'url': url, 'error': '$e'});
      return [];
    }
  }
}

class OpenLibrary extends TrendingBooksImpl {
  OpenLibrary() {
    super.url = "https://openlibrary.org/trending/daily";
  }

  @override
  List<TrendingBookData> _parser(data) {
    var document = parse(data.toString());
    var bookList =
        document.querySelectorAll('li[class="searchResultItem sri--w-main"]');
    List<TrendingBookData> trendingBooks = [];
    for (var element in bookList) {
      if (element.querySelector('h3[class="booktitle"]')?.text != null &&
          element.querySelector('img[itemprop="image" ]')?.attributes['src'] !=
              null) {
        String? thumbnail =
            element.querySelector('img[itemprop="image" ]')?.attributes['src'];
        trendingBooks.add(
          TrendingBookData(
              title:
                  element.querySelector('h3[class="booktitle"]')?.text.trim(),
              thumbnail: 'https:${thumbnail.toString()}'),
        );
      }
    }
    return trendingBooks;
  }

  @override
  Future<List<TrendingBookData>> trendingBooks() async {
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
          sendTimeout: const Duration(seconds: 6),
          headers: TrendingBooksImpl._defaultHeaders,
        ),
      );
      final response = await dio.get(url);
      final response2 =
          await dio.get("https://openlibrary.org/trending/daily?page=2");
      return _parser('${response.data.toString()}${response2.data.toString()}');
    } on DioException catch (e) {
      _logger.warning('Failed to fetch OpenLibrary trending books',
          tag: 'OpenLibrary', metadata: {'error': e.message});
      return [];
    } catch (e) {
      _logger.warning('Failed to fetch OpenLibrary trending books',
          tag: 'OpenLibrary', metadata: {'error': '$e'});
      return [];
    }
  }
}

class GoodReads extends TrendingBooksImpl {
  GoodReads() {
    super.url = "https://www.goodreads.com/shelf/show/trending";
  }

  @override
  List<TrendingBookData> _parser(data) {
    var document = parse(data.toString());
    var bookList = document.querySelectorAll('div[class="elementList"]');
    List<TrendingBookData> trendingBooks = [];
    for (var element in bookList) {
      if (element
                  .querySelector('a[class="leftAlignedImage"]')
                  ?.attributes['title'] !=
              null &&
          element.querySelector('img')?.attributes['src'] != null) {
        String? thumbnail = element.querySelector('img')?.attributes['src'];
        trendingBooks.add(
          TrendingBookData(
              title: element
                  .querySelector('a[class="leftAlignedImage"]')
                  ?.attributes['title']
                  .toString()
                  .trim(),
              thumbnail: thumbnail
                  .toString()
                  .replaceAll("._SY75_.", "._SY225_.")
                  .replaceAll("._SX50_.", "._SX148_.")),
        );
      }
    }
    return trendingBooks;
  }
}

class PenguinRandomHouse extends TrendingBooksImpl {
  PenguinRandomHouse() {
    super.url =
        "https://www.penguinrandomhouse.com/ajaxc/categories/books/?from=0&to=50&contentId=&elClass=book&dataType=html&catFilter=best-sellers";
  }

  @override
  List<TrendingBookData> _parser(data) {
    var document = parse(data.toString());
    var bookList = document.querySelectorAll('div[class="book"]');
    List<TrendingBookData> trendingBooks = [];
    for (var element in bookList) {
      if (element.querySelector('div[class="title"]')?.text != null &&
          element
                  .querySelector('img[class="responsive_img"]')
                  ?.attributes['src'] !=
              null) {
        String? thumbnail = element
            .querySelector('img[class="responsive_img"]')
            ?.attributes['src'];
        trendingBooks.add(
          TrendingBookData(
              title: element
                  .querySelector('div[class="title"]')
                  ?.text
                  .toString()
                  .trim(),
              thumbnail: thumbnail.toString()),
        );
      }
    }
    return trendingBooks;
  }
}

class BookDigits extends TrendingBooksImpl {
  BookDigits() {
    super.url = "https://bookdigits.com/fresh";
  }

  @override
  List<TrendingBookData> _parser(data) {
    var document = parse(data.toString());
    var bookList = document.querySelectorAll('div[class="list-row"]');
    List<TrendingBookData> trendingBooks = [];
    for (var element in bookList) {
      if (element.querySelector('div[class="list-title link-reg"]')?.text !=
              null &&
          element.querySelector('img')?.attributes['src'] != null) {
        String? thumbnail = element.querySelector('img')?.attributes['src'];
        trendingBooks.add(
          TrendingBookData(
              title: element
                  .querySelector('div[class="list-title link-reg"]')
                  ?.text
                  .toString()
                  .trim(),
              thumbnail: thumbnail.toString()),
        );
      }
    }
    return trendingBooks;
  }
}
