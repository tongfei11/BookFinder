// Dart imports:
import 'dart:async';
import 'dart:convert';

// Flutter imports:
import 'package:flutter/foundation.dart';

// Project imports:
import 'package:openlib/bookfinder/mirrors/custom_mirror.dart';
import 'package:openlib/bookfinder/mirrors/mirror_circuit_breaker.dart';
import 'package:openlib/bookfinder/mirrors/mirror_prober.dart';
import 'package:openlib/services/logger.dart';
import 'package:openlib/services/preference_store.dart';
import 'package:openlib/services/slum_catalogue.dart';
import 'package:openlib/services/webview_challenge_solver.dart';

// MirrorService and the SLUM model live in the catalogue; re-exported so
// callers keep importing only this file.
export 'package:openlib/services/slum_catalogue.dart'
    show MirrorService, SlumStatus, SlumSite, Protection, ProtectionRank;
export 'package:openlib/bookfinder/mirrors/custom_mirror.dart';
export 'package:openlib/bookfinder/mirrors/mirror_circuit_breaker.dart';
export 'package:openlib/bookfinder/mirrors/mirror_prober.dart';

/// One mirror as the settings screen shows it: the SLUM reading plus the
/// user's own enable/disable choice, custom pinning state, probe result,
/// and circuit breaker state.
@immutable
class InstanceView {
  final SlumSite site;

  /// The user's switch for this host, independent of SLUM's status: a
  /// disabled mirror stays disabled even when it comes back up. A mirror
  /// SLUM reports DOWN is masked out separately ([isDown], and
  /// [InstanceManager.enabledUrls] never returns it), so it is greyed in
  /// the UI while still carrying the user's own on/off choice.
  final bool enabled;

  /// True when added manually by the user; pinned to top and exempt from
  /// automatic downgrades/circuit breaking.
  final bool isCustom;

  /// Latest local probe result for this mirror, if tested.
  final ProbeResult? probeResult;

  /// True when temporarily tripped by consecutive network/517 failures.
  final bool isCircuitOpen;

  const InstanceView({
    required this.site,
    required this.enabled,
    this.isCustom = false,
    this.probeResult,
    this.isCircuitOpen = false,
  });

  bool get isDown => !isCustom && site.isDown;
  String get host => site.host;
  String get url => site.url;

  /// Effective origin after Z-Library redirect tracking when reachable.
  String get effectiveUrl =>
      (probeResult?.reachable == true && probeResult?.finalOrigin != null)
          ? probeResult!.finalOrigin!
          : site.url;

  bool get needsChallenge =>
      !isCustom && (probeResult?.needsChallenge ?? false);

  bool get isFirewallBlocked =>
      !isCustom && (probeResult?.isFirewallBlocked ?? false);

  bool get isLocallyUnreachable =>
      !isCustom && (probeResult?.isUnreachableLocally ?? false);
}

/// Outcome of a mirror-list refresh: what changed, and whether the app
/// has a mirror list at all (false when open-slum.org was unreachable
/// and nothing was cached - "up to date" would then be a lie).
class MirrorRefreshResult {
  final List<String> changes;
  final bool hasMirrorList;

  const MirrorRefreshResult({required this.changes, required this.hasMirrorList});
}

/// Decides **which mirrors the app may talk to, and in what order**.
///
/// There are no default mirror URLs here: the list comes from
/// [SlumCatalogue] (open-slum.org), and this class only layers the
/// user's choices on top:
///
///  * **Auto mode** (the default): mirrors are ordered by how hard their
///    protection is to pass headlessly - unprotected first, then
///    DiamWall, then the browser-only DDoS-Guard/Cloudflare gates - and
///    within a tier by SLUM's latency reading. A mirror SLUM reports
///    DOWN is never returned by [enabledUrls].
///  * **Manual mode**: the user drags their own order; anything they
///    never ordered keeps its auto position after the pinned ones.
///
/// Disabling a mirror (in either mode) removes it from [enabledUrls]
/// permanently until the user turns it back on. Down mirrors are listed
/// in the UI but can never be enabled.
class InstanceManager {
  static final InstanceManager _instance = InstanceManager._internal();
  factory InstanceManager() => _instance;

  InstanceManager._internal()
      : _catalogue = SlumCatalogue(store: DbPreferenceStore()),
        _store = DbPreferenceStore(),
        _prober = MirrorProber(),
        _breaker = MirrorCircuitBreaker.instance,
        _autoProbeOnRefresh = true;

  /// Tests build their own with an injected catalogue/store/prober/breaker.
  InstanceManager.forTest({
    SlumCatalogue? catalogue,
    PreferenceStore? store,
    MirrorProber? prober,
    MirrorCircuitBreaker? breaker,
    bool autoProbeOnRefresh = false,
  })  : _catalogue = catalogue ?? SlumCatalogue(),
        _store = store,
        _prober = prober ?? MirrorProber(),
        _breaker = breaker ?? MirrorCircuitBreaker(),
        _autoProbeOnRefresh = autoProbeOnRefresh;

  final SlumCatalogue _catalogue;
  final PreferenceStore? _store;
  final MirrorProber _prober;
  final MirrorCircuitBreaker _breaker;
  final bool _autoProbeOnRefresh;
  final AppLogger _logger = AppLogger();
  final Map<String, ProbeResult> _probeResults = {};
  final Map<String, ProbeResult> _directProbeResults = {};
  final Set<MirrorService> _probingServices = {};
  final Set<MirrorService> _completedProbes = {};

  // An empty batch is a completed check with no candidate mirrors.
  bool hasCompletedProbe(MirrorService service) => _completedProbes.contains(service);
  final Set<String> _probingDirect = {};
  final Map<MirrorService, Future<Map<String, ProbeResult>>>
      _inFlightServiceProbes = {};
  final Map<String, Future<ProbeResult>> _inFlightDirectProbes = {};
  final Map<String, List<String>> _cachedLastWorking = {};
  final Map<String, String> _directSiteOverrides = {};
  bool _lastWorkingLoaded = false;
  bool _directOverridesLoaded = false;

  /// Incremented whenever probing starts/stops or any mirror result updates.
  final ValueNotifier<int> statusRevision = ValueNotifier<int>(0);

  static const Map<String, String> directSiteUrls = {
    'haodoo': 'https://www.haodoo.net',
    'kgbook': 'https://kgbook.com',
    'ixdzs8': 'https://ixdzs8.com',
    'yabook': 'https://yabook.blog',
    'copymanga': 'https://api.mangacopy.com',
    'novelia': 'https://n.novelia.cc',
    'wenku8': 'https://wenku8.ywy.moe',
    'sfacg': 'https://book.sfacg.com',
    'linovelib': 'https://www.linovelib.com',
    'xbiqugeInfo': 'https://www.xbiquge.info',
    'quanben': 'https://www.quanben.io',
    'dingdian888': 'https://www.dingdian888.com',
    'sudugu': 'https://www.sudugu.cc',
    'shuhaige': 'https://www.shuhaige.net',
  };

  static const String _autoModeKey = 'instance_auto_mode';
  static const String _orderKey = 'instance_manual_order';
  static const String _disabledKey = 'instance_disabled_hosts';
  static const String _customMirrorsKey = 'instance_custom_mirrors';
  static const String _directOverridesKey = 'instance_direct_site_overrides';
  static const String _lastWorkingHostsKey = 'instance_last_working_hosts';
  static const int _maxLastWorkingHosts = 5;

  MirrorCircuitBreaker get circuitBreaker => _breaker;
  MirrorProber get prober => _prober;

  bool isProbingService(MirrorService service) =>
      _probingServices.contains(service);

  bool isProbingDirect(String siteKey) => _probingDirect.contains(siteKey);

  bool get isAnyProbing =>
      _probingServices.isNotEmpty || _probingDirect.isNotEmpty;

  void _notifyStatusChanged() {
    statusRevision.value++;
  }

  /// Auto mode is the default: the user asked for the app to pick the
  /// easiest mirror itself and only reorder by hand if they opt in.
  Future<bool> isAutoMode() async {
    try {
      final value = await _store?.read(_autoModeKey);
      return value == null ? true : value == true || value == 1;
    } catch (_) {
      return true;
    }
  }

  Future<void> setAutoMode(bool auto) async {
    await _store?.write(_autoModeKey, auto);
    _logger.info('Instance mode changed', tag: 'InstanceManager', metadata: {
      'mode': auto ? 'auto' : 'manual',
    });
  }

  // ------------------------------------------------------------------
  // User preferences (per service, keyed by host).
  // ------------------------------------------------------------------

  Future<Map<String, List<String>>> _readHostMap(String key) async {
    try {
      final raw = await _store?.read(key);
      if (raw is! String || raw.isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final entry in decoded.entries)
          if (entry.value is List)
            entry.key: [for (final v in entry.value as List) v.toString()],
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeHostMap(String key, Map<String, List<String>> map) async {
    await _store?.write(key, jsonEncode(map));
  }

  /// Hosts the user switched off for [service].
  Future<Set<String>> disabledHosts(MirrorService service) async {
    final map = await _readHostMap(_disabledKey);
    return (map[service.name] ?? const []).toSet();
  }

  Future<void> setEnabled(MirrorService service, String host, bool enabled) async {
    final map = await _readHostMap(_disabledKey);
    final list = map[service.name] ?? <String>[];
    if (enabled) {
      list.remove(host);
    } else if (!list.contains(host)) {
      list.add(host);
    }
    map[service.name] = list;
    await _writeHostMap(_disabledKey, map);
    _logger.info(enabled ? 'Mirror enabled' : 'Mirror disabled',
        tag: 'InstanceManager', metadata: {'host': host});
  }

  /// The user's manual order for [service] (host list, first = preferred).
  Future<List<String>> manualOrder(MirrorService service) async {
    final map = await _readHostMap(_orderKey);
    return map[service.name] ?? const [];
  }

  /// Pins the full manual order for a service; hosts not in [hosts] fall
  /// back to their auto position.
  Future<void> setManualOrder(MirrorService service, List<String> hosts) async {
    final map = await _readHostMap(_orderKey);
    map[service.name] = hosts;
    await _writeHostMap(_orderKey, map);
  }

  /// Moves [host] one slot up or down in the manual order, materialising
  /// the current order first so a drag works the way the user sees it.
  Future<void> move(MirrorService service, String host, int delta) async {
    final current = await instances(service);
    final hosts = current.map((v) => v.host).toList();
    final index = hosts.indexOf(host);
    if (index == -1) return;
    final target = (index + delta).clamp(0, hosts.length - 1);
    if (target == index) return;
    hosts.removeAt(index);
    hosts.insert(target, host);
    await setManualOrder(service, hosts);
  }

  // ------------------------------------------------------------------
  // Custom mirrors (pinned priority, exempt from auto-downgrade).
  // ------------------------------------------------------------------

  Future<Map<String, List<CustomMirror>>> _readCustomMirrorsMap() async {
    try {
      final raw = await _store?.read(_customMirrorsKey);
      if (raw is! String || raw.isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, List<CustomMirror>>{};
      for (final entry in decoded.entries) {
        if (entry.value is! List) continue;
        final list = <CustomMirror>[];
        for (final item in entry.value as List) {
          if (item is Map<String, dynamic>) {
            final mirror = CustomMirror.fromJson(item);
            if (mirror != null) list.add(mirror);
          }
        }
        result[entry.key] = list;
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeCustomMirrorsMap(Map<String, List<CustomMirror>> map) async {
    final encoded = {
      for (final entry in map.entries)
        entry.key: [for (final m in entry.value) m.toJson()],
    };
    await _store?.write(_customMirrorsKey, jsonEncode(encoded));
  }

  Future<List<CustomMirror>> customMirrors(MirrorService service) async {
    final map = await _readCustomMirrorsMap();
    final list = map[service.name] ?? const [];
    _breaker.setCustomHosts(service, {for (final m in list) m.host});
    return list;
  }

  Future<CustomMirror?> addCustomMirror(
    MirrorService service,
    String rawUrl,
  ) async {
    final normalized = normalizeCustomMirrorUrl(rawUrl);
    if (normalized == null) return null;

    final host = mirrorAuthorityForUrl(normalized);
    final map = await _readCustomMirrorsMap();
    final list = List<CustomMirror>.from(map[service.name] ?? const []);
    final entry = CustomMirror(
      service: service,
      url: normalized,
      host: host,
      enabled: true,
      addedAt: DateTime.now(),
    );

    list.removeWhere((m) => m.host == host);
    list.insert(0, entry);
    map[service.name] = list;
    await _writeCustomMirrorsMap(map);
    await setEnabled(service, host, true);
    _breaker.setCustomHosts(service, {for (final m in list) m.host});
    _breaker.recordSuccess(service, host);
    return entry;
  }

  Future<void> removeCustomMirror(MirrorService service, String host) async {
    final target = host.toLowerCase();
    final map = await _readCustomMirrorsMap();
    final list = List<CustomMirror>.from(map[service.name] ?? const []);
    list.removeWhere((m) => m.host == target);
    map[service.name] = list;
    await _writeCustomMirrorsMap(map);
    _breaker.setCustomHosts(service, {for (final m in list) m.host});
  }

  // ------------------------------------------------------------------
  // Local probing & health cache.
  // ------------------------------------------------------------------

  static String _probeKey(MirrorService service, String host) =>
      '${service.name}:${host.toLowerCase()}';

  static String _authorityKey(String hostOrUrl) => hostOrUrl.contains('://')
      ? mirrorAuthorityForUrl(hostOrUrl)
      : hostOrUrl.trim().toLowerCase();

  ProbeResult? probeResultFor(MirrorService service, String hostOrUrl) {
    return _probeResults[_probeKey(service, _authorityKey(hostOrUrl))];
  }

  ProbeResult? directProbeResultFor(String siteKey) =>
      _directProbeResults[siteKey];

  Future<void> _ensureLastWorkingLoaded() async {
    if (_lastWorkingLoaded) return;
    final map = await _readHostMap(_lastWorkingHostsKey);
    _cachedLastWorking
      ..clear()
      ..addAll({
        for (final entry in map.entries)
          entry.key: [
            for (final h in entry.value)
              if (_authorityKey(h).isNotEmpty) _authorityKey(h),
          ],
      });
    _lastWorkingLoaded = true;
  }

  /// Previously reachable mirror authorities for [service], fastest first.
  Future<List<String>> lastWorkingHosts(MirrorService service) async {
    await _ensureLastWorkingLoaded();
    return List<String>.from(_cachedLastWorking[service.name] ?? const []);
  }

  Future<void> _recordWorkingHost(
    MirrorService service,
    String authority,
  ) async {
    final normalized = _authorityKey(authority);
    if (normalized.isEmpty) return;
    await _ensureLastWorkingLoaded();
    final existing = _cachedLastWorking[service.name] ?? const [];
    final updated = <String>[
      normalized,
      for (final h in existing)
        if (h != normalized) h,
    ].take(_maxLastWorkingHosts).toList(growable: false);
    _cachedLastWorking[service.name] = updated;
    await _writeHostMap(_lastWorkingHostsKey, _cachedLastWorking);
  }

  Future<void> _saveWorkingHosts(
    MirrorService service,
    List<String> orderedReachable,
  ) async {
    await _ensureLastWorkingLoaded();
    final seen = <String>{};
    final updated = <String>[];
    for (final host in orderedReachable) {
      final normalized = _authorityKey(host);
      if (normalized.isEmpty || !seen.add(normalized)) continue;
      updated.add(normalized);
      if (updated.length >= _maxLastWorkingHosts) break;
    }
    if (updated.isEmpty) return;
    _cachedLastWorking[service.name] = updated;
    await _writeHostMap(_lastWorkingHostsKey, _cachedLastWorking);
  }

  /// Loads persisted custom base URL overrides for built-in direct sites.
  Future<Map<String, String>> loadDirectSiteOverrides() async {
    try {
      final raw = await _store?.read(_directOverridesKey);
      _directSiteOverrides.clear();
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final normalized =
                normalizeCustomMirrorUrl(entry.value?.toString() ?? '');
            if (normalized != null && directSiteUrls.containsKey(entry.key)) {
              _directSiteOverrides[entry.key] = normalized;
            }
          }
        }
      }
    } catch (_) {
      // Fall back to default URLs on corrupt preference.
    }
    _directOverridesLoaded = true;
    return Map<String, String>.unmodifiable(_directSiteOverrides);
  }

  /// Active base URL for a built-in direct site, respecting user overrides.
  String effectiveDirectSiteUrl(String siteKey) {
    return _directSiteOverrides[siteKey] ?? directSiteUrls[siteKey] ?? '';
  }

  /// Active host name for display in Settings / Mirror Nodes UI.
  String effectiveDirectSiteHost(String siteKey) {
    final url = effectiveDirectSiteUrl(siteKey);
    return Uri.tryParse(url)?.host ?? url;
  }

  /// True when the user configured a custom domain override for [siteKey].
  bool hasDirectSiteOverride(String siteKey) =>
      _directSiteOverrides.containsKey(siteKey);

  /// Saves or clears (when [rawUrl] is null/empty) a custom domain override for
  /// a built-in direct site (`haodoo`, `kgbook`, `ixdzs8`, `yabook`).
  Future<String?> setDirectSiteOverride(String siteKey, String? rawUrl) async {
    if (!directSiteUrls.containsKey(siteKey)) return null;
    if (!_directOverridesLoaded) {
      await loadDirectSiteOverrides();
    }
    final trimmed = rawUrl?.trim() ?? '';
    if (trimmed.isEmpty) {
      _directSiteOverrides.remove(siteKey);
      _directProbeResults.remove(siteKey);
      await _store?.write(_directOverridesKey, jsonEncode(_directSiteOverrides));
      _notifyStatusChanged();
      return directSiteUrls[siteKey];
    }
    final normalized = normalizeCustomMirrorUrl(trimmed);
    if (normalized == null) return null;
    _directSiteOverrides[siteKey] = normalized;
    _directProbeResults.remove(siteKey);
    await _store?.write(_directOverridesKey, jsonEncode(_directSiteOverrides));
    _notifyStatusChanged();
    return normalized;
  }

  /// Verified multi-node pools for direct sites that expose equivalent mirrors.
  static const Map<String, List<String>> directSiteMirrorPools = {
    'copymanga': [
      'https://api.mangacopy.com',
      'https://api.copy202601.com',
      'https://api.2026copy.com',
    ],
    'haodoo': [
      'https://www.haodoo.net',
      'https://haodoo.net',
    ],
    'xbiqugeInfo': [
      'https://www.xbiquge.info',
      'https://www.d8zw.com',
      'https://www.fsshu.com',
    ],
  };

  /// Per-host probe results for multi-node direct sites (e.g. `copymanga`).
  final Map<String, ProbeResult> _directPoolProbeResults = {};

  ProbeResult? directPoolProbeResultFor(String siteKey, String url) =>
      _directPoolProbeResults['$siteKey:${_authorityKey(url)}'];

  /// Effective ordered URLs for a direct site (custom override first, then presets).
  List<String> effectiveDirectSiteUrls(String siteKey) {
    final override = _directSiteOverrides[siteKey];
    final pool = directSiteMirrorPools[siteKey];
    if (pool == null || pool.isEmpty) {
      final single = effectiveDirectSiteUrl(siteKey);
      return single.isEmpty ? const [] : [single];
    }
    return [
      if (override != null && override.isNotEmpty) override,
      for (final u in pool)
        if (u != override) u,
    ];
  }

  /// Probes a single built-in direct source (all nodes in its pool if it has
  /// multiple equivalent mirrors, caching the fastest reachable as primary).
  Future<ProbeResult> probeDirectSite(String siteKey) {
    final inFlight = _inFlightDirectProbes[siteKey];
    if (inFlight != null) return inFlight;

    final urls = effectiveDirectSiteUrls(siteKey);
    if (urls.isEmpty) {
      return Future.value(ProbeResult(
        url: '',
        host: siteKey,
        status: ProbeStatus.dnsOrNetworkError,
        reachable: false,
        errorSummary: 'Unknown direct site: $siteKey',
        probedAt: DateTime.now(),
      ));
    }

    _probingDirect.add(siteKey);
    _notifyStatusChanged();
    late final Future<ProbeResult> future;
    future = () async {
      try {
        ProbeResult? best;
        for (final baseUrl in urls) {
          final origin = baseUrl.replaceAll(RegExp(r'/+$'), '');
          final probeUrl = siteKey == 'copymanga'
              ? '$origin/api/v3/books?limit=1'
              : siteKey == 'wenku8'
                  ? '$origin/api/books?page=1&limit=1'
                  : baseUrl;
          var result = await _prober.probeGeneric(probeUrl);
          if (!result.reachable &&
              siteKey == 'novelia' &&
              WebviewChallengeSolver.isSupported &&
              WebviewChallengeSolver.guiEnabled) {
            final sw = Stopwatch()..start();
            final origin = baseUrl.replaceAll(RegExp(r'/+$'), '');
            final raw = await WebviewChallengeSolver.fetchTextHeadless(
              '$origin/api/wenku?page=0&pageSize=1&level=0',
              timeout: const Duration(seconds: 10),
            );
            sw.stop();
            if (raw != null && raw.contains('"items"')) {
              result = ProbeResult(
                url: baseUrl,
                host: Uri.tryParse(baseUrl)?.host ?? baseUrl,
                status: ProbeStatus.reachable,
                reachable: true,
                finalOrigin: origin,
                httpStatus: 200,
                latencyMs: sw.elapsedMilliseconds,
                probedAt: DateTime.now(),
              );
            }
          }
          _directPoolProbeResults['$siteKey:${_authorityKey(baseUrl)}'] = result;
          if (best == null) {
            best = result;
          } else if (result.reachable && !best.reachable) {
            best = result;
          } else if (result.reachable &&
              best.reachable &&
              (result.latencyMs ?? 1 << 30) < (best.latencyMs ?? 1 << 30)) {
            best = result;
          }
        }
        final finalBest = best!;
        _directProbeResults[siteKey] = finalBest;
        return finalBest;
      } finally {
        if (identical(_inFlightDirectProbes[siteKey], future)) {
          _inFlightDirectProbes.remove(siteKey);
        }
        _probingDirect.remove(siteKey);
        _notifyStatusChanged();
      }
    }();
    _inFlightDirectProbes[siteKey] = future;
    return future;
  }

  /// Probes built-in direct Chinese ebook sources (Haodoo, KGbook) concurrently
  /// and caches their latest local probe results.
  Future<Map<String, ProbeResult>> probeDirectSites() async {
    final keys = directSiteUrls.keys.toList(growable: false);
    final results = await Future.wait([
      for (final key in keys) probeDirectSite(key),
    ]);
    return {
      for (var i = 0; i < keys.length; i++) keys[i]: results[i],
    };
  }

  /// Records that the user manually solved an interactive shield/CAPTCHA for
  /// [mirrorUrl] in the visible WebView, clearing any circuit break and
  /// promoting the mirror as locally reachable.
  void markManualVerified(
    MirrorService service,
    String mirrorUrl, {
    String? finalOrigin,
  }) {
    final authority = _authorityKey(mirrorUrl);
    if (authority.isEmpty) return;
    final key = _probeKey(service, authority);
    final previous = _probeResults[key];
    _probeResults[key] = ProbeResult(
      url: previous?.url ?? mirrorUrl,
      host: previous?.host ?? authority,
      status: ProbeStatus.reachable,
      reachable: true,
      finalOrigin: finalOrigin ?? previous?.finalOrigin ?? mirrorUrl,
      discoveredDomains: previous?.discoveredDomains ?? const [],
      latencyMs: 0,
      httpStatus: 200,
      probedAt: DateTime.now(),
    );
    _breaker.recordSuccess(service, authority);
    unawaited(_recordWorkingHost(service, authority));
    _notifyStatusChanged();
  }

  Future<Map<String, ProbeResult>> probeService(
    MirrorService service, {
    bool forceCatalogue = false,
  }) {
    final inFlight = _inFlightServiceProbes[service];
    if (inFlight != null && !forceCatalogue) return inFlight;

    _probingServices.add(service);
    _notifyStatusChanged();
    late final Future<Map<String, ProbeResult>> future;
    future = () async {
      try {
        final customList = await customMirrors(service);
        final catalogueSites =
            await _catalogue.sites(service, force: forceCatalogue);
        final lastWorking = await lastWorkingHosts(service);
        final lastWorkingRank = <String, int>{
          for (var i = 0; i < lastWorking.length; i++) lastWorking[i]: i,
        };

        final seen = <String>{};
        final customSites = <SlumSite>[];
        final lastWorkingSites = <SlumSite>[];
        final otherSites = <SlumSite>[];

        for (final c in customList) {
          final key = mirrorAuthorityForUrl(c.url, fallbackHost: c.host);
          if (seen.add(key)) customSites.add(c.toSlumSite());
        }
        for (final s in catalogueSites) {
          if (s.isDown) continue;
          final key = mirrorAuthorityForUrl(s.url, fallbackHost: s.host);
          if (!seen.add(key)) continue;
          if (lastWorkingRank.containsKey(key)) {
            lastWorkingSites.add(s);
          } else {
            otherSites.add(s);
          }
        }
        lastWorkingSites.sort((a, b) {
          final keyA = mirrorAuthorityForUrl(a.url, fallbackHost: a.host);
          final keyB = mirrorAuthorityForUrl(b.url, fallbackHost: b.host);
          return (lastWorkingRank[keyA] ?? 1 << 30)
              .compareTo(lastWorkingRank[keyB] ?? 1 << 30);
        });
        final orderedToProbe = <SlumSite>[
          ...customSites,
          ...lastWorkingSites,
          ...SlumCatalogue.sortAuto(otherSites),
        ];

        final batch = await _prober.probeBatch(
          service,
          orderedToProbe,
          onResult: (key, result) {
            _probeResults[_probeKey(service, key)] = result;
          },
        );
        _completedProbes.add(service);
        final reachableEntries = batch.entries
            .where((entry) => entry.value.reachable)
            .toList()
          ..sort((a, b) {
            final byLatency = (a.value.latencyMs ?? 1 << 30)
                .compareTo(b.value.latencyMs ?? 1 << 30);
            if (byLatency != 0) return byLatency;
            return a.key.compareTo(b.key);
          });
        if (reachableEntries.isNotEmpty) {
          await _saveWorkingHosts(
            service,
            [for (final entry in reachableEntries) entry.key],
          );
        }
        return batch;
      } finally {
        if (identical(_inFlightServiceProbes[service], future)) {
          _inFlightServiceProbes.remove(service);
        }
        _probingServices.remove(service);
        _notifyStatusChanged();
      }
    }();
    _inFlightServiceProbes[service] = future;
    return future;
  }

  Future<void> probeAll({bool forceCatalogue = false}) async {
    await Future.wait([
      for (final service in MirrorService.values)
        probeService(service, forceCatalogue: forceCatalogue),
      probeDirectSites(),
    ]);
  }

  // ------------------------------------------------------------------
  // The mirror list itself.
  // ------------------------------------------------------------------

  /// Cached mirror views for [service] without performing network requests.
  Future<List<InstanceView>> cachedInstances(MirrorService service) {
    return _buildInstanceViews(service, _catalogue.cachedSites(service));
  }

  /// Every mirror of [service] in display order, including down, blocked,
  /// circuit-open, and disabled ones.
  ///
  /// Custom mirrors always keep highest priority and are never downgraded.
  Future<List<InstanceView>> instances(MirrorService service,
      {bool force = false}) async {
    final catalogueSites = await _catalogue.sites(service, force: force);
    return _buildInstanceViews(service, catalogueSites);
  }

  Future<List<InstanceView>> _buildInstanceViews(
    MirrorService service,
    List<SlumSite> catalogueSites,
  ) async {
    final customList = await customMirrors(service);
    final customByKey = {
      for (final c in customList)
        mirrorAuthorityForUrl(c.url, fallbackHost: c.host): c,
    };

    final nonCustomSites = <SlumSite>[
      for (final site in catalogueSites)
        if (!customByKey.containsKey(
            mirrorAuthorityForUrl(site.url, fallbackHost: site.host)))
          _applyProbeMetadata(service, site),
    ];

    await _ensureLastWorkingLoaded();
    final lastWorking = _cachedLastWorking[service.name] ?? const [];
    final sortedNonCustom = _sortAutoWithHealth(
      service,
      nonCustomSites,
      lastWorking: lastWorking,
    );
    final orderedAll = <SlumSite>[
      for (final c in customList) _applyProbeMetadata(service, c.toSlumSite()),
      ...sortedNonCustom,
    ];

    final auto = await isAutoMode();
    final List<SlumSite> finalOrder;
    if (auto) {
      finalOrder = orderedAll;
    } else {
      final pinned = await manualOrder(service);
      final byKey = {
        for (final site in orderedAll)
          mirrorAuthorityForUrl(site.url, fallbackHost: site.host): site,
      };
      final result = <SlumSite>[];
      // Custom mirrors stay above non-custom items unless manually reordered.
      for (final host in pinned) {
        final site = byKey.remove(host.toLowerCase()) ??
            byKey.entries
                .where((e) => e.value.host.toLowerCase() == host.toLowerCase())
                .map((e) => e.value)
                .firstOrNull;
        if (site != null) {
          byKey.remove(mirrorAuthorityForUrl(site.url, fallbackHost: site.host));
          result.add(site);
        }
      }
      // Put any unpinned custom mirrors ahead of remaining catalogue items.
      final remainingCustom = <SlumSite>[];
      final remainingCatalogue = <SlumSite>[];
      for (final site in byKey.values) {
        if (customByKey.containsKey(
            mirrorAuthorityForUrl(site.url, fallbackHost: site.host))) {
          remainingCustom.add(site);
        } else {
          remainingCatalogue.add(site);
        }
      }
      finalOrder = [...remainingCustom, ...result, ...remainingCatalogue];
    }

    final disabled = await disabledHosts(service);
    return [
      for (final site in finalOrder)
        InstanceView(
          site: site,
          // The user's own switch; down mirrors are masked by the UI and
          // by enabledUrls, not by this flag.
          enabled: !disabled.contains(site.host),
          isCustom: customByKey.containsKey(
              mirrorAuthorityForUrl(site.url, fallbackHost: site.host)),
          probeResult: probeResultFor(service, site.url),
          isCircuitOpen: !customByKey.containsKey(
                  mirrorAuthorityForUrl(site.url, fallbackHost: site.host)) &&
              _breaker.isOpen(
                service,
                mirrorAuthorityForUrl(site.url, fallbackHost: site.host),
              ),
        ),
    ];
  }

  SlumSite _applyProbeMetadata(MirrorService service, SlumSite site) {
    final probe = probeResultFor(service, site.url);
    if (probe == null || !probe.reachable || probe.latencyMs == null) {
      return site;
    }
    return SlumSite(
      service: site.service,
      url: site.url,
      host: site.host,
      status: site.status == SlumStatus.unknown ? SlumStatus.up : site.status,
      protection: site.protection,
      httpStatus: probe.httpStatus ?? site.httpStatus,
      latencyMs: probe.latencyMs,
    );
  }

  List<SlumSite> _sortAutoWithHealth(
    MirrorService service,
    List<SlumSite> sites, {
    List<String> lastWorking = const [],
  }) {
    final verifiedHealthy = <SlumSite>[];
    final challengeOrUntested = <SlumSite>[];
    final firewallBlocked = <SlumSite>[];
    final unhealthyOrDown = <SlumSite>[];

    for (final site in sites) {
      final key = mirrorAuthorityForUrl(site.url, fallbackHost: site.host);
      final isOpen = _breaker.isOpen(service, key);
      final probe = probeResultFor(service, site.url);
      final locallyBad = probe?.isUnreachableLocally ?? false;

      if (site.isDown || isOpen || locallyBad) {
        unhealthyOrDown.add(site);
      } else if (probe != null && probe.reachable) {
        verifiedHealthy.add(site);
      } else if (probe != null && probe.isFirewallBlocked) {
        firewallBlocked.add(site);
      } else {
        challengeOrUntested.add(site);
      }
    }

    // Locally verified reachable mirrors sort primarily by local latency so an
    // overseas open-slum "protected" tag does not penalize a fast reachable host.
    verifiedHealthy.sort((a, b) {
      final byLatency =
          (a.latencyMs ?? 1 << 30).compareTo(b.latencyMs ?? 1 << 30);
      if (byLatency != 0) return byLatency;
      return a.host.compareTo(b.host);
    });

    final lastWorkingRank = <String, int>{
      for (var i = 0; i < lastWorking.length; i++) lastWorking[i]: i,
    };
    final sortedChallengeOrUntested =
        SlumCatalogue.sortAuto(challengeOrUntested);
    final priorWorking = <SlumSite>[];
    final remainingChallenge = <SlumSite>[];
    for (final site in sortedChallengeOrUntested) {
      final key = mirrorAuthorityForUrl(site.url, fallbackHost: site.host);
      if (lastWorkingRank.containsKey(key)) {
        priorWorking.add(site);
      } else {
        remainingChallenge.add(site);
      }
    }
    priorWorking.sort((a, b) {
      final keyA = mirrorAuthorityForUrl(a.url, fallbackHost: a.host);
      final keyB = mirrorAuthorityForUrl(b.url, fallbackHost: b.host);
      return (lastWorkingRank[keyA] ?? 1 << 30)
          .compareTo(lastWorkingRank[keyB] ?? 1 << 30);
    });

    return [
      ...verifiedHealthy,
      ...priorWorking,
      ...remainingChallenge,
      ...SlumCatalogue.sortAuto(firewallBlocked),
      ...SlumCatalogue.sortAuto(unhealthyOrDown),
    ];
  }

  /// The mirror URLs a provider may actually request, best first.
  ///
  /// Excludes:
  ///  * mirrors SLUM reports DOWN (unless added as a custom mirror);
  ///  * mirrors tripped by the circuit breaker or marked unreachable locally;
  ///  * mirrors the user switched off;
  ///  * mirrors whose protection is browser-only while the caller asked
  ///    for headless-only ([headlessOnly]).
  ///
  /// Firewall-blocked (517) mirrors are omitted whenever healthier candidates
  /// exist, and included only as last-resort WebView candidates on mobile.
  Future<List<String>> enabledUrls(MirrorService service,
      {bool force = false, bool headlessOnly = false}) async {
    final views = await instances(service, force: force);
    final primaryUrls = <String>[];
    final firewallFallbackUrls = <String>[];
    final seen = <String>{};
    for (final view in views) {
      if (!view.enabled) continue;
      if (view.isCustom) {
        if (!headlessOnly || view.site.protection.solvableHeadless) {
          final target = view.effectiveUrl;
          if (seen.add(target)) primaryUrls.add(target);
        }
        continue;
      }
      if (!view.site.isAttemptable) continue;
      if (view.isCircuitOpen || view.isLocallyUnreachable) continue;

      if (view.isFirewallBlocked) {
        if (!headlessOnly) {
          final target = view.effectiveUrl;
          if (seen.add(target)) firewallFallbackUrls.add(target);
        }
        continue;
      }

      final allowsHeadless = view.site.protection.solvableHeadless ||
          (view.needsChallenge && view.probeResult?.httpStatus == 503);
      if (headlessOnly && !allowsHeadless) continue;

      final target = view.effectiveUrl;
      if (seen.add(target)) primaryUrls.add(target);
    }

    if (primaryUrls.isNotEmpty || headlessOnly) {
      return primaryUrls;
    }
    return firewallFallbackUrls;
  }

  /// Refreshes from mirror catalogues and reports what changed.
  Future<MirrorRefreshResult> refresh() async {
    final before = await _catalogue.fetchAll();
    final after = await _catalogue.fetchAll(force: true);
    if (_autoProbeOnRefresh && _catalogue.lastFetchSucceeded) {
      await probeAll();
    }

    final changes = <String>[];
    for (final service in MirrorService.values) {
      final oldHosts = (before[service] ?? const []).map((s) => s.host).toSet();
      final newHosts = (after[service] ?? const []).map((s) => s.host).toSet();
      for (final host in newHosts.difference(oldHosts)) {
        changes.add('+ $host (${service.name})');
      }
      for (final host in oldHosts.difference(newHosts)) {
        changes.add('- $host (${service.name})');
      }
    }
    _logger.info('Mirror list refreshed from open-slum.org',
        tag: 'InstanceManager', metadata: {'changes': changes.length});
    return MirrorRefreshResult(
      changes: changes,
      hasMirrorList: _catalogue.lastFetchSucceeded,
    );
  }

  /// Warms the catalogue and local probes at startup. Never throws.
  Future<void> refreshOnStartup() async {
    try {
      await _catalogue.restore();
      await _catalogue.fetchAll();
      if (_autoProbeOnRefresh) {
        if (_catalogue.lastFetchSucceeded) {
          await probeAll();
        } else {
          await probeDirectSites();
        }
      }
    } catch (e) {
      _logger.warning('Startup mirror refresh failed',
          tag: 'InstanceManager', error: e);
    }
  }
}
