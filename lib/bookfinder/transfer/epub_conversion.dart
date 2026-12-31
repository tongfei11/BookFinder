import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart' hide ZLibDecoder;
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import 'mobi_writer.dart';

class _LimitedBytes implements Sink<List<int>> {
  _LimitedBytes(this.limit);
  final int limit;
  final data = BytesBuilder();
  @override
  void add(List<int> bytes) {
    if (data.length + bytes.length > limit) {
      throw const FormatException('Entry too large');
    }
    data.add(bytes);
  }

  @override
  void close() {}
}

String _resolve(String base, String relative) => p.posix.normalize(p.posix.join(
    p.posix.dirname(base), Uri.decodeComponent(relative.split('#').first)));

/// The worker only reads ZIP members by name. No EPUB paths are extracted.
void convertEpub(Directory dir, String fallback, SendPort progress) {
  final input = InputFileStream('${dir.path}/source.epub');
  try {
    final members = {
      for (final h in ZipDirectory.read(input).fileHeaders) h.filename: h
    };
    if (members.length > 16000 ||
        members.containsKey('META-INF/encryption.xml')) {
      throw const FormatException('Unsupported EPUB');
    }
    var budget = 128 * 1024 * 1024;
    Uint8List bytes(String key) {
      final h = members[key]!;
      final size = h.uncompressedSize!;
      final limit =
          RegExp(r'\.(png|gif|jpe?g)$', caseSensitive: false).hasMatch(key)
              ? 12 << 20
              : 3 << 20;
      if (size > limit ||
          (budget -= size) < 0 ||
          h.compressedSize! > limit + 65536 ||
          h.generalPurposeBitFlag & 1 != 0) {
        throw const FormatException('Unsupported member');
      }
      final raw = h.file!.rawContent!.toUint8List();
      final sink = _LimitedBytes(size);
      if (h.compressionMethod == 8) {
        ZLibDecoder(raw: true).startChunkedConversion(sink)
          ..add(raw)
          ..close();
      } else if (h.compressionMethod == 0) {
        sink.add(raw);
      } else {
        throw const FormatException('Unknown compression');
      }
      final data = sink.data.takeBytes();
      if (data.length != size || getCrc32(data) != h.crc32) {
        throw const FormatException('Corrupt EPUB');
      }
      return data;
    }

    String read(String path) => utf8.decode(bytes(path));
    final container = XmlDocument.parse(read('META-INF/container.xml'));
    final opf = container
        .findAllElements('rootfile', namespace: '*')
        .first
        .getAttribute('full-path')!;
    final doc = XmlDocument.parse(read(opf));
    Iterable<XmlElement> nodes(String name) =>
        doc.findAllElements(name, namespace: '*');
    String meta(String name, String other) {
      final value = nodes(name).firstOrNull?.innerText.trim() ?? '';
      return value.isEmpty
          ? other
          : String.fromCharCodes(value.runes.take(256));
    }

    final items = {
      for (final node in nodes('item'))
        node.getAttribute('id')!: _resolve(opf, node.getAttribute('href')!)
    };
    final spine =
        nodes('itemref').map((e) => items[e.getAttribute('idref')]!).toList();
    if (spine.isEmpty || spine.length > 1500) {
      throw const FormatException('Unsupported spine');
    }
    final images = <String, int>{};
    int? image(String key) {
      if (!members.containsKey(key) ||
          !RegExp(r'\.(png|jpe?g|gif)$', caseSensitive: false).hasMatch(key)) {
        return null;
      }
      return images.putIfAbsent(key, () => images.length);
    }

    int? cover;
    for (final e in nodes('meta')) {
      if (e.getAttribute('name') == 'cover') {
        cover = image(items[e.getAttribute('content')] ?? '');
      }
    }
    for (final e in nodes('item')) {
      if (e.getAttribute('properties')?.split(' ').contains('cover-image') ==
          true) {
        cover = image(items[e.getAttribute('id')]!);
      }
    }
    final writer = MobiWriter(dir, meta('title', fallback), meta('creator', ''),
        meta('language', 'zh'));
    try {
      var previous = 0;
      for (var i = 0; i < spine.length; i++) {
        final path = spine[i];
        final chapter = html.parse(read(path));
        final body = chapter.body!;
        final label = chapter.querySelector('h1,h2,h3')?.text.trim() ??
            chapter.querySelector('title')?.text.trim() ??
            '';
        final old = StringBuffer(), modern = StringBuffer();
        const allowed = {
          'p',
          'div',
          'span',
          'h1',
          'h2',
          'h3',
          'h4',
          'h5',
          'h6',
          'strong',
          'b',
          'em',
          'i',
          'u',
          's',
          'sup',
          'sub',
          'blockquote',
          'pre',
          'code',
          'ul',
          'ol',
          'li',
          'table',
          'tr',
          'td',
          'th',
          'ruby',
          'rt',
          'rp',
          'small'
        };
        void visit(dom.Node n, int depth) {
          if (depth > 100) throw const FormatException('Nested content');
          if (n is dom.Text) {
            final escaped =
                const HtmlEscape(HtmlEscapeMode.element).convert(n.data);
            old.write(escaped);
            modern.write(escaped);
            return;
          }
          if (n is! dom.Element) return;
          final tag = n.localName!;
          if (const {'script', 'style', 'iframe', 'object', 'noscript'}
              .contains(tag)) {
            return;
          }
          if (tag == 'img' || tag == 'image') {
            final src = n.attributes['src'] ??
                n.attributes['href'] ??
                n.attributes['xlink:href'];
            final id = src == null ? null : image(_resolve(path, src));
            if (id != null) {
              old.write('<img recindex="${id + 1}" />');
              final num =
                  (id + 1).toRadixString(32).toUpperCase().padLeft(4, '0');
              modern.write(
                  '<img src="kindle:embed:$num" style="max-width:100%"/>');
            }
            return;
          }
          if (tag == 'br' || tag == 'hr') {
            old.write('<$tag/>');
            modern.write('<$tag/>');
            return;
          }
          if (allowed.contains(tag)) {
            old.write('<$tag>');
            modern.write('<$tag>');
          }
          for (final child in n.nodes) {
            visit(child, depth + 1);
          }
          if (allowed.contains(tag)) {
            old.write('</$tag>');
            modern.write('</$tag>');
          }
        }

        visit(body, 0);
        writer.chapter(label.isEmpty ? '第 ${i + 1} 节' : label, old.toString(),
            modern.toString());
        final percent = 10 + 70 * (i + 1) ~/ spine.length;
        if (percent != previous) {
          progress.send(percent);
          previous = percent;
        }
      }
      var done = 0;
      writer.finish(File('${dir.path}/book.mobi'), images.keys.toList(),
          (name) {
        final data = bytes(name);
        final percent = 80 + (++done) * 18 ~/ images.length;
        if (percent != previous) {
          progress.send(percent);
          previous = percent;
        }
        return data;
      }, cover: cover);
    } finally {
      writer.close();
    }
  } finally {
    input.closeSync();
  }
}
