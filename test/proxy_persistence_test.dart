import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/network/network_config.dart';
import 'package:openlib/services/preference_store.dart';

class _Secure extends MemorySecureStorageBackend {
  bool reject = false;
  @override
  Future<bool> write(String key, String value) async =>
      reject ? false : await super.write(key, value);
  @override
  Future<bool> delete(String key) async =>
      reject ? false : await super.delete(key);
}

class _RejectRollback extends MemorySecureStorageBackend {
  bool failRestore = false;
  @override
  Future<bool> write(String key, String value) async {
    if (failRestore && value == 'original') return false;
    return super.write(key, value);
  }
}

class _FailingStore extends MemoryPreferenceStore {
  @override
  Future<void> write(String key, Object? value) async =>
      throw StateError('unavailable');
}

class _ReadFailure extends MemorySecureStorageBackend {
  bool fail = false;
  @override
  Future<String?> read(String key) {
    if (fail && key == NetworkConfigService.proxyPasswordSecureKey) {
      throw StateError('Keystore unavailable');
    }
    return super.read(key);
  }
}

class _PausedStore extends MemoryPreferenceStore {
  final entered = Completer<void>();
  final resume = Completer<void>();
  @override
  Future<void> write(String key, Object? value) async {
    entered.complete();
    await resume.future;
    await super.write(key, value);
  }
}

void main() {
  final service = NetworkConfigService.instance;
  const old = NetworkConfig(proxyHost: 'old', proxyPassword: 'original');
  const next = NetworkConfig(proxyHost: 'new', proxyPassword: 'changed');
  const key = NetworkConfigService.storageKey;
  const secret = NetworkConfigService.proxyPasswordSecureKey;
  test('an unreadable previous secret aborts before any mutation', () async {
    final secure = _ReadFailure();
    final prefs = MemoryPreferenceStore();
    await service.save(old, store: prefs, secureStore: secure);
    secure.fail = true;
    await expectLater(service.save(next, store: prefs, secureStore: secure),
        throwsStateError);
    secure.fail = false;
    expect(await secure.read(secret), 'original');
    expect(await service.load(store: prefs, secureStore: secure), old);
  });

  test('interrupted saves preserve non-proxy settings', () async {
    final secure = _Secure();
    final prefs = MemoryPreferenceStore();
    const saved = NetworkConfig(
        preferIpv4: true,
        dohPreset: DohPreset.google,
        proxyType: NetworkProxyType.http,
        proxyHost: 'old');
    await prefs.write(key, jsonEncode(saved.toJson()));
    await secure.write('network_proxy_save_pending', '1');
    final loaded = await service.load(store: prefs, secureStore: secure);
    expect(loaded.preferIpv4, isTrue);
    expect(loaded.dohPreset, DohPreset.google);
    expect(loaded.proxyType, NetworkProxyType.none);
    expect(service.recoveryRequired, isTrue);
  });

  test('load waits for an in-flight save to finish', () async {
    final prefs = _PausedStore();
    final secure = _Secure();
    final saving = service.save(next, store: prefs, secureStore: secure);
    await prefs.entered.future;
    final loading = service.load(store: prefs, secureStore: secure);
    await Future<void>.delayed(const Duration(milliseconds: 25));
    prefs.resume.complete();
    await saving;
    expect(await loading, next);
    expect(service.recoveryRequired, isFalse);
  });

  test(
      'failed secure writes and deletes leave preferences and active settings unchanged',
      () async {
    final prefs = MemoryPreferenceStore();
    final secure = _Secure();
    await service.save(old, store: prefs, secureStore: secure);
    secure.reject = true;
    for (final config in [next, const NetworkConfig()]) {
      await expectLater(service.save(config, store: prefs, secureStore: secure),
          throwsStateError);
      expect(service.config, old);
      expect(await service.load(store: prefs, secureStore: secure), old);
    }
  });
  test('preference failure restores previous secret', () async {
    final secure = _Secure();
    await service.save(old,
        store: MemoryPreferenceStore(), secureStore: secure);
    await expectLater(
        service.save(next, store: _FailingStore(), secureStore: secure),
        throwsStateError);
    expect(await secure.read(secret), 'original');
    expect(service.config, old);
  });
  test('rollback failure disables the proxy across reloads until saved again',
      () async {
    final secure = _RejectRollback();
    final prefs = MemoryPreferenceStore();
    final active = old.copyWith(proxyType: NetworkProxyType.http);
    await service.save(active, store: prefs, secureStore: secure);
    secure.failRestore = true;
    await expectLater(
        service.save(next, store: _FailingStore(), secureStore: secure),
        throwsStateError);
    expect(service.recoveryRequired, isTrue);
    expect(service.config.hasProxy, isFalse);
    expect(
        (await service.load(store: prefs, secureStore: secure)).proxyPassword,
        isEmpty);
    secure.failRestore = false;
    await service.save(active, store: prefs, secureStore: secure);
    expect(service.recoveryRequired, isFalse);
    expect(await service.load(store: prefs, secureStore: secure), active);
  });

  test('failed migration retains the only copy and retries later', () async {
    final prefs = MemoryPreferenceStore();
    final secure = _Secure()..reject = true;
    final legacy = jsonEncode({'proxyPassword': 'legacy'});
    await prefs.write(key, legacy);
    await service.load(store: prefs, secureStore: secure);
    expect(await prefs.read(key), legacy);
    expect(service.migrationPending, true);
    secure.reject = false;
    await service.load(store: prefs, secureStore: secure);
    expect(await secure.read(secret), 'legacy');
    expect(await prefs.read(key), isNot(contains('legacy')));
    expect(service.migrationPending, false);
  });
}
