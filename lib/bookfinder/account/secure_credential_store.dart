// Dart imports:
import 'dart:convert';
import 'dart:io';

// Flutter imports:
import 'package:flutter/foundation.dart';

// Package imports:
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

// Project imports:
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';

/// Abstract backend so production uses AndroidKeyStore via [AndroidPlatformBridge]
/// while unit tests and non-Android targets use an in-memory store without plugins.
abstract class SecureStorageBackend {
  Future<String?> read(String key);
  Future<bool> write(String key, String value);
  Future<bool> delete(String key);
}

class AndroidKeystoreBackend implements SecureStorageBackend {
  const AndroidKeystoreBackend({this.strictReads = false});

  final bool strictReads;

  @override
  Future<String?> read(String key) =>
      AndroidPlatformBridge.secureRead(key, strict: strictReads);

  @override
  Future<bool> write(String key, String value) =>
      AndroidPlatformBridge.secureWrite(key, value);

  @override
  Future<bool> delete(String key) => AndroidPlatformBridge.secureDelete(key);
}

class MemorySecureStorageBackend implements SecureStorageBackend {
  final Map<String, String> _store = {};

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<bool> write(String key, String value) async {
    _store[key] = value;
    return true;
  }

  @override
  Future<bool> delete(String key) async {
    _store.remove(key);
    return true;
  }

  Map<String, String> get snapshot => Map.unmodifiable(_store);
}

/// Persistent file-backed credential store for desktop targets (e.g. macOS
/// GitHub builds without Apple Developer signing, where Keychain prompts on
/// every update). Stored under Application Support with mode 0600, separate
/// from SQLite preferences and logs.
class FileSecureStorageBackend implements SecureStorageBackend {
  FileSecureStorageBackend({
    Future<Directory> Function()? directoryProvider,
    this.fileName = 'credentials.json',
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directoryProvider;
  final String fileName;

  Future<File> _resolveFile() async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, fileName));
  }

  Future<Map<String, String>> _readAll(File file) async {
    if (!await file.exists()) return {};
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      };
    } catch (_) {
      return {};
    }
  }

  Future<bool> _writeAll(File file, Map<String, String> data) async {
    try {
      if (data.isEmpty) {
        if (await file.exists()) {
          await file.delete();
        }
        return true;
      }
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(data), flush: true);
      if (Platform.isMacOS || Platform.isLinux) {
        try {
          await Process.run('chmod', ['600', tmp.path]);
        } catch (_) {}
      }
      await tmp.rename(file.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> read(String key) async {
    try {
      final file = await _resolveFile();
      final map = await _readAll(file);
      return map[key];
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> write(String key, String value) async {
    try {
      final file = await _resolveFile();
      final map = await _readAll(file);
      map[key] = value;
      return await _writeAll(file, map);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> delete(String key) async {
    try {
      final file = await _resolveFile();
      final map = await _readAll(file);
      if (!map.containsKey(key)) return true;
      map.remove(key);
      return await _writeAll(file, map);
    } catch (_) {
      return false;
    }
  }
}

/// Encrypted Z-Library session credentials (`remix_userid` & `remix_userkey`).
class ZlibraryCredentials {
  const ZlibraryCredentials({
    required this.userId,
    required this.userKey,
    this.email,
    required this.savedAt,
  });

  final String userId;
  final String userKey;
  final String? email;
  final DateTime savedAt;

  String get cookieHeader => 'remix_userid=$userId; remix_userkey=$userKey';

  /// Headers sent strictly to authenticated Z-Library mirror endpoints
  /// (`/s/`, `/book/`, `/dl/`, `/eapi/user/profile`) — NEVER attached to CDNs.
  Map<String, String> get mirrorHeaders => {
        'remix-userid': userId,
        'remix-userkey': userKey,
        'Cookie': cookieHeader,
      };

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'userKey': userKey,
        if (email != null && email!.isNotEmpty) 'email': email,
        'savedAt': savedAt.toIso8601String(),
      };

  static ZlibraryCredentials? fromJson(Map<String, dynamic> json) {
    final id = json['userId']?.toString().trim() ?? '';
    final key = json['userKey']?.toString().trim() ?? '';
    if (id.isEmpty || key.isEmpty) return null;
    final email = json['email']?.toString().trim();
    final savedAt = DateTime.tryParse(json['savedAt']?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return ZlibraryCredentials(
      userId: id,
      userKey: key,
      email: (email == null || email.isEmpty) ? null : email,
      savedAt: savedAt,
    );
  }
}

/// Manages encrypted storage of Z-Library credentials without touching SQLite
/// plaintext preferences or diagnostic logs.
class SecureCredentialStore {
  SecureCredentialStore({SecureStorageBackend? backend})
      : _backend = backend ?? _defaultBackend();

  static SecureStorageBackend _defaultBackend() {
    if (AndroidPlatformBridge.isAndroidSupported) {
      return const AndroidKeystoreBackend();
    }
    if (!kIsWeb &&
        Platform.isMacOS &&
        !Platform.environment.containsKey('FLUTTER_TEST')) {
      return FileSecureStorageBackend();
    }
    return MemorySecureStorageBackend();
  }

  static const String _zlibKey = 'zlib_credentials_v1';

  final SecureStorageBackend _backend;

  Future<ZlibraryCredentials?> loadZlibraryCredentials() async {
    final raw = await _backend.read(_zlibKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return ZlibraryCredentials.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveZlibraryCredentials(ZlibraryCredentials creds) async {
    return _backend.write(_zlibKey, jsonEncode(creds.toJson()));
  }

  Future<void> clearZlibraryCredentials() async {
    if (!await _backend.delete(_zlibKey)) {
      throw StateError('Credential deletion failed');
    }
  }
}
