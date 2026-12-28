// Dart imports:
import 'dart:convert';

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
      : _backend = backend ??
            (AndroidPlatformBridge.isAndroidSupported
                ? const AndroidKeystoreBackend()
                : MemorySecureStorageBackend());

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
