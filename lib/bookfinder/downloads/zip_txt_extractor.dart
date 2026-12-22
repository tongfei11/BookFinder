// Dart imports:
import 'dart:convert' show utf8;
import 'dart:io';
import 'dart:typed_data';

/// Zero-dependency pure-Dart extractor that unpacks the primary `.txt` file
/// from a `.zip` novel archive (e.g. `ixdzs8.com` whole-book downloads).
///
/// Uses `dart:io`'s built-in raw Deflate (`ZLibDecoder(raw: true)`) and reads
/// the ZIP Central Directory so archives written with data descriptors
/// (`flags & 0x08`) are handled reliably.
class ZipTxtExtractor {
  ZipTxtExtractor._();

  static const int _localHeaderSig = 0x04034b50;
  static const int _centralDirSig = 0x02014b50;
  static const int _eocdSig = 0x06054b50;
  static const int _maxArchiveBytes = 100 * 1024 * 1024; // 100 MiB safety cap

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

  /// Extracts the largest `.txt` entry from [zipPath] into [outputPath]
  /// (defaults to replacing [zipPath] with a `.txt` sibling).
  ///
  /// Returns the extracted `.txt` file path on success, or `null` if [zipPath]
  /// is not a valid ZIP archive or contains no `.txt` entry.
  static Future<String?> extractPrimaryTxt(
    String zipPath, {
    String? outputPath,
  }) async {
    final file = File(zipPath);
    if (!await file.exists()) return null;
    final length = await file.length();
    if (length < 22 || length > _maxArchiveBytes) return null;

    final bytes = await file.readAsBytes();
    final extracted = extractPrimaryTxtBytes(bytes);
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

  /// Pure in-memory extraction of the largest `.txt` entry from ZIP [bytes].
  static Uint8List? extractPrimaryTxtBytes(Uint8List bytes) {
    if (bytes.length < 22) return null;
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

      final method = data.getUint16(cursor + 10, Endian.little);
      final compressedSize = data.getUint32(cursor + 20, Endian.little);
      final uncompressedSize = data.getUint32(cursor + 24, Endian.little);
      final nameLen = data.getUint16(cursor + 28, Endian.little);
      final extraLen = data.getUint16(cursor + 30, Endian.little);
      final commentLen = data.getUint16(cursor + 32, Endian.little);
      final localHeaderOffset = data.getUint32(cursor + 42, Endian.little);

      final nameStart = cursor + 46;
      final nameEnd = nameStart + nameLen;
      if (nameEnd > bytes.length) break;

      final rawName = bytes.sublist(nameStart, nameEnd);
      final name = _decodeEntryName(rawName).toLowerCase();
      cursor = nameEnd + extraLen + commentLen;

      if (name.endsWith('/') || !name.endsWith('.txt')) continue;
      if (method != 0 && method != 8) continue;

      final entry = _ZipEntryMeta(
        method: method,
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

    final localNameLen = data.getUint16(lh + 26, Endian.little);
    final localExtraLen = data.getUint16(lh + 28, Endian.little);
    final payloadStart = lh + 30 + localNameLen + localExtraLen;
    final payloadEnd = payloadStart + best.compressedSize;
    if (payloadStart < 0 || payloadEnd > bytes.length) return null;

    final compressed = Uint8List.sublistView(bytes, payloadStart, payloadEnd);
    if (best.method == 0) {
      return Uint8List.fromList(compressed);
    }
    if (best.method == 8) {
      final inflated = ZLibDecoder(raw: true).convert(compressed);
      return Uint8List.fromList(inflated);
    }
    return null;
  }

  static int _findEocdOffset(Uint8List bytes, ByteData data) {
    final minOffset =
        bytes.length > 65557 ? bytes.length - 65557 : 0;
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

class _ZipEntryMeta {
  const _ZipEntryMeta({
    required this.method,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.localHeaderOffset,
  });

  final int method;
  final int compressedSize;
  final int uncompressedSize;
  final int localHeaderOffset;
}
