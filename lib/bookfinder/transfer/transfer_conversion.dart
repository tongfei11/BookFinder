import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'epub_conversion.dart';

void _worker((String, String, SendPort) args) {
  try {
    convertEpub(Directory(args.$1), args.$2, args.$3);
    args.$3.send(100);
  } catch (_) {
    args.$3.send(-1);
  }
}

/// One active conversion per server. The worker never receives an open SAF
/// stream or a Flutter channel, only a private directory and fallback title.
class TransferConversion {
  TransferConversion(this.name);
  final String name;
  Directory? _dir;
  Isolate? _isolate;
  bool _cancelled = false;
  int progress = 0;
  File? result;
  late final Future<void> _finished;
  void start(Stream<List<int>> source, int size, String title) {
    _finished = _run(source, size, title);
  }

  Future<void> _run(Stream<List<int>> source, int size, String title) async {
    try {
      final dir =
          _dir = await Directory.systemTemp.createTemp('bookfinder-mobi-');
      final input = File('${dir.path}/source.epub');
      final file = await input.open(mode: FileMode.write);
      try {
        var received = 0;
        await for (final bytes in source) {
          received += bytes.length;
          if (_cancelled || received > 128 * 1024 * 1024) {
            throw const FormatException();
          }
          await file.writeFrom(bytes);
          if (size > 0) progress = (received * 9 ~/ size).clamp(0, 9);
        }
      } finally {
        await file.close();
      }
      if (_cancelled) return;
      progress = 10;
      final events = ReceivePort();
      try {
        _isolate = await Isolate.spawn(
            _worker, (dir.path, title, events.sendPort),
            onExit: events.sendPort,
            onError: events.sendPort,
            errorsAreFatal: true);
        if (_cancelled) _isolate?.kill(priority: Isolate.immediate);
        await for (final value in events) {
          if (value == null) break;
          if (value is int) progress = value;
        }
      } finally {
        events.close();
        _isolate = null;
      }
      if (progress != 100 || _cancelled) throw const FormatException();
      final output = File('${dir.path}/book.mobi');
      for (final part in ['source.epub', 'old', 'new']) {
        await File('${dir.path}/$part').delete();
      }
      result = output;
    } catch (_) {
      progress = -1;
      await _cleanup();
    }
  }

  Future<void> _cleanup() async {
    final dir = _dir;
    if (dir != null && await dir.exists()) {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {/* retry on stop */}
    }
  }

  Future<void> dispose() async {
    _cancelled = true;
    _isolate?.kill(priority: Isolate.immediate);
    await _finished;
    await _cleanup();
  }
}
