import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const _none = 0xffffffff;
Uint8List _u32(int n) => (ByteData(4)..setUint32(0, n)).buffer.asUint8List();
Uint8List _u16(int n) => (ByteData(2)..setUint16(0, n)).buffer.asUint8List();
List<int> _v(int n) {
  final bytes = [128 | (n & 127)];
  while ((n >>= 7) > 0) {
    bytes.add(n & 127);
  }
  return bytes.reversed.toList();
}

class _Index {
  _Index(this.tags);
  final List<int> tags;
  final entries = <Uint8List>[];
  final strings = BytesBuilder(copy: false);
  String last = '';
  int string(String value) {
    final pos = strings.length;
    final raw = utf8.encode(value);
    strings.add(_v(raw.length));
    strings.add(raw);
    return pos;
  }

  void add(String label, int mask, List<int> values) {
    last = label;
    entries.add(Uint8List.fromList([
      label.length,
      ...label.codeUnits,
      mask,
      for (final n in values) ..._v(n)
    ]));
  }

  // Each INDX data record has a 16-bit offset table. Bound the EPUB spine
  // before building to keep each table within one record.
  List<Uint8List> records() {
    Uint8List pack(bool root, List<List<int>> rows) {
      final h = ByteData(192)
        ..setUint32(0, 0x494e4458)
        ..setUint32(4, 192)
        ..setUint32(12, root ? 0 : 1)
        ..setUint32(16, root ? 2 : 0)
        ..setUint32(24, rows.length)
        ..setUint32(28, 65001)
        ..setUint32(32, _none)
        ..setUint32(36, root ? entries.length : 0)
        ..setUint32(52, root && strings.length > 0 ? 1 : 0)
        ..setUint32(180, root ? 192 : 0);
      final b = BytesBuilder(copy: false)..add(h.buffer.asUint8List());
      if (root) {
        b.add('TAGX'.codeUnits);
        b.add(_u32(16 + tags.length * 4));
        b.add(_u32(1));
        for (final tag in tags) {
          b.add(_u32(tag));
        }
        b.add(_u32(1));
      }
      final offsets = BytesBuilder();
      for (final row in rows) {
        if (b.length >= 65536) throw const FormatException('Index too large');
        offsets.add(_u16(b.length));
        b.add(row);
      }
      while (b.length % 4 != 0) {
        b.addByte(0);
      }
      h.setUint32(20, b.length);
      b.add('IDXT'.codeUnits);
      b.add(offsets.takeBytes());
      while (b.length % 4 != 0) {
        b.addByte(0);
      }
      return b.takeBytes();
    }

    return [
      pack(true, [
        [last.length, ...last.codeUnits, ..._u16(entries.length)]
      ]),
      pack(false, entries),
      if (strings.length > 0) strings.takeBytes()
    ];
  }
}

class MobiWriter {
  MobiWriter(this.dir, this.title, this.author, this.language);
  final Directory dir;
  final String title, author, language;
  final _id = Random.secure().nextInt(0x7fffffff);
  final _frag = _Index([0x02010100, 0x03010200, 0x04010400, 0x06020800]);
  final _skel = _Index([0x01010300, 0x06020c00]);
  final _toc =
      _Index([0x01010100, 0x02010200, 0x03010400, 0x04010800, 0x06028000]);
  late final _old = File('${dir.path}/old').openSync(mode: FileMode.write);
  late final _new = File('${dir.path}/new').openSync(mode: FileMode.write);
  void close() {
    _old.closeSync();
    _new.closeSync();
  }

  void chapter(String label, String legacy, String modern) {
    final i = _skel.entries.length;
    if (i == 0) {
      _old.writeStringSync('<html><body>');
    } else {
      _old.writeStringSync('<mbp:pagebreak/>');
    }
    _old.writeStringSync(legacy);
    final aid = i.toRadixString(32).toUpperCase();
    final prefix =
        '<html xmlns="http://www.w3.org/1999/xhtml"><head><title></title></head><body aid="$aid">';
    const suffix = '</body></html>';
    final pos = _new.positionSync();
    final size = prefix.length + suffix.length;
    final body = utf8.encode(modern);
    _new.writeStringSync(prefix + suffix);
    _new.writeFromSync(body);
    _skel.add('SKEL${i.toString().padLeft(10, '0')}', 5, [1, pos, size]);
    _frag.add((pos + prefix.length).toString().padLeft(10, '0'), 15,
        [_frag.string("P-//*[@aid='$aid']"), i, i, 0, body.length]);
    final name = String.fromCharCodes(label.runes.take(16));
    _toc.add(i.toRadixString(16).padLeft(4, '0'), 143,
        [pos, size + body.length, _toc.string(name), 0, i, 0]);
  }

  Uint8List _header(int length, int count, int images,
      {int? boundary, int? frag, int? skel, int? toc, int? fdst, int? cover}) {
    final k8 = boundary == null;
    final h = ByteData(k8 ? 264 : 248);
    final name = utf8.encode(title);
    final fields = <int, List<int>>{
      if (author.isNotEmpty) 100: utf8.encode(author),
      503: name,
      524: utf8.encode(language),
      501: 'EBOK'.codeUnits,
      125: _u32(images),
      if (cover != null) 201: _u32(cover),
      if (boundary != null) 121: _u32(boundary),
    };
    final ex = BytesBuilder()..add('EXTH'.codeUnits);
    final len = 12 + fields.values.fold<int>(0, (n, b) => n + 8 + b.length);
    ex.add(_u32(len));
    ex.add(_u32(fields.length));
    fields.forEach((key, b) {
      ex.add(_u32(key));
      ex.add(_u32(b.length + 8));
      ex.add(b);
    });
    while (ex.length % 4 != 0) {
      ex.addByte(0);
    }
    h
      ..setUint16(0, 1)
      ..setUint32(4, length)
      ..setUint16(8, count)
      ..setUint16(10, 4096)
      ..setUint32(16, 0x4d4f4249)
      ..setUint32(20, h.lengthInBytes - 16)
      ..setUint32(24, 2)
      ..setUint32(28, 65001)
      ..setUint32(32, _id)
      ..setUint32(36, k8 ? 8 : 6);
    for (int off = 40; off < 80; off += 4) {
      h.setUint32(off, _none);
    }
    h
      ..setUint32(80, count + 1)
      ..setUint32(84, h.lengthInBytes + ex.length)
      ..setUint32(88, name.length)
      ..setUint32(92, language.startsWith('zh') ? 0x804 : 0x409)
      ..setUint32(104, k8 ? 8 : 6)
      ..setUint32(108, k8 ? fdst! : count + 1)
      ..setUint32(128, k8 ? 0x50 : 0x1850)
      ..setUint32(168, _none)
      ..setUint32(192, k8 ? fdst! : (1 << 16) | (count + images))
      ..setUint32(196, 1)
      ..setUint32(200, _none)
      ..setUint32(208, _none)
      ..setUint32(224, _none)
      ..setUint32(244, toc ?? _none);
    if (k8) {
      h
        ..setUint32(248, frag!)
        ..setUint32(252, skel!)
        ..setUint32(256, _none)
        ..setUint32(260, _none);
    }
    return (BytesBuilder()
          ..add(h.buffer.asUint8List())
          ..add(ex.takeBytes())
          ..add(name)
          ..add(Uint8List(8192)))
        .takeBytes();
  }

  void finish(
      File output, List<String> images, Uint8List Function(String) image,
      {int? cover}) {
    if (_skel.entries.isEmpty) throw const FormatException('Empty spine');
    _old.writeStringSync('</body></html>');
    final oldLen = _old.positionSync(), newLen = _new.positionSync();
    final oldCount = (oldLen + 4095) ~/ 4096,
        newCount = (newLen + 4095) ~/ 4096;
    final frag = _frag.records(), skel = _skel.records(), toc = _toc.records();
    // EXTH 121 points to the KF8 header immediately after BOUNDARY.
    final boundary = oldCount + images.length + 2;
    final fragAt = newCount + 1,
        skelAt = fragAt + frag.length,
        tocAt = skelAt + skel.length,
        fdstAt = tocAt + toc.length;
    final count = boundary + fdstAt + 2;
    if (count > 65535) throw const FormatException('Book too large');
    final pdb = ByteData(80 + count * 8)
      ..setUint16(76, count)
      ..setUint32(68, count * 2 + 1);
    final table = pdb.buffer.asUint8List();
    table.setAll(0, 'BookFinder_$_id'.codeUnits);
    table.setAll(60, 'BOOKMOBI'.codeUnits);
    final file = output.openSync(mode: FileMode.write);
    int i = 0;
    void record(List<int> bytes) {
      pdb.setUint32(78 + i * 8, file.positionSync());
      pdb.setUint32(82 + i * 8, i * 2);
      i++;
      file.writeFromSync(bytes);
    }

    void text(String part) {
      final input = File('${dir.path}/$part').openSync();
      try {
        while (true) {
          final bytes = input.readSync(4096);
          if (bytes.isEmpty) break;
          record(bytes);
        }
      } finally {
        input.closeSync();
      }
    }

    try {
      file.writeFromSync(table);
      record(_header(oldLen, oldCount, images.length,
          boundary: boundary, cover: cover));
      text('old');
      for (final key in images) {
        record(image(key));
      }
      record('BOUNDARY'.codeUnits);
      record(_header(newLen, newCount, images.length,
          frag: fragAt, skel: skelAt, toc: tocAt, fdst: fdstAt, cover: cover));
      text('new');
      for (final r in [...frag, ...skel, ...toc]) {
        record(r);
      }
      record([
        ...'FDST'.codeUnits,
        ..._u32(12),
        ..._u32(1),
        ..._u32(0),
        ..._u32(newLen)
      ]);
      record([0xe9, 0x8e, 0x0d, 0x0a]);
      if (i != count) throw StateError('Record count mismatch');
      file.setPositionSync(0);
      file.writeFromSync(table);
    } finally {
      file.closeSync();
    }
  }
}
