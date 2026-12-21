// Project imports:
import 'package:openlib/core/slum.dart';

/// Returns lowercase `host`, or `host:port` when [url] uses a non-default port.
String mirrorAuthorityForUrl(String url, {String fallbackHost = ''}) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) {
    return fallbackHost.toLowerCase();
  }
  final scheme = uri.scheme.toLowerCase();
  final host = uri.host.toLowerCase();
  final hasCustomPort = uri.hasPort &&
      !((scheme == 'https' && uri.port == 443) ||
          (scheme == 'http' && uri.port == 80));
  return hasCustomPort ? '$host:${uri.port}' : host;
}

/// Normalizes a user-entered custom mirror URL.
///
/// Accepts bare hosts (defaults to `https://`), `http://`, or `https://`.
/// Strips paths/query/fragment to scheme + authority (including non-default port)
/// and returns null if the input does not yield a valid host.
String? normalizeCustomMirrorUrl(String raw) {
  var candidate = raw.trim();
  if (candidate.isEmpty) return null;

  if (!candidate.contains('://')) {
    candidate = 'https://$candidate';
  }

  final uri = Uri.tryParse(candidate);
  if (uri == null || uri.host.isEmpty) return null;

  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;

  final portSuffix = uri.hasPort &&
          !((scheme == 'https' && uri.port == 443) ||
              (scheme == 'http' && uri.port == 80))
      ? ':${uri.port}'
      : '';
  return '$scheme://${uri.host.toLowerCase()}$portSuffix';
}

/// User-pinned custom mirror entry.
///
/// Custom mirrors have the highest scheduling priority and are never
/// automatically downgraded or circuit-tripped.
class CustomMirror {
  const CustomMirror({
    required this.service,
    required this.url,
    required this.host,
    this.enabled = true,
    required this.addedAt,
  });

  final MirrorService service;
  final String url;
  final String host;
  final bool enabled;
  final DateTime addedAt;

  CustomMirror copyWith({
    bool? enabled,
    String? url,
    String? host,
  }) {
    return CustomMirror(
      service: service,
      url: url ?? this.url,
      host: host ?? this.host,
      enabled: enabled ?? this.enabled,
      addedAt: addedAt,
    );
  }

  SlumSite toSlumSite() {
    return SlumSite(
      service: service,
      url: url,
      host: host,
      status: SlumStatus.up,
      protection: Protection.none,
    );
  }

  Map<String, dynamic> toJson() => {
        'service': service.name,
        'url': url,
        'host': host,
        'enabled': enabled,
        'addedAt': addedAt.toIso8601String(),
      };

  static CustomMirror? fromJson(Map<String, dynamic> json) {
    final serviceName = json['service'] as String?;
    MirrorService? service;
    for (final s in MirrorService.values) {
      if (s.name == serviceName) {
        service = s;
        break;
      }
    }
    if (service == null) return null;

    final url = normalizeCustomMirrorUrl(json['url'] as String? ?? '');
    if (url == null) return null;

    final host = (json['host'] as String?)?.toLowerCase().trim() ??
        Uri.parse(url).host.toLowerCase();
    final enabled = json['enabled'] as bool? ?? true;
    final addedAt = DateTime.tryParse(json['addedAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);

    return CustomMirror(
      service: service,
      url: url,
      host: host,
      enabled: enabled,
      addedAt: addedAt,
    );
  }
}
