// Dart imports:
import 'dart:convert';
import 'dart:io';

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 6 GiB threshold: devices with less than 6 GiB RAM disable animations by
/// default unless the user explicitly overrides the preference.
const int kLowRamThresholdBytes = 6 * 1024 * 1024 * 1024;

/// 1.5 GiB threshold: devices with less than 1.5 GiB RAM (e.g. 512 MB / 1 GB
/// E-Ink readers like KPW3 on Android 8.1) enable low-spec performance mode
/// automatically unless the user explicitly overrides it.
const int kUltraLowRamThresholdBytes = 1536 * 1024 * 1024;

/// Decides whether UI animations should be suppressed automatically.
bool shouldAutoReduceAnimations({
  required int? totalRamBytes,
  bool? userOverride,
}) {
  if (userOverride != null) return userOverride;
  if (totalRamBytes == null || totalRamBytes <= 0) return false;
  return totalRamBytes < kLowRamThresholdBytes;
}

/// Decides whether ultra-low-RAM / weak-CPU optimizations should be enabled.
bool shouldAutoEnableLowSpecMode({
  required int? totalRamBytes,
  bool? userOverride,
}) {
  if (userOverride != null) return userOverride;
  if (totalRamBytes == null || totalRamBytes <= 0) return false;
  return totalRamBytes < kUltraLowRamThresholdBytes;
}

/// Metadata for a book file living under an Android SAF document tree.
@immutable
class SafBookEntry {
  const SafBookEntry({required this.name, required this.uri});

  final String name;
  final String uri;
}

/// Thin wrapper over Android native capabilities (`AndroidKeyStore`, RAM query,
/// and Storage Access Framework) with safe non-Android/test fallbacks.
class AndroidPlatformBridge {
  AndroidPlatformBridge._();

  static const MethodChannel _channel = MethodChannel('bookfinder/platform');

  static bool get isAndroidSupported => !kIsWeb && Platform.isAndroid;

  static Future<int?> getTotalRamBytes() async {
    if (!isAndroidSupported) return null;
    try {
      final result = await _channel.invokeMethod<dynamic>('getTotalRamBytes');
      if (result is int) return result;
      if (result is num) return result.toInt();
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<int?> getAndroidSdkInt() async {
    if (!isAndroidSupported) return null;
    try {
      final result = await _channel.invokeMethod<dynamic>('getAndroidSdkInt');
      if (result is int) return result;
      if (result is num) return result.toInt();
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Switches the Android app into the pure-native E-Ink LiteActivity.
  static Future<bool> openLiteMode() async {
    if (!isAndroidSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openLiteMode');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openUrl(String url) async {
    if (!isAndroidSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Decodes raw bytes with Android's native Charset (e.g. `GB18030` / `GBK`),
  /// falling back to lenient UTF-8 on non-Android platforms.
  static Future<String> decodeCharset(
    Uint8List bytes, {
    String charset = 'GB18030',
  }) async {
    if (isAndroidSupported) {
      try {
        final decoded = await _channel.invokeMethod<String>('decodeCharset', {
          'bytes': bytes,
          'charset': charset,
        });
        if (decoded != null) return decoded;
      } catch (_) {
        // Fall through to UTF-8 fallback.
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  static Future<bool> shareFile({
    required String path,
    String mimeType = 'text/plain',
    String? subject,
    String? text,
  }) async {
    if (!isAndroidSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('shareFile', {
        'path': path,
        'mimeType': mimeType,
        if (subject != null) 'subject': subject,
        if (text != null) 'text': text,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> secureWrite(String key, String value) async {
    if (!isAndroidSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('secureWrite', {
        'key': key,
        'value': value,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> secureRead(String key, {bool strict = false}) async {
    if (!isAndroidSupported) return null;
    try {
      return await _channel.invokeMethod<String>('secureRead', {'key': key});
    } catch (_) {
      if (strict) rethrow;
      return null;
    }
  }

  static Future<bool> secureDelete(String key) async {
    if (!isAndroidSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'secureDelete',
        {'key': key},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> pickSafDirectory() async {
    if (!isAndroidSupported) return null;
    try {
      return await _channel.invokeMethod<String>('pickSafDirectory');
    } on MissingPluginException {
      rethrow;
    } on PlatformException catch (e) {
      if (e.code == 'saf_unavailable') rethrow;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Creates and verifies writability of `Download/<folderName>` on Android
  /// external public storage once storage permission is granted.
  static Future<String?> ensureDownloadsFolder({
    String folderName = 'BookFinder',
  }) async {
    if (!isAndroidSupported) return null;
    try {
      return await _channel.invokeMethod<String>(
        'ensureDownloadsFolder',
        {'folderName': folderName},
      );
    } catch (_) {
      return null;
    }
  }

  static Future<String?> copyFileToSaf({
    required String treeUri,
    required String fileName,
    required String mimeType,
    required String sourcePath,
  }) async {
    if (!isAndroidSupported) return null;
    try {
      return await _channel.invokeMethod<String>('copyFileToSaf', {
        'treeUri': treeUri,
        'fileName': fileName,
        'mimeType': mimeType,
        'sourcePath': sourcePath,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<bool> deleteSafDocument(String docUri) async {
    if (!isAndroidSupported) return false;
    try {
      final deleted = await _channel.invokeMethod<bool>(
        'deleteSafDocument',
        {'docUri': docUri},
      );
      return deleted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> existsSafDocument(String docUri) async {
    if (!isAndroidSupported) return false;
    try {
      final exists = await _channel.invokeMethod<bool>(
        'existsSafDocument',
        {'docUri': docUri},
      );
      return exists ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<SafBookEntry>?> listSafBooks(String treeUri) async {
    if (!isAndroidSupported) return null;
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'listSafBooks',
        {'treeUri': treeUri},
      );
      if (raw == null) return null;
      return [
        for (final entry in raw)
          if (entry is Map &&
              entry['name'] is String &&
              entry['uri'] is String)
            SafBookEntry(
              name: entry['name'] as String,
              uri: entry['uri'] as String,
            ),
      ];
    } catch (_) {
      return null;
    }
  }

  static Future<bool> writeSafTextFile({
    required String treeUri,
    required String fileName,
    required String content,
  }) async {
    if (!isAndroidSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('writeSafTextFile', {
        'treeUri': treeUri,
        'fileName': fileName,
        'content': content,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> readSafTextFile({
    required String treeUri,
    required String fileName,
  }) async {
    if (!isAndroidSupported) return null;
    try {
      return await _channel.invokeMethod<String>('readSafTextFile', {
        'treeUri': treeUri,
        'fileName': fileName,
      });
    } catch (_) {
      return null;
    }
  }
}
