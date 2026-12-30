import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/services/search_manager.dart';

void main() {
  const url = 'https://www.sudugu.cc/123/';
  Future<BookInfoData?> detail(String html) {
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
        onRequest: (options, handler) => handler.resolve(
          Response<String>(
              requestOptions: options, data: html, statusCode: 200),
        ),
      ));
    return WebNovelHtmlProvider.fetchBookInfo(url, dio: dio);
  }

  test('速读谷搜索重定向与详情使用同一张封面和书名', () async {
    const html =
        '''<div class="item"><a href="/123/#dir"><img src="/files/article/image/123.jpg"></a>
    <div class="itemtxt"><h1><i><script>towan('123')</script>万字</i><a href="/123/#dir">万相之王</a></h1>
    <a href="/modules/article/authorarticle.php">作者：天蚕土豆</a></div></div>
    <div id="list"><li><a href="1.html">第一章</a></li></div>''';
    final provider = WebNovelHtmlProvider(
        id: SearchProviderId.sudugu,
        displayName: '速读谷',
        defaultBaseUrl: 'https://www.sudugu.cc',
        searchPath: '/search',
        queryParam: 'q',
        dio: Dio());
    final row = provider
        .parseSearchHtml(html, 'https://www.sudugu.cc', finalUrl: url)
        .single;
    final book = (await detail(html))!;
    expect(book.title, '万相之王');
    expect(book.title, row.title);
    expect(book.author, '天蚕土豆');
    expect(book.thumbnail, 'https://www.sudugu.cc/files/article/image/123.jpg');
    expect(book.thumbnail, row.thumbnail);
    expect(book.withCoverFallback('https://other.example/a.jpg'), same(book));
  });

  test('空 OG 图片回退到懒加载封面，按详情地址解析相对路径', () async {
    final book = await detail(
        '<meta property="og:image" content=""><h1>书</h1><div id="fmimg"><img data-src="cover.jpg" src="nocover.jpg"></div>');
    expect(book?.thumbnail, '${url}cover.jpg');
  });

  test('详情缺图时保留列表封面与下载字段', () async {
    final book = (await detail('<h1>无图书</h1>'))!;
    book.mirror = 'mirror';
    book.isFastDownload = true;
    expect(book.withCoverFallback(' '), same(book));
    final merged = book.withCoverFallback(' https://img.example/1.jpg ');
    expect(merged.thumbnail, 'https://img.example/1.jpg');
    expect(merged.md5, book.md5);
    expect(merged.link, book.link);
    expect(merged.mirror, 'mirror');
    expect(merged.isFastDownload, isTrue);
    expect(book.thumbnail, isNull);
  });
}
