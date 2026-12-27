// Flutter imports:
import 'package:flutter/foundation.dart';

// Project imports:
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/search_manager.dart';

/// Aggregated availability tier for one search provider's mirror/endpoint pool.
enum ProviderHealthLevel {
  disabled,
  reachable,
  online,
  challenge,
  unavailable,
  untested,
}

/// Non-network summary of a provider's local/catalogue mirror readiness.
@immutable
class ProviderMirrorSummary {
  const ProviderMirrorSummary({
    required this.providerId,
    required this.level,
    this.totalMirrors = 0,
    this.reachableMirrors = 0,
    this.challengeMirrors = 0,
    this.onlineMirrors = 0,
    this.bestLatencyMs,
    this.host,
  });

  final SearchProviderId providerId;
  final ProviderHealthLevel level;
  final int totalMirrors;
  final int reachableMirrors;
  final int challengeMirrors;
  final int onlineMirrors;
  final int? bestLatencyMs;
  final String? host;

  /// Summarizes mirror instances for SLUM-backed providers (`Anna's Archive`,
  /// `Library Genesis`, `Z-Library`).
  factory ProviderMirrorSummary.fromInstances(
    SearchProviderId id,
    List<InstanceView> views, {
    bool probeCompleted = false,
  }) {
    if (views.isEmpty) {
      return ProviderMirrorSummary(
        providerId: id,
        level: probeCompleted
            ? ProviderHealthLevel.unavailable
            : ProviderHealthLevel.untested,
      );
    }

    var reachable = 0;
    var challenge = 0;
    var online = 0;
    int? bestLatency;

    for (final view in views) {
      if (!view.enabled || view.isDown || view.isCircuitOpen) continue;
      if (view.probeResult?.reachable == true) {
        reachable++;
        final latency = view.probeResult?.latencyMs ?? view.site.latencyMs;
        if (latency != null && latency > 0) {
          if (bestLatency == null || latency < bestLatency) {
            bestLatency = latency;
          }
        }
        continue;
      }
      if (view.isLocallyUnreachable) continue;

      if (view.needsChallenge || view.site.status == SlumStatus.protected) {
        challenge++;
        online++;
      } else if (!view.isFirewallBlocked) {
        online++;
      }
    }

    final ProviderHealthLevel level;
    if (reachable > 0) {
      level = ProviderHealthLevel.reachable;
    } else if (challenge > 0) {
      level = ProviderHealthLevel.challenge;
    } else if (online > 0) {
      level = ProviderHealthLevel.online;
    } else {
      level = ProviderHealthLevel.unavailable;
    }

    return ProviderMirrorSummary(
      providerId: id,
      level: level,
      totalMirrors: views.length,
      reachableMirrors: reachable,
      challengeMirrors: challenge,
      onlineMirrors: online,
      bestLatencyMs: bestLatency,
    );
  }

  /// Summarizes a direct non-SLUM source (`Haodoo`, `KGbook`) from its local probe.
  factory ProviderMirrorSummary.fromDirectProbe(
    SearchProviderId id,
    String host,
    ProbeResult? probe,
  ) {
    if (probe == null) {
      return ProviderMirrorSummary(
        providerId: id,
        level: ProviderHealthLevel.untested,
        totalMirrors: 1,
        host: host,
      );
    }
    if (probe.reachable) {
      final latency = probe.latencyMs;
      return ProviderMirrorSummary(
        providerId: id,
        level: ProviderHealthLevel.reachable,
        totalMirrors: 1,
        reachableMirrors: 1,
        onlineMirrors: 1,
        bestLatencyMs: (latency != null && latency > 0) ? latency : null,
        host: host,
      );
    }
    if (probe.needsChallenge) {
      return ProviderMirrorSummary(
        providerId: id,
        level: ProviderHealthLevel.challenge,
        totalMirrors: 1,
        challengeMirrors: 1,
        onlineMirrors: 1,
        host: host,
      );
    }
    return ProviderMirrorSummary(
      providerId: id,
      level: ProviderHealthLevel.unavailable,
      totalMirrors: 1,
      host: host,
    );
  }

  ProviderMirrorSummary copyWith({ProviderHealthLevel? level}) {
    return ProviderMirrorSummary(
      providerId: providerId,
      level: level ?? this.level,
      totalMirrors: totalMirrors,
      reachableMirrors: reachableMirrors,
      challengeMirrors: challengeMirrors,
      onlineMirrors: onlineMirrors,
      bestLatencyMs: bestLatencyMs,
      host: host,
    );
  }
}
