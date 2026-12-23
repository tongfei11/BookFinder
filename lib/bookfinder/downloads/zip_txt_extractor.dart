// Dart imports:
import 'dart:convert' show utf8;
import 'dart:io';
import 'dart:typed_data';

/// Zero-dependency pure-Dart extractor that unpacks the primary `.txt` file
/// from a `.zip` novel archive (e.g. `ixdzs8.com` whole-book downloads).
///
/// Defenses against malformed archives and zip bombs:
///  * Bounded archive size ([maxArchiveBytes]) and bounded inflated size
///    ([maxUncompressedBytes]) + max inflation ratio ([maxCompressionRatio]);
///  * Chunked streaming Deflate inflation that aborts immediately once the
///    output ceiling is exceeded (never inflates unboundedly in memory);
///  * Local File Header vs Central Directory consistency checks (filename,
///    compression method, and non-descriptor sizes/CRC);
///  * Exact uncompressed byte length and IEEE 802.3 CRC-32 verification.
class ZipTxtExtractor {
  ZipTxtExtractor._();

  static const int _localHeaderSig = 0x04034b50;
  static const int _centralDirSig = 0x02014b50;
  static const int _eocdSig = 0x06054b50;
  static const int _zip64Sentinel = 0xFFFFFFFF;
  static const int _inflateChunkSize = 64 * 1024;
  static const int _ratioAllowanceFloor = 1024 * 1024; // 1 MiB

  static const int maxArchiveBytes = 100 * 1024 * 1024; // 100 MiB
  static const int defaultMaxUncompressedBytes = 64 * 1024 * 1024; // 64 MiB
  static const int defaultMaxCompressionRatio = 100;

  static final Uint32List _crcTable = _buildCrc32Table();

  /// True when [filePath] begins with the ZIP local file header (`PK\x03\x04`).
  static Future<bool> isZipFile(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return false;
      final raf = await file.open();
      try {
        final header = await raf.read(4);
        if (header.length < 4) return false;
        return header[0] == 0x50 &&
            header[1] == 0x4B &&
            header[2] == 0x03 &&
            header[3] == 0x04;
      } finally {
        await raf.close();
      }
    } catch (_) {
      return false;
    }
  }

  /// Extracts the largest valid `.txt` entry from [zipPath] into [outputPath]
  /// (defaults to replacing [zipPath] with a `.txt` sibling).
  ///
  /// Returns the extracted `.txt` file path on success, or `null` if [zipPath]
  /// is not a valid ZIP archive, fails integrity/zip-bomb checks, or contains
  /// no valid `.txt` entry.
  static Future<String?> extractPrimaryTxt(
    String zipPath, {
    String? outputPath,
    int maxUncompressedBytes = defaultMaxUncompressedBytes,
    int maxCompressionRatio = defaultMaxCompressionRatio,
  }) async {
    final file = File(zipPath);
    if (!await file.exists()) return null;
    final length = await file.length();
    if (length < 22 || length > maxArchiveBytes) return null;

    final bytes = await file.readAsBytes();
    final extracted = extractPrimaryTxtBytes(
      bytes,
      maxUncompressedBytes: maxUncompressedBytes,
      maxCompressionRatio: maxCompressionRatio,
    );
    if (extracted == null) return null;

    final targetPath = outputPath ?? _defaultTxtPath(zipPath);
    final tmpPath = '$targetPath.extract.tmp';
    final tmpFile = File(tmpPath);
    await tmpFile.writeAsBytes(extracted, flush: true);

    if (targetPath == zipPath) {
      await tmpFile.rename(targetPath);
    } else {
      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetPath);
      try {
        await file.delete();
      } catch (_) {
        // Best-effort cleanup of original archive.
      }
    }
    return targetPath;
  }

  /// Pure in-memory extraction of the largest valid `.txt` entry from ZIP [bytes].
  static Uint8List? extractPrimaryTxtBytes(
    Uint8List bytes, {
    int maxUncompressedBytes = defaultMaxUncompressedBytes,
    int maxCompressionRatio = defaultMaxCompressionRatio,
  }) {
    if (bytes.length < 22 || bytes.length > maxArchiveBytes) return null;
    final data = ByteData.sublistView(bytes);

    final eocdOffset = _findEocdOffset(bytes, data);
    if (eocdOffset < 0) return null;

    final totalEntries = data.getUint16(eocdOffset + 10, Endian.little);
    final centralDirSize = data.getUint32(eocdOffset + 12, Endian.little);
    final centralDirOffset = data.getUint32(eocdOffset + 16, Endian.little);
    if (centralDirOffset + centralDirSize > bytes.length) return null;

    _ZipEntryMeta? best;
    var cursor = centralDirOffset;
    for (var i = 0; i < totalEntries && cursor + 46 <= bytes.length; i++) {
      final sig = data.getUint32(cursor, Endian.little);
      if (sig != _centralDirSig) break;

      final flags = data.getUint16(cursor + 8, Endian.little);
      final method = data.getUint16(cursor + 10, Endian.little);
      final crc32 = data.getUint32(cursor + 16, Endian.little);
      final compressedSize = data.getUint32(cursor + 20, Endian.little);
      final uncompressedSize = data.getUint32(cursor + 24, Endian.little);
      final nameLen = data.getUint16(cursor + 28, Endian.little);
      final extraLen = data.getUint16(cursor + 30, Endian.little);
      final commentLen = data.getUint16(cursor + 32, Endian.little);
      final localHeaderOffset = data.getUint32(cursor + 42, Endian.little);

      final nameStart = cursor + 46;
      final nameEnd = nameStart + nameLen;
      if (nameEnd > bytes.length) break;

      final rawName = Uint8List.sublistView(bytes, nameStart, nameEnd);
      final name = _decodeEntryName(rawName);
      cursor = nameEnd + extraLen + commentLen;

      if (!_isSafeTxtEntryName(name)) continue;
      if ((flags & 0x01) != 0) continue; // Encrypted entry unsupported.
      if (method != 0 && method != 8) continue;
      if (compressedSize == _zip64Sentinel ||
          uncompressedSize == _zip64Sentinel) {
        continue;
      }
      if (uncompressedSize > maxUncompressedBytes) continue;
      if (!_withinRatioLimit(
        compressedSize: compressedSize,
        uncompressedSize: uncompressedSize,
        maxCompressionRatio: maxCompressionRatio,
      )) {
        continue;
      }

      final entry = _ZipEntryMeta(
        rawName: rawName,
        method: method,
        crc32: crc32,
        compressedSize: compressedSize,
        uncompressedSize: uncompressedSize,
        localHeaderOffset: localHeaderOffset,
      );
      if (best == null || entry.uncompressedSize > best.uncompressedSize) {
        best = entry;
      }
    }

    if (best == null) return null;
    final lh = best.localHeaderOffset;
    if (lh + 30 > bytes.length) return null;
    if (data.getUint32(lh, Endian.little) != _localHeaderSig) return null;

    final localFlags = data.getUint16(lh + 6, Endian.little);
    final localMethod = data.getUint16(lh + 8, Endian.little);
    final localCrc32 = data.getUint32(lh + 14, Endian.little);
    final localCompressedSize = data.getUint32(lh + 18, Endian.little);
    final localUncompressedSize = data.getUint32(lh + 22, Endian.little);
    final localNameLen = data.getUint16(lh + 26, Endian.little);
    final localExtraLen = data.getUint16(lh + 28, Endian.little);

    // Local header must agree with Central Directory on method and filename.
    if ((localFlags & 0x01) != 0) return null;
    if (localMethod != best.method) return null;
    if (localNameLen != best.rawName.length) return null;
    final localNameStart = lh + 30;
    final localNameEnd = localNameStart + localNameLen;
    if (localNameEnd > bytes.length) return null;
    if (!_bytesEqual(
      Uint8List.sublistView(bytes, localNameStart, localNameEnd),
      best.rawName,
    )) {
      return null;
    }

    // When bit 3 (data descriptor) is not set, local sizes & CRC must also match.
    if ((localFlags & 0x08) == 0) {
      if (localCrc32 != best.crc32 ||
          localCompressedSize != best.compressedSize ||
          localUncompressedSize != best.uncompressedSize) {
        return null;
      }
    }

    final payloadStart = localNameEnd + localExtraLen;
    final payloadEnd = payloadStart + best.compressedSize;
    if (payloadStart < 0 || payloadEnd > bytes.length) return null;

    final compressed = Uint8List.sublistView(bytes, payloadStart, payloadEnd);
    final int allowedOutput = _effectiveOutputLimit(
      compressedSize: best.compressedSize,
      declaredUncompressedSize: best.uncompressedSize,
      maxUncompressedBytes: maxUncompressedBytes,
      maxCompressionRatio: maxCompressionRatio,
    );

    final Uint8List? inflated;
    if (best.method == 0) {
      if (compressed.length > allowedOutput ||
          compressed.length != best.uncompressedSize) {
        return null;
      }
      inflated = Uint8List.fromList(compressed);
    } else {
      inflated = _inflateBounded(compressed, maxOutputBytes: allowedOutput);
    }
    if (inflated == null) return null;

    // Enforce exact declared uncompressed size and CRC-32 integrity.
    if (inflated.length != best.uncompressedSize) return null;
    if (computeCrc32(inflated) != best.crc32) return null;
    return inflated;
  }

  /// Standard IEEE 802.3 CRC-32 checksum.
  static int computeCrc32(List<int> data) {
    var crc = 0xFFFFFFFF;
    for (var i = 0; i < data.length; i++) {
      crc = _crcTable[(crc ^ data[i]) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  static Uint32List _buildCrc32Table() {
    final table = Uint32List(256);
    for (var i = 0; i < 256; i++) {
      var c = i;
      for (var k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      table[i] = c & 0xFFFFFFFF;
    }
    return table;
  }

  static bool _isSafeTxtEntryName(String name) {
    if (name.isEmpty || name.contains('\x00')) return false;
    final normalized = name.replaceAll('\\', '/');
    if (normalized.endsWith('/') || normalized.startsWith('/')) return false;
    if (normalized.split('/').any((segment) => segment == '..')) return false;
    return normalized.toLowerCase().endsWith('.txt');
  }

  static bool _withinRatioLimit({
    required int compressedSize,
    required int uncompressedSize,
    required int maxCompressionRatio,
  }) {
    if (uncompressedSize <= _ratioAllowanceFloor) return true;
    if (compressedSize <= 0) return false;
    return uncompressedSize <= compressedSize * maxCompressionRatio;
  }

  static int _effectiveOutputLimit({
    required int compressedSize,
    required int declaredUncompressedSize,
    required int maxUncompressedBytes,
    required int maxCompressionRatio,
  }) {
    var limit = maxUncompressedBytes;
    if (declaredUncompressedSize < limit) {
      limit = declaredUncompressedSize;
    }
    final ratioCap = compressedSize > 0
        ? compressedSize * maxCompressionRatio
        : _ratioAllowanceFloor;
    final effectiveRatioCap =
        ratioCap < _ratioAllowanceFloor ? _ratioAllowanceFloor : ratioCap;
    if (effectiveRatioCap < limit) {
      limit = effectiveRatioCap;
    }
    return limit;
  }

  static Uint8List? _inflateBounded(
    Uint8List compressed, {
    required int maxOutputBytes,
  }) {
    final sink = _BoundedBytesSink(maxOutputBytes);
    final inputSink = ZLibDecoder(raw: true).startChunkedConversion(sink);
    try {
      for (var offset = 0;
          offset < compressed.length;
          offset += _inflateChunkSize) {
        final end = offset + _inflateChunkSize > compressed.length
            ? compressed.length
            : offset + _inflateChunkSize;
        inputSink.add(Uint8List.sublistView(compressed, offset, end));
      }
      inputSink.close();
      return sink.takeBytes();
    } on _OutputLimitExceeded {
      return null;
    } catch (_) {
      return null;
    }
  }

  static bool _bytesEqual(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static int _findEocdOffset(Uint8List bytes, ByteData data) {
    final minOffset = bytes.length > 65557 ? bytes.length - 65557 : 0;
    for (var i = bytes.length - 22; i >= minOffset; i--) {
      if (data.getUint32(i, Endian.little) == _eocdSig) {
        return i;
      }
    }
    return -1;
  }

  static String _decodeEntryName(Uint8List raw) {
    try {
      return utf8.decode(raw, allowMalformed: true);
    } catch (_) {
      return String.fromCharCodes(raw);
    }
  }

  static String _defaultTxtPath(String zipPath) {
    if (zipPath.toLowerCase().endsWith('.zip')) {
      return '${zipPath.substring(0, zipPath.length - 4)}.txt';
    }
    return zipPath;
  }
}

class _OutputLimitExceeded implements Exception {
  const _OutputLimitExceeded();
}

class _BoundedBytesSink implements Sink<List<int>> {
  _BoundedBytesSink(this.maxBytes);

  final int maxBytes;
  final BytesBuilder _builder = BytesBuilder(copy: false);
  int _total = 0;

  @override
  void add(List<int> chunk) {
    _total += chunk.length;
    if (_total > maxBytes) {
      throw const _OutputLimitExceeded();
    }
    _builder.add(chunk);
  }

  @override
  void close() {}

  Uint8List takeBytes() => _builder.takeBytes();
}

class _ZipEntryMeta {
  const _ZipEntryMeta({
    required this.rawName,
    required this.method,
    required this.crc32,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
  });

  final Uint8List rawName;
  final int method;
  final int crc32;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;
}
