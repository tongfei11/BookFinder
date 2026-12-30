// Dart imports:
import 'dart:convert';

// Package imports:
import 'package:dio/dio.dart';
import 'package:html/dom.dart' show Document;
import 'package:html/parser.dart' as html_parser;

// Project imports:
import 'package:openlib/bookfinder/downloads/chapter_book_builder.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/search_manager.dart';

/// Reusable HTML search provider for Biquge-family / chaptered web-novel sites
/// (`xbiquge.info`, `d8zw.com`, `fsshu.com`, `quanben.io`, `linovelib.com`).
class WebNovelHtmlProvider implements SearchProvider {
  WebNovelHtmlProvider({
    required this.id,
    required this.displayName,
    required this.defaultBaseUrl,
    required this.searchPath,
    required this.queryParam,
    this.usePost = false,
    this.isLightNovel = false,
    this.extraPostData = const {},
    this.extraHeaders = const {},
    Dio? dio,
    String? baseUrl,
  })  : _dio = dio ??
            createDioWithLogging(
              options: BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                      'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
                },
              ),
            ),
        _baseUrl = ((baseUrl == null || baseUrl.trim().isEmpty)
                ? defaultBaseUrl
                : baseUrl.trim())
            .replaceAll(RegExp(r'/+$'), '');

  @override
  final SearchProviderId id;

  @override
  final String displayName;

  final String defaultBaseUrl;
  final String searchPath;
  final String queryParam;
  final bool usePost;
  final bool isLightNovel;
  final Map<String, String> extraPostData;
  final Map<String, String> extraHeaders;
  final Dio _dio;
  final String _baseUrl;

  @override
  Future<List<BookData>> search(SearchQuery query) async {
    final q = query.text.trim();
    if (q.isEmpty) return const [];
    final url = '$_baseUrl$searchPath';
    Response<String> resp;
    if (usePost) {
      final postHeaders = <String, dynamic>{
        'Referer': '$_baseUrl/',
        ...extraHeaders,
      };
      resp = await _dio.post<String>(
        url,
        data: {...extraPostData, queryParam: q},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: postHeaders,
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
      final status = resp.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        final loc = resp.headers.value('location')?.trim();
        if (loc != null && loc.isNotEmpty) {
          final redirectUrl = Uri.parse(url).resolve(loc).toString();
          resp = await _dio.get<String>(
            redirectUrl,
            options: Options(
              headers: postHeaders,
              validateStatus: (_) => true,
            ),
          );
        }
      }
    } else {
      resp = await _dio.get<String>(
        url,
        queryParameters: {queryParam: q},
        options: Options(
          headers: extraHeaders.isNotEmpty ? extraHeaders : null,
          validateStatus: (_) => true,
        ),
      );
    }
    if (resp.statusCode != 200 || resp.data == null) return const [];
    final body = resp.data!;
    if (body.contains('搜索间隔') || body.contains('搜索太频繁')) {
      final secMatch = RegExp(r'(\d+)\s*秒').firstMatch(body);
      final waitSec = int.tryParse(secMatch?.group(1) ?? '') ?? 15;
      throw ProviderRateLimitException(
        sourceName: displayName,
        retryAfter: Duration(seconds: waitSec),
      );
    }
    final finalUrl = resp.realUri.toString();
    return parseSearchHtml(body, _baseUrl, finalUrl: finalUrl);
  }

  static String _cleanTitle(Document doc, String title) {
    final linkedTitle = doc.querySelector('.itemtxt h1 a')?.text.trim();
    if (linkedTitle != null && linkedTitle.isNotEmpty) return linkedTitle;
    if (doc.querySelector('.itemtxt h1, .itemimg') == null) return title;
    return title.replaceFirst(RegExp(r'^\s*[\d.,]*\s*万字\s*'), '').trim();
  }

  static String? _detailCover(Document doc, String url) {
    final base = Uri.tryParse(url);
    if (base == null) return null;
    final img = doc.querySelector(
        '.item > a[href*="#dir"] img, .itemimg img, #fmimg img, .book-img img, img[itemprop="image"], .book-info img') ??
        doc.querySelector('.list2 img, img[src*="/files/article/image/"]');
    for (final candidate in [
      doc.querySelector('meta[property="og:image"], meta[name="og:image"]')?.attributes['content'],
      img?.attributes['data-original'],
      img?.attributes['data-src'],
      img?.attributes['src'],
    ]) {
      final raw = candidate?.trim() ?? '';
      if (raw.isEmpty || raw.toLowerCase().contains('nocover')) continue;
      final ref = Uri.tryParse(raw);
      if (ref == null) continue;
      final link = base.resolveUri(ref);
      if ((link.scheme == 'https' || link.scheme == 'http') && link.host.isNotEmpty) {
        return link.toString();
      }
    }
    return null;
  }

  List<BookData> parseSearchHtml(
    String html,
    String baseUrl, {
    String? finalUrl,
  }) {
    final doc = html_parser.parse(html);
    final seen = <String>{};
    final out = <BookData>[];

    // Single-book redirect (e.g. sudugu.cc redirects exact matches to `/<id>/`).
    if (finalUrl != null &&
        RegExp(r'/\d+/?$').hasMatch(Uri.tryParse(finalUrl)?.path ?? '') &&
        doc.querySelector('#list') != null) {
      final h1 = doc.querySelector('.itemtxt h1, h1');
      if (h1 != null) {
        for (final junk in h1.querySelectorAll('script, style, span')) {
          junk.remove();
        }
      }
      final title = _cleanTitle(doc,
          doc.querySelector('meta[property="og:title"]')?.attributes['content']?.trim() ??
              h1?.text.trim() ?? '');
      if (title.isNotEmpty) {
        final thumb = _detailCover(doc, finalUrl);
        final authorText = doc
            .querySelector('meta[property="og:novel:author"]')
            ?.attributes['content']
            ?.trim() ??
            doc.querySelectorAll('.itemtxt li').map((e) => e.text.trim()).firstWhere(
                  (t) => t.startsWith('作者：') || t.startsWith('作者:'),
                  orElse: () => '',
                ).replaceFirst(RegExp(r'^作者[：:]\s*'), '').trim();
        return [
          BookData(
            title: title,
            author: authorText.isNotEmpty ? authorText : 'Unknown',
            thumbnail: thumb,
            link: finalUrl,
            md5: '${id.name}:${finalUrl.hashCode.toRadixString(16)}',
            info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
            source: displayName,
          ),
        ];
      }
    }

    // Primary layout: .box.hot dl (d8zw / fsshu / xbiquge.info) & #sitembox dl (shuhaige.net)
    final dlItems = doc.querySelectorAll('.box.hot dl, #sitembox dl');
    for (final dl in dlItems) {
      final a = dl.querySelector('dd > h3 > a');
      if (a == null) continue;
      final href = a.attributes['href']?.trim() ?? '';
      final rawTitle = a.text.trim();
      final title = rawTitle.replaceFirst(RegExp(r'^\[[^\]]*\]\s*'), '').trim();
      if (href.isEmpty || title.isEmpty || href.startsWith('javascript:')) {
        continue;
      }
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//')
              ? 'https:$href'
              : '$baseUrl${href.startsWith('/') ? '' : '/'}$href');
      if (!seen.add(fullUrl)) continue;
      final author = dl
          .querySelector('dd.book_other > span, dd span')
          ?.text
          .trim();
      final rawImg = dl.querySelector('dt img')?.attributes['src']?.trim();
      final thumb = (rawImg != null &&
              rawImg.isNotEmpty &&
              !rawImg.toLowerCase().contains('nocover'))
          ? (rawImg.startsWith('http')
              ? rawImg
              : (rawImg.startsWith('//')
                  ? 'https:$rawImg'
                  : '$baseUrl${rawImg.startsWith('/') ? '' : '/'}$rawImg'))
          : null;
      out.add(BookData(
        title: title,
        author: (author != null && author.isNotEmpty) ? author : 'Unknown',
        thumbnail: thumb,
        link: fullUrl,
        md5: '${id.name}:${fullUrl.hashCode.toRadixString(16)}',
        info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
        source: displayName,
      ));
      if (out.length >= 25) return out;
    }

    // Secondary layout: .list2 (quanben.io)
    final list2Items = doc.querySelectorAll('div.list2');
    for (final item in list2Items) {
      final a = item.querySelector('h3 a');
      if (a == null) continue;
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (href.isEmpty || title.isEmpty || href.startsWith('javascript:')) {
        continue;
      }
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//')
              ? 'https:$href'
              : '$baseUrl${href.startsWith('/') ? '' : '/'}$href');
      if (!seen.add(fullUrl)) continue;
      final author =
          item.querySelector('span[itemprop="author"]')?.text.trim();
      final rawImg = item.querySelector('img')?.attributes['src']?.trim();
      final thumb = (rawImg != null && rawImg.isNotEmpty)
          ? (rawImg.startsWith('http')
              ? rawImg
              : (rawImg.startsWith('//')
                  ? 'https:$rawImg'
                  : '$baseUrl${rawImg.startsWith('/') ? '' : '/'}$rawImg'))
          : null;
      out.add(BookData(
        title: title,
        author: (author != null && author.isNotEmpty) ? author : 'Unknown',
        thumbnail: thumb,
        link: fullUrl,
        md5: '${id.name}:${fullUrl.hashCode.toRadixString(16)}',
        info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
        source: displayName,
      ));
      if (out.length >= 25) return out;
    }

    // Sudugu layout: #fengtui .item
    final suduguItems = doc.querySelectorAll('#fengtui .item');
    for (final item in suduguItems) {
      final a = item.querySelector('.itemtxt h3 a, h3 a');
      if (a == null) continue;
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (href.isEmpty || title.isEmpty || href.startsWith('javascript:')) {
        continue;
      }
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//')
              ? 'https:$href'
              : '$baseUrl${href.startsWith('/') ? '' : '/'}$href');
      if (!seen.add(fullUrl)) continue;
      final authorLine = item
          .querySelectorAll('.itemtxt li')
          .map((e) => e.text.trim())
          .firstWhere(
            (t) => t.startsWith('作者：') || t.startsWith('作者:'),
            orElse: () => '',
          )
          .replaceFirst(RegExp(r'^作者[：:]\s*'), '')
          .trim();
      final rawImg = item.querySelector('img')?.attributes['src']?.trim();
      final thumb = (rawImg != null && rawImg.isNotEmpty)
          ? (rawImg.startsWith('http')
              ? rawImg
              : (rawImg.startsWith('//')
                  ? 'https:$rawImg'
                  : '$baseUrl${rawImg.startsWith('/') ? '' : '/'}$rawImg'))
          : null;
      out.add(BookData(
        title: title,
        author: authorLine.isNotEmpty ? authorLine : 'Unknown',
        thumbnail: thumb,
        link: fullUrl,
        md5: '${id.name}:${fullUrl.hashCode.toRadixString(16)}',
        info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
        source: displayName,
      ));
      if (out.length >= 25) return out;
    }

    // Dingdian888 layout: li containing span.name a + span.zuo
    final dingdianItems = doc.querySelectorAll('li');
    for (final li in dingdianItems) {
      final a = li.querySelector('span.name a');
      if (a == null) continue;
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (href.isEmpty || title.isEmpty || href.startsWith('javascript:')) {
        continue;
      }
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//')
              ? 'https:$href'
              : '$baseUrl${href.startsWith('/') ? '' : '/'}$href');
      if (!seen.add(fullUrl)) continue;
      final author = li.querySelector('span.zuo')?.text.trim();
      out.add(BookData(
        title: title,
        author: (author != null && author.isNotEmpty) ? author : 'Unknown',
        link: fullUrl,
        md5: '${id.name}:${fullUrl.hashCode.toRadixString(16)}',
        info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
        source: displayName,
      ));
      if (out.length >= 25) return out;
    }

    final anchors = doc.querySelectorAll(
      'table.grid td a, .result-item-title a, .book-info h4 a, .list2 h3 a, .novelslist2 a, .s2 a, h4.bookname a',
    );
    for (final a in anchors) {
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (href.isEmpty || title.isEmpty || title.length > 60) continue;
      if (href.startsWith('javascript:')) continue;
      final fullUrl = href.startsWith('http')
          ? href
          : (href.startsWith('//')
              ? 'https:$href'
              : '$baseUrl${href.startsWith('/') ? '' : '/'}$href');
      if (!seen.add(fullUrl)) continue;
      out.add(BookData(
        title: title,
        author: 'Unknown',
        link: fullUrl,
        md5: '${id.name}:${fullUrl.hashCode.toRadixString(16)}',
        info: isLightNovel ? '中文, 轻小说, 分章' : '中文, 网文, 分章',
        source: displayName,
      ));
      if (out.length >= 25) break;
    }
    return out;
  }

  /// Fetches metadata for a chaptered web-novel detail page (`d8zw` / `fsshu` /
  /// `xbiquge.info` / `quanben` / `linovelib`) using OpenGraph meta tags and
  /// chapter link counts.
  static Future<BookInfoData?> fetchBookInfo(String url, {Dio? dio}) async {
    final client = dio ??
        createDioWithLogging(
          options: BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 18),
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
            },
          ),
        );
    final resp = await client.get<String>(
      url,
      options: Options(validateStatus: (_) => true),
    );
    if (resp.statusCode != 200 || resp.data == null) return null;
    final doc = html_parser.parse(resp.data!);
    final uri = Uri.tryParse(url);

    String? meta(String prop) => doc
        .querySelector('meta[property="$prop"], meta[name="$prop"]')
        ?.attributes['content']
        ?.trim();

    final h1El = doc.querySelector('.itemtxt h1') ?? doc.querySelector('h1');
    if (h1El != null) {
      for (final junk in h1El.querySelectorAll('script, style, span')) {
        junk.remove();
      }
    }
    final rawTitle = meta('og:title') ??
        h1El?.text.trim() ??
        doc.querySelector('title')?.text.split('_').first.trim() ??
        '';
    final title = _cleanTitle(doc, rawTitle)
        .replaceFirst(RegExp(r'最新章节.*$'), '')
        .replaceFirst(RegExp(r'^\[[^\]]*\]\s*'), '')
        .trim();
    if (title.isEmpty) return null;

    final author = meta('og:novel:author') ??
        doc.querySelector('.itemtxt a[href*="authorarticle"]')?.text.trim()
            .replaceFirst(RegExp(r'^作者[：:]\s*'), '') ??
        doc.querySelector('span[itemprop="author"]')?.text.trim() ??
        'Unknown';
    final category = meta('og:novel:category') ??
        doc.querySelector('span[itemprop="category"]')?.text.trim() ??
        '';
    final desc = meta('og:description') ??
        doc.querySelector('.description p, [itemprop="description"]')?.text.trim();
    final cover = _detailCover(doc, resp.realUri.toString());

    final toc = parseTocFromHtml(resp.data!, url);
    final hostLabel = uri?.host ?? '网文源';

    return BookInfoData(
      title: title,
      author: author.isEmpty ? 'Unknown' : author,
      thumbnail: cover,
      link: url,
      md5: 'webnovel:${url.hashCode.toRadixString(16)}',
      publisher: hostLabel,
      info: [
        '中文',
        if (category.isNotEmpty) category else '网文',
        if (toc.isNotEmpty) '共 ${toc.length} 章',
        '分章',
      ].join(', '),
      description: (desc != null && desc.isNotEmpty) ? desc : null,
      format: 'epub',
      mirror: 'chapter://webnovel/${Uri.encodeComponent(url)}',
    );
  }

  /// Extracts ordered chapter links from a detail/TOC HTML page.
  static List<ChapterRef> parseTocFromHtml(String html, String pageUrl) {
    final doc = html_parser.parse(html);
    final baseUri = Uri.tryParse(pageUrl);

    // On d8zw/fsshu/xbiquge.info, `.book_list ul li a` holds chapters.
    // On dingdian888.com, `.fen_4 li a` holds the ordered chapter list.
    // On shuhaige.net, `dl` has two `<dt>` headers (latest + full list); walk
    // children after the 2nd `<dt>` since package:html lacks `:nth-of-type`.
    // On sudugu.cc, `#list li a` holds the ordered chapter list.
    final bookLists = doc.querySelectorAll('.book_list');
    final fen4Links = doc.querySelectorAll('.fen_4 li a');
    final shuhaigeLinks = <dynamic>[];
    if (bookLists.isEmpty && fen4Links.isEmpty) {
      for (final dl in doc.querySelectorAll('#list dl, .listmain dl, dl')) {
        var dtCount = 0;
        final afterSecondDt = <dynamic>[];
        for (final child in dl.children) {
          final tag = child.localName?.toLowerCase();
          if (tag == 'dt') {
            dtCount++;
          } else if (tag == 'dd' && dtCount >= 2) {
            final a = child.querySelector('a');
            if (a != null) afterSecondDt.add(a);
          }
        }
        if (afterSecondDt.length > shuhaigeLinks.length) {
          shuhaigeLinks
            ..clear()
            ..addAll(afterSecondDt);
        }
      }
    }
    final links = bookLists.isNotEmpty
        ? bookLists.last.querySelectorAll('li a')
        : (fen4Links.isNotEmpty
            ? fen4Links
            : (shuhaigeLinks.isNotEmpty
                ? shuhaigeLinks
                : doc.querySelectorAll(
                    '#list li a, #list dd a, .listmain dd a, dl#newlist dd a, .chapter-list a, ul.chapter a, dd a',
                  )));

    final seen = <String>{};
    final chapters = <ChapterRef>[];
    for (final a in links) {
      final href = a.attributes['href']?.trim() ?? '';
      final title = a.text.trim();
      if (href.isEmpty ||
          title.isEmpty ||
          href.startsWith('javascript:') ||
          href.startsWith('#') ||
          !href.endsWith('.html')) {
        continue;
      }
      // Skip pagination links like index_2.html
      if (RegExp(r'index_\d+\.html$', caseSensitive: false).hasMatch(href)) {
        continue;
      }
      final resolved = baseUri != null
          ? baseUri.resolve(href).toString()
          : href;
      if (!seen.add(resolved)) continue;
      chapters.add(ChapterRef(title: title, url: resolved));
    }
    return chapters;
  }

  /// Fetches the full chapter TOC across paginated index pages (`index_1.html`,
  /// `index_2.html`, ...) when present on d8zw/fsshu/xbiquge.info.
  static Future<List<ChapterRef>> fetchFullToc(
    String bookUrl, {
    Dio? dio,
    int maxPages = 40,
  }) async {
    final client = dio ??
        createDioWithLogging(
          options: BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 18),
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
            },
          ),
        );
    final firstResp = await client.get<String>(
      bookUrl,
      options: Options(validateStatus: (_) => true),
    );
    if (firstResp.statusCode != 200 || firstResp.data == null) return const [];
    final firstHtml = firstResp.data!;
    final baseUri = Uri.tryParse(bookUrl);

    // On quanben.io, book page `/n/<slug>/` links to `/n/<slug>/list.html`,
    // which holds the first/last chapters plus a `list.jsonp` call for the middle.
    if (baseUri != null &&
        firstHtml.contains('list.html') &&
        !firstHtml.contains('index_1.html')) {
      final cleanBase = bookUrl.replaceAll(RegExp(r'/+$'), '');
      final listUrl = bookUrl.endsWith('list.html')
          ? bookUrl
          : '$cleanBase/list.html';
      final listResp = await client.get<String>(
        listUrl,
        options: Options(validateStatus: (_) => true),
      );
      if (listResp.statusCode == 200 && listResp.data != null) {
        final quanbenChapters = await _parseQuanbenToc(
          listResp.data!,
          listUrl,
          client,
        );
        if (quanbenChapters.isNotEmpty) return quanbenChapters;
      }
    }

    // Check if the site uses `index_1.html` / `index_2.html` TOC pagination.
    final indexMatches = RegExp(
      r'href="([^"]*index_(\d+)\.html)"',
      caseSensitive: false,
    ).allMatches(firstHtml).toList();
    if (indexMatches.isEmpty || baseUri == null) {
      return parseTocFromHtml(firstHtml, bookUrl);
    }

    final seenUrls = <String>{};
    final allChapters = <ChapterRef>[];
    final cleanBase = bookUrl.replaceAll(RegExp(r'/+$'), '');
    for (var page = 1; page <= maxPages; page++) {
      final pageUrl = '$cleanBase/index_$page.html';
      final resp = await client.get<String>(
        pageUrl,
        options: Options(validateStatus: (_) => true),
      );
      if (resp.statusCode != 200 || resp.data == null) break;
      final pageHtml = resp.data!;
      final doc = html_parser.parse(pageHtml);
      // index_N.html often has a top "最新12章节" block and a second full list
      // (or single list). Skip the top 12 if more than 12 links exist on page 1.
      final listItems = doc.querySelectorAll('.book_list li a');
      var addedOnPage = 0;
      final startIdx = (page == 1 && listItems.length > 20) ? 12 : 0;
      for (var i = startIdx; i < listItems.length; i++) {
        final a = listItems[i];
        final href = a.attributes['href']?.trim() ?? '';
        final title = a.text.trim();
        if (href.isEmpty ||
            title.isEmpty ||
            !href.endsWith('.html') ||
            RegExp(r'index_\d+\.html$', caseSensitive: false).hasMatch(href)) {
          continue;
        }
        final resolved = baseUri.resolve(href).toString();
        if (seenUrls.add(resolved)) {
          allChapters.add(ChapterRef(title: title, url: resolved));
          addedOnPage++;
        }
      }
      if (addedOnPage == 0) break;
      final hasNext = pageHtml.contains('index_${page + 1}.html');
      if (!hasNext) break;
    }

    return allChapters.isNotEmpty
        ? allChapters
        : parseTocFromHtml(firstHtml, bookUrl);
  }

  static String _quanbenBase64(String input) {
    const chars =
        'PXhw7UT1B0a9kQDKZsjIASmOezxYG4CHo5Jyfg2b8FLpEvRr3WtVnlqMidu6cN';
    final buf = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      final idx = chars.indexOf(ch);
      final code = idx == -1 ? ch : chars[(idx + 3) % 62];
      buf
        ..write(chars[i % 62])
        ..write(code)
        ..write(chars[(i + 7) % 62]);
    }
    return buf.toString();
  }

  static Future<List<ChapterRef>> _parseQuanbenToc(
    String listHtml,
    String listUrl,
    Dio client,
  ) async {
    final baseUri = Uri.tryParse(listUrl);
    if (baseUri == null) return const [];
    final origin = '${baseUri.scheme}://${baseUri.authority}';
    final seen = <String>{};
    final out = <ChapterRef>[];

    void addFromHtml(String fragment) {
      final doc = html_parser.parse(fragment);
      for (final a in doc.querySelectorAll('ul.list3 li a')) {
        final href = a.attributes['href']?.trim() ?? '';
        final title = a.text.trim();
        if (href.isEmpty || title.isEmpty || !href.endsWith('.html')) continue;
        final resolved = baseUri.resolve(href).toString();
        if (seen.add(resolved)) {
          out.add(ChapterRef(title: title, url: resolved));
        }
      }
    }

    final detailIdx = listHtml.indexOf('id="detail"');
    if (detailIdx > 0) {
      addFromHtml(listHtml.substring(0, detailIdx));
    } else {
      addFromHtml(listHtml);
      return out;
    }

    // Expand middle chapters via list.jsonp if present.
    final cbMatch = RegExp(r"var\s+callback\s*=\s*'([^']+)'").firstMatch(listHtml);
    final idMatch = RegExp(r"load_more\('(\d+)'\)").firstMatch(listHtml);
    if (cbMatch != null && idMatch != null) {
      final cb = cbMatch.group(1)!;
      final bookId = idMatch.group(1)!;
      final b = _quanbenBase64(cb);
      final jsonpUrl =
          '$origin/index.php?c=book&a=list.jsonp&callback=$cb&book_id=$bookId&b=$b';
      try {
        final resp = await client.get<String>(
          jsonpUrl,
          options: Options(
            headers: {'Referer': listUrl},
            validateStatus: (_) => true,
          ),
        );
        if (resp.statusCode == 200 && resp.data != null) {
          final raw = resp.data!.trim();
          final start = raw.indexOf('{');
          final end = raw.lastIndexOf('}');
          if (start >= 0 && end > start) {
            final parsed = jsonDecode(raw.substring(start, end + 1));
            if (parsed is Map && parsed['content'] is String) {
              addFromHtml(parsed['content'] as String);
            }
          }
        }
      } catch (_) {}
    }

    addFromHtml(listHtml.substring(detailIdx));
    return out;
  }

  /// Fetches and extracts clean plain text from a single web-novel chapter URL,
  /// automatically stitching intra-chapter sub-pages (`_2.html`, `_3.html`...).
  static Future<String> fetchChapterText(String chapterUrl, {Dio? dio}) async {
    final client = dio ??
        createDioWithLogging(
          options: BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 15),
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36',
            },
          ),
        );
    final baseStem = chapterUrl.replaceFirst(RegExp(r'\.html$'), '');
    final parts = <String>[];
    String? nextUrl = chapterUrl;
    final visited = <String>{};

    for (var subPage = 1; subPage <= 8 && nextUrl != null; subPage++) {
      if (!visited.add(nextUrl)) break;
      final resp = await client.get<String>(
        nextUrl,
        options: Options(validateStatus: (_) => true),
      );
      if (resp.statusCode != 200 || resp.data == null) {
        if (subPage == 1) throw Exception('HTTP ${resp.statusCode}');
        break;
      }
      final html = resp.data!;
      final doc = html_parser.parse(html);
      final container = doc.querySelector(
        'article.font_max, #txt, div.con, #content, #booktxt, #chaptercontent, .content, .read-content',
      );
      if (container == null) {
        if (subPage == 1) throw Exception('未匹配到章节正文容器');
        break;
      }
      for (final garbage
          in container.querySelectorAll('script, style, ins, .ad')) {
        garbage.remove();
      }
      final paragraphs = container.querySelectorAll('p');
      final rawText = paragraphs.isNotEmpty
          ? paragraphs
              .map((p) => p.text.trim())
              .where((s) => s.isNotEmpty)
              .join('\n')
          : container.text
              .replaceAll('\u00a0', ' ')
              .split('\n')
              .map((l) => l.trim())
              .where((l) => l.isNotEmpty)
              .join('\n');
      final cleaned = rawText
          .replaceAll('\u2003', ' ')
          .replaceAll('\u3000', ' ')
          .replaceFirst(RegExp(r'^第\(\d+/\d+\)页\s*'), '')
          .replaceFirst(RegExp(r'^一秒记住【顶点小说】[^\n]*\n?'), '')
          .replaceAll(
            RegExp(
              r'本小章还未完，请点击下一页继续阅读后面精彩内容！|小主，这个章节后面还有哦，请点击下一页继续阅读，后面更精彩！|这章没有结束，请点击下一页继续阅读！|喜欢.+?请大家收藏：.+?书海阁小说网更新速度全网最快。|\(本章完\)',
            ),
            '',
          )
          .trim();
      if (cleaned.isNotEmpty) parts.add(cleaned);

      final expectedNext = '${baseStem}_${subPage + 1}.html';
      final expectedRel = Uri.tryParse(expectedNext)?.path ?? '';
      if (expectedRel.isNotEmpty && html.contains(expectedRel)) {
        nextUrl = expectedNext;
      } else {
        nextUrl = null;
      }
    }

    return parts.join('\n');
  }
}
