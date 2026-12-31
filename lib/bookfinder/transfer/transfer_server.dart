import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'transfer_conversion.dart';

const transferTypes = [
  'epub',
  'pdf',
  'mobi',
  'txt',
  'azw3',
  'azw',
  'fb2',
  'djvu',
  'cbz',
  'cbr'
];
const maxBookBytes = 512 * 1024 * 1024;

// RFC 1918 and shared address space used by mesh VPNs.
bool isTransferAddress(InternetAddress? address) {
  if (address == null || address.type != InternetAddressType.IPv4) return false;
  final b = address.rawAddress;
  return address.isLoopback ||
      b[0] == 10 ||
      (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
      (b[0] == 192 && b[1] == 168) ||
      (b[0] == 100 && b[1] >= 64 && b[1] <= 127);
}

bool validBookName(String name) {
  final dot = name.lastIndexOf('.');
  return dot > 0 &&
      !name.startsWith('.') &&
      name.trim() == name &&
      !RegExp(r'[/\\:\x00-\x1f\x7f]').hasMatch(name) &&
      transferTypes.contains(name.substring(dot + 1).toLowerCase());
}

class TransferBook {
  TransferBook(this.name, this.ref, this.time, this.size, {String? title})
      : title = title?.trim().isNotEmpty == true
            ? title!
            : name.substring(0, name.lastIndexOf('.'));
  final String name, ref, title;
  final int time, size;
}

class TransferClient {
  const TransferClient({
    this.rejected = false,
    required this.deviceLabel,
    required this.remoteIp,
    required this.lastSeen,
  });

  final String deviceLabel;
  final bool rejected;
  final String remoteIp;
  final DateTime lastSeen;
}

/// Parses a browser User-Agent header into a concise label like `Chrome (macOS)`.
String parseTransferClientLabel(String? userAgent) {
  final ua = userAgent ?? '';
  if (ua.toLowerCase().contains('kobo')) return 'Kobo';
  if (ua.toLowerCase().contains('kindle')) return 'Kindle';
  String browser = 'Browser';
  if (ua.contains('Edg/') || ua.contains('Edge/')) {
    browser = 'Edge';
  } else if (ua.contains('OPR/') || ua.contains('Opera')) {
    browser = 'Opera';
  } else if (ua.contains('Firefox/') || ua.contains('FxiOS/')) {
    browser = 'Firefox';
  } else if (ua.contains('Chrome/') || ua.contains('CriOS/')) {
    browser = 'Chrome';
  } else if (ua.contains('Safari/')) {
    browser = 'Safari';
  }

  String os = '';
  if (ua.contains('iPhone') || ua.contains('iPad') || ua.contains('iPod')) {
    os = 'iOS';
  } else if (ua.contains('Android')) {
    os = 'Android';
  } else if (ua.contains('Macintosh') || ua.contains('Mac OS X')) {
    os = 'macOS';
  } else if (ua.contains('Windows')) {
    os = 'Windows';
  } else if (ua.contains('Linux')) {
    os = 'Linux';
  }

  return os.isNotEmpty ? '$browser ($os)' : browser;
}

class TransferServer {
  TransferServer({
    required this.html,
    required this.scan,
    required this.read,
    required this.save,
    this.onClientSeen,
  });
  final String html;
  final Future<List<TransferBook>> Function() scan;
  final Stream<List<int>> Function(TransferBook) read;
  final Future<void> Function(String, Stream<List<int>>) save;
  final void Function(TransferClient)? onClientSeen;
  final _random = Random.secure();
  String _token() => base64Url
      .encode(List.generate(24, (_) => _random.nextInt(256)))
      .replaceAll('=', '');
  final _books = <String, TransferBook>{};
  final _conversions = <String, TransferConversion>{};
  final _ids = <String, String>{};
  late HttpServer _server;
  late String address;
  List<String> addresses = const [];
  Set<String> _allowedHosts = const {};
  bool _busy = false;
  bool _closed = false;
  Future<void>? _operation;

  int get port => _server.port;

  Future<void> start(
    InternetAddress ip, {
    int port = 8088,
    List<String>? advertisedIps,
  }) async {
    try {
      _server = await HttpServer.bind(ip, port);
    } on SocketException {
      if (port != 8088) rethrow;
      _server = await HttpServer.bind(ip, 0);
    }
    final ips = (advertisedIps != null && advertisedIps.isNotEmpty)
        ? advertisedIps
        : [ip.address];
    addresses = [for (final host in ips) 'http://$host:${_server.port}'];
    _allowedHosts = {for (final host in ips) '$host:${_server.port}'};
    address = addresses.first;
    _server.idleTimeout = const Duration(seconds: 30);
    _server.listen(_handle, onError: (Object _) {});
  }

  Future<void> stop() async {
    _closed = true;
    await _server.close(force: true);
    await _operation;
    await Future.wait(_conversions.values.map((job) => job.dispose()));
    _conversions.clear();
    _books.clear();
  }

  String _readerPage(int requested, {required bool kindle}) {
    const perPage = 20;
    final pages = max(1, (_books.length / perPage).ceil());
    final page = requested.clamp(1, pages);
    const escape = HtmlEscape();
    final out = StringBuffer('''<!doctype html><html lang="zh-CN"><head>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BookFinder</title><style>body{margin:12px;font:${kindle ? 34 : 18}px sans-serif;color:black;background:white}
a{color:black;padding:.56em 0;display:inline-block}li{border-top:1px solid black;word-wrap:break-word}
li a{display:block}ol{padding-left:1.8em}</style></head><body>
<b>BookFinder · 下载</b>　<a href="/lite">刷新</a>　<a href="/full">完整版</a>
<p>共 ${_books.length} 本 · 第 $page / $pages 页</p>''');
    if (_books.isEmpty) out.write('<p>书库暂无电子书</p>');
    out.write('<ol start="${(page - 1) * perPage + 1}">');
    for (final e in _books.entries.skip((page - 1) * perPage).take(perPage)) {
      final b = e.value;
      final ext = b.name.split('.').last.toUpperCase();
      final title = escape.convert(b.title);
      if (kindle && ext == 'EPUB') {
        final job = _conversions[e.key];
        if (job != null && job.progress >= 0) {
          final ready = job.result != null;
          final href = ready
              ? '/mobi/${e.key}/${Uri.encodeComponent(job.name)}'
              : '/convert/${e.key}';
          final action = ready ? '下载 MOBI' : '转换中 ${min(99, job.progress)}%';
          out.write('<li><a href="$href">$title · $action</a></li>');
          continue;
        }
        out.write('<li><form method="post" action="/convert/${e.key}">'
            '<button style="font:inherit;color:black;background:white;border:0;text-align:left;padding:.55em 0;text-decoration:underline">'
            '$title · EPUB 转 MOBI</button></form></li>');
      } else {
        out.write('<li><a href="/book/${e.key}/${Uri.encodeComponent(b.name)}">'
            '$title · $ext</a></li>');
      }
    }
    out.write('</ol>');
    if (page > 1) out.write('<a href="/lite?page=${page - 1}">上一页</a>　');
    if (page < pages) out.write('<a href="/lite?page=${page + 1}">下一页</a>');
    return '$out</body></html>';
  }

  String _progressPage(String id, TransferConversion job, bool kindle) {
    final running = job.progress >= 0 && job.result == null;
    final url = '/convert/$id';
    final refresh =
        running ? '<meta http-equiv="refresh" content="3;url=$url">' : '';
    final message = running
        ? '正在转换 · ${min(99, job.progress)}%<br><a href="$url">刷新进度</a>'
        : job.result != null
            ? '<a href="/mobi/$id/${Uri.encodeComponent(job.name)}">下载 MOBI 双格式</a>'
            : '转换失败，请检查 EPUB 文件是否完整、未加密且大小适合。';
    return '''<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">$refresh
<title>BookFinder · 转换</title></head>
<body style="font:${kindle ? 34 : 18}px/1.6 sans-serif;max-width:40em;margin:1em auto;padding:0 1em;word-wrap:break-word">
<b>${const HtmlEscape().convert(job.name)}</b><p>$message</p>
<p>请保持设备端传书服务开启。停止传书后，转换文件会自动删除。</p>
<a href="/">返回书单</a></body></html>''';
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    void status(int code) {
      res.statusCode = code;
    }

    res.headers.set('Cache-Control', 'no-store');
    res.headers.set('X-Content-Type-Options', 'nosniff');
    res.headers.set('Content-Security-Policy',
        "default-src 'self'; img-src 'self' data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'");
    try {
      final host = req.headers.value('host');
      final origin = req.headers.value('origin');
      final path = req.uri.path;
      final expectedOrigin = host != null ? 'http://$host' : null;
      final peer = req.connectionInfo;
      if (_closed || !isTransferAddress(peer?.remoteAddress)) {
        return status(403);
      }
      final rejected = host == null ||
          !_allowedHosts.contains(host) ||
          (origin != null && origin != expectedOrigin) ||
          (req.method == 'POST' &&
              origin != expectedOrigin &&
              !(path.startsWith('/convert/') &&
                  origin == null &&
                  req.headers
                          .value('referer')
                          ?.startsWith('$expectedOrigin/') ==
                      true));
      final label = parseTransferClientLabel(req.headers.value('user-agent'));
      final reader = path == '/lite' ||
          (path == '/' && (label == 'Kobo' || label == 'Kindle'));
      if (path == '/' ||
          path == '/lite' ||
          path == '/full' ||
          path == '/books' ||
          path.startsWith('/book/') ||
          path == '/upload') {
        final remoteIp = req.connectionInfo?.remoteAddress.address ?? '';
        if (remoteIp.isNotEmpty) {
          onClientSeen?.call(TransferClient(
            deviceLabel: label,
            rejected: rejected,
            remoteIp: remoteIp,
            lastSeen: DateTime.now(),
          ));
        }
      }
      if (rejected) return status(403);
      final browsing = req.method == 'GET' || req.method == 'HEAD';
      void sendPage(String page) {
        final bytes = utf8.encode(page);
        res.headers.contentType = ContentType.html;
        res.contentLength = bytes.length;
        if (req.method != 'HEAD') res.add(bytes);
      }

      if (!reader && (path == '/' || path == '/full') && browsing) {
        sendPage(html);
        return;
      }
      if (path == '/ping' && req.method == 'GET') {
        return status(204);
      }
      final segments = req.uri.pathSegments;
      if (segments.length == 2 && segments.first == 'convert' && browsing) {
        final job = _conversions[segments.last];
        if (job == null) return status(404);
        sendPage(_progressPage(segments.last, job, label == 'Kindle'));
        return;
      }
      if (_busy) return status(503);
      _busy = true;
      final done = Completer<void>();
      _operation = done.future;
      try {
        if (segments.length == 2 &&
            segments.first == 'convert' &&
            req.method == 'POST') {
          final id = segments.last;
          final b = _books[id];
          if (b == null) return status(404);
          if (!b.name.toLowerCase().endsWith('.epub')) return status(415);
          if (b.size > 128 * 1024 * 1024) {
            return sendPage('<p>EPUB 超过 128 MB，无法转换。</p><a href="/">返回</a>');
          }
          if (_conversions[id]?.progress == -1) {
            await _conversions.remove(id)!.dispose();
            if (_closed) return status(503);
          }
          if (!_conversions.containsKey(id)) {
            if (_conversions.values
                .any((j) => j.progress >= 0 && j.result == null)) {
              return sendPage('<p>另一本书正在转换，请稍后重试。</p><a href="/">返回</a>');
            }
            final job = TransferConversion(
                '${b.name.substring(0, b.name.length - 5)}.mobi');
            _conversions[id] = job;
            job.start(read(b), b.size, b.title);
          }
          res.headers.set('Location', '/convert/$id');
          return status(303);
        } else if (segments.length == 3 &&
            segments.first == 'mobi' &&
            browsing) {
          final job = _conversions[segments[1]];
          final file = job?.result;
          if (file == null || segments.last != job!.name) return status(404);
          final encoded = Uri.encodeComponent(job.name).replaceAll("'", '%27');
          res.headers.set('Content-Type', 'application/x-mobipocket-ebook');
          res.headers.set('Content-Disposition',
              "attachment; filename=\"$encoded\"; filename*=UTF-8''$encoded");
          res.contentLength = await file.length();
          if (req.method == 'GET') await res.addStream(file.openRead());
        } else if ((reader && browsing) ||
            (path == '/books' && req.method == 'GET')) {
          final items = await scan();
          items.sort((a, b) => a.time != b.time
              ? b.time.compareTo(a.time)
              : a.name.compareTo(b.name));
          _books.clear();
          for (final b in items) {
            if (validBookName(b.name)) {
              _books[_ids.putIfAbsent(b.ref, _token)] = b;
            }
          }
          if (reader) {
            sendPage(_readerPage(
                int.tryParse(req.uri.queryParameters['page'] ?? '') ?? 1,
                kindle: label == 'Kindle'));
            return;
          }
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode({
            'types': transferTypes,
            'books': [
              for (final e in _books.entries)
                {
                  'id': e.key,
                  'name': e.value.name,
                  'title': e.value.title,
                  'time': e.value.time,
                  'size': e.value.size
                }
            ]
          }));
        } else if (path.startsWith('/book/') && browsing) {
          if (_conversions.values
              .any((j) => j.progress >= 0 && j.progress < 10)) {
            return status(503);
          }
          final parts = req.uri.pathSegments;
          if (parts.length < 2 || parts.length > 3) return status(404);
          final b = _books[parts[1]];
          if (b == null) return status(404);
          if (parts.length == 3 && parts.last != b.name) return status(404);
          final ext = b.name.split('.').last.toLowerCase();
          const types = {
            'epub': 'application/epub+zip',
            'pdf': 'application/pdf',
            'txt': 'text/plain',
            'mobi': 'application/x-mobipocket-ebook',
            'azw': 'application/vnd.amazon.ebook',
            'azw3': 'application/vnd.amazon.ebook',
            'fb2': 'application/x-fictionbook+xml',
            'djvu': 'image/vnd.djvu',
            'cbz': 'application/vnd.comicbook+zip',
            'cbr': 'application/vnd.comicbook-rar',
          };
          res.headers
              .set('Content-Type', types[ext] ?? 'application/octet-stream');
          final encoded = Uri.encodeComponent(b.name).replaceAll("'", '%27');
          res.headers.set('Content-Disposition',
              "attachment; filename=\"$encoded\"; filename*=UTF-8''$encoded");
          if (b.size > 0) res.contentLength = b.size;
          if (req.method == 'GET') await res.addStream(read(b));
        } else if (path == '/upload' && req.method == 'POST') {
          final name = req.uri.queryParameters['name'] ?? '';
          if (!validBookName(name) || utf8.encode(name).length > 255) {
            return status(415);
          }
          if (req.contentLength <= 0 || req.contentLength > maxBookBytes) {
            return status(413);
          }
          if ((await scan())
              .any((b) => b.name.toLowerCase() == name.toLowerCase())) {
            return status(409);
          }
          await save(name, _checked(req));
          status(201);
        } else {
          status(404);
        }
      } finally {
        _busy = false;
        done.complete();
      }
    } catch (_) {
      try {
        status(500);
      } catch (_) {}
    } finally {
      try {
        await res.close();
      } catch (_) {}
    }
  }

  Stream<List<int>> _checked(HttpRequest req) async* {
    var n = 0;
    await for (final chunk in req.timeout(const Duration(seconds: 30))) {
      n += chunk.length;
      if (_closed || n > req.contentLength) {
        throw const HttpException('Aborted');
      }
      yield chunk;
    }
    if (_closed || n != req.contentLength) {
      throw const HttpException('Incomplete');
    }
  }
}
