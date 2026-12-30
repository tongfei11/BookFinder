// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Package imports:
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

// Project imports:
import 'package:openlib/bookfinder/platform/android_platform_bridge.dart';

/// Abstract backend for credential persistence.
///
/// - Android: AndroidKeyStore ([AndroidKeystoreBackend]).
/// - Windows: Windows DPAPI (`CryptProtectData`/`CryptUnprotectData`)
///   ([DesktopNativeSecureStorageBackend]).
/// - macOS (unsigned GitHub builds): `0600`-protected file under Application
///   Support ([FileSecureStorageBackend]), avoiding macOS Keychain password
///   prompts on every ad-hoc rebuild.
/// - Unit tests / other targets: [MemorySecureStorageBackend].
abstract class SecureStorageBackend {
  Future<String?> read(String key);
  Future<bool> write(String key, String value);
  Future<bool> delete(String key);
}

/// Creates the default [SecureStorageBackend] for the current platform so
/// Z-Library credentials and proxy passwords share identical persistence rules.
SecureStorageBackend createPlatformSecureStorageBackend({
  bool strictReads = false,
}) {
  if (AndroidPlatformBridge.isAndroidSupported) {
    return AndroidKeystoreBackend(strictReads: strictReads);
  }
  if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
    if (Platform.isWindows) {
      return DesktopNativeSecureStorageBackend(strictReads: strictReads);
    }
    if (Platform.isMacOS) {
      return FileSecureStorageBackend(strictReads: strictReads);
    }
  }
  return MemorySecureStorageBackend();
}

/// Encrypted desktop credential store backed by macOS Keychain or Windows
/// DPAPI via the `bookfinder/secure_storage` method channel.
///
/// Automatically migrates any legacy plaintext entries from
/// [FileSecureStorageBackend] (`credentials.json`) on first read and deletes
/// the legacy entry once stored in native encrypted storage.
class DesktopNativeSecureStorageBackend implements SecureStorageBackend {
  DesktopNativeSecureStorageBackend({
    this.strictReads = false,
    MethodChannel? channel,
    SecureStorageBackend? legacyBackend,
    Future<String?> Function(String key)? readOverride,
    Future<bool> Function(String key, String value)? writeOverride,
    Future<bool> Function(String key)? deleteOverride,
  })  : _channel = channel ?? _defaultChannel,
        _legacyBackend = legacyBackend ?? FileSecureStorageBackend(),
        _readOverride = readOverride,
        _writeOverride = writeOverride,
        _deleteOverride = deleteOverride;

  static const MethodChannel _defaultChannel =
      MethodChannel('bookfinder/secure_storage');

  final bool strictReads;
  final MethodChannel _channel;
  final SecureStorageBackend _legacyBackend;
  final Future<String?> Function(String key)? _readOverride;
  final Future<bool> Function(String key, String value)? _writeOverride;
  final Future<bool> Function(String key)? _deleteOverride;

  Future<String?> _nativeRead(String key) {
    if (_readOverride != null) return _readOverride(key);
    return _channel.invokeMethod<String>('read', {'key': key});
  }

  Future<bool> _nativeWrite(String key, String value) async {
    if (_writeOverride != null) return _writeOverride(key, value);
    final ok = await _channel
        .invokeMethod<bool>('write', {'key': key, 'value': value});
    return ok ?? false;
  }

  Future<bool> _nativeDelete(String key) async {
    if (_deleteOverride != null) return _deleteOverride(key);
    final ok = await _channel.invokeMethod<bool>('delete', {'key': key});
    return ok ?? false;
  }

  Future<void> _purgeLegacyKey(String key) async {
    try {
      await _legacyBackend.delete(key);
    } catch (_) {
      // Best-effort cleanup of legacy plaintext file.
    }
  }

  @override
  Future<String?> read(String key) async {
    String? nativeValue;
    try {
      nativeValue = await _nativeRead(key);
    } catch (_) {
      if (strictReads) rethrow;
      return null;
    }

    if (nativeValue != null) {
      await _purgeLegacyKey(key);
      return nativeValue;
    }

    // One-time migration from legacy plaintext credentials.json.
    String? legacyValue;
    try {
      legacyValue = await _legacyBackend.read(key);
    } catch (_) {
      legacyValue = null;
    }
    if (legacyValue == null || legacyValue.isEmpty) return null;

    try {
      final migrated = await _nativeWrite(key, legacyValue);
      if (migrated) {
        await _purgeLegacyKey(key);
      }
    } catch (_) {
      if (strictReads) rethrow;
    }
    return legacyValue;
  }

  @override
  Future<bool> write(String key, String value) async {
    try {
      final ok = await _nativeWrite(key, value);
      if (ok) {
        await _purgeLegacyKey(key);
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> delete(String key) async {
    try {
      final ok = await _nativeDelete(key);
      if (ok) {
        await _purgeLegacyKey(key);
      }
      return ok;
    } catch (_) {
      return false;
    }
  }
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
/// every update).
///
/// NOTE: Values are stored as plaintext JSON protected by POSIX `0600` file
/// permissions (NOT encrypted at rest), kept separate from SQLite preferences
/// and diagnostic logs. Operations are serialized per target file path, temp
/// files are locked to `0600` before any secret bytes are written, and corrupt
/// files are never silently overwritten.
class FileSecureStorageBackend implements SecureStorageBackend {
  FileSecureStorageBackend({
    Future<Directory> Function()? directoryProvider,
    this.fileName = 'credentials.json',
    this.strictReads = false,
    Future<bool> Function(String path)? restrictPermissions,
  })  : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory,
        _restrictPermissions = restrictPermissions ?? _defaultRestrictPermissions;

  final Future<Directory> Function() _directoryProvider;
  final String fileName;
  final bool strictReads;
  final Future<bool> Function(String path) _restrictPermissions;

  static final Map<String, Future<void>> _locks = <String, Future<void>>{};
  static final Random _random = Random.secure();

  static Future<bool> _defaultRestrictPermissions(String path) async {
    if (!Platform.isMacOS && !Platform.isLinux) return true;
    try {
      final result = await Process.run('chmod', ['600', path]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<T> _serialized<T>(String lockKey, Future<T> Function() action) async {
    final previous = _locks[lockKey] ?? Future<void>.value();
    final completer = Completer<void>();
    final current = completer.future;
    _locks[lockKey] = current;
    try {
      await previous;
      return await action();
    } finally {
      if (!completer.isCompleted) completer.complete();
      if (identical(_locks[lockKey], current)) {
        _locks.remove(lockKey);
      }
    }
  }

  Future<File> _resolveFile() async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, fileName));
  }

  /// Reads the JSON map from [file].
  /// Throws [FormatException] when the file exists but cannot be parsed as a
  /// JSON object of string values so callers never overwrite unrelated keys.
  Future<Map<String, String>> _readAllStrict(File file) async {
    if (!await file.exists()) return <String, String>{};
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return <String, String>{};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Credential store root is not a JSON object');
    }
    final result = <String, String>{};
    for (final entry in decoded.entries) {
      if (entry.key is! String || entry.value is! String) {
        throw const FormatException('Credential store contains non-string entry');
      }
      result[entry.key as String] = entry.value as String;
    }
    return result;
  }

  Future<bool> _writeAll(File file, Map<String, String> data) async {
    File? tmp;
    try {
      if (data.isEmpty) {
        if (await file.exists()) {
          await file.delete();
        }
        return true;
      }
      final nonce = _random.nextInt(1 << 30);
      tmp = File('${file.path}.tmp.$pid.$nonce');
      // Create an empty file and lock down permissions BEFORE writing any
      // secret bytes so there is no default-umask exposure window.
      await tmp.create(exclusive: true);
      final locked = await _restrictPermissions(tmp.path);
      if (!locked) {
        try {
          await tmp.delete();
        } catch (_) {}
        return false;
      }
      await tmp.writeAsString(jsonEncode(data), flush: true);
      await tmp.rename(file.path);
      tmp = null;
      return true;
    } catch (_) {
      if (tmp != null) {
        try {
          if (await tmp.exists()) await tmp.delete();
        } catch (_) {}
      }
      return false;
    }
  }

  @override
  Future<String?> read(String key) async {
    final file = await _resolveFile();
    return _serialized(file.path, () async {
      try {
        final map = await _readAllStrict(file);
        return map[key];
      } catch (e) {
        if (strictReads) rethrow;
        return null;
      }
    });
  }

  @override
  Future<bool> write(String key, String value) async {
    try {
      final file = await _resolveFile();
      return await _serialized(file.path, () async {
        // Refuse to overwrite a corrupt store so sibling keys are not wiped.
        final map = await _readAllStrict(file);
        map[key] = value;
        return await _writeAll(file, map);
      });
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> delete(String key) async {
    try {
      final file = await _resolveFile();
      return await _serialized(file.path, () async {
        // Refuse to overwrite a corrupt store so sibling keys are not wiped.
        final map = await _readAllStrict(file);
        if (!map.containsKey(key)) return true;
        map.remove(key);
        return await _writeAll(file, map);
      });
    } catch (_) {
      return false;
    }
  }
}

/// Z-Library session credentials (`remix_userid` & `remix_userkey`).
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

/// Manages encrypted persistent storage of Z-Library credentials without
/// touching SQLite plaintext preferences or diagnostic logs (AndroidKeyStore
/// on Android, Keychain on macOS, DPAPI on Windows).
class SecureCredentialStore {
  SecureCredentialStore({SecureStorageBackend? backend})
      : _backend = backend ?? createPlatformSecureStorageBackend();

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
