/// Classified reason a Z-Library mirror refused a download request.
enum ZlibraryRefusalKind {
  dailyLimit,
  loginRequired,
  firewallBlocked517,
  rateLimited429,
  noLink,
}

ZlibraryRefusalKind classifyZlibraryRefusal(
  String? refusalText, {
  int? statusCode,
}) {
  if (statusCode == 517) {
    return ZlibraryRefusalKind.firewallBlocked517;
  }
  if (statusCode == 429) {
    return ZlibraryRefusalKind.rateLimited429;
  }

  final lower = (refusalText ?? '').toLowerCase();
  if (lower.contains('517') ||
      lower.contains('diamwall') ||
      lower.contains('firewall')) {
    return ZlibraryRefusalKind.firewallBlocked517;
  }
  if (lower.contains('429') ||
      lower.contains('too many requests') ||
      lower.contains('rate limit')) {
    return ZlibraryRefusalKind.rateLimited429;
  }
  if (lower.contains('daily limit') ||
      lower.contains('downloads from your ip') ||
      lower.contains('quota')) {
    return ZlibraryRefusalKind.dailyLimit;
  }
  if (lower.contains('sign in') ||
      lower.contains('registration') ||
      lower.contains('login')) {
    return ZlibraryRefusalKind.loginRequired;
  }
  return ZlibraryRefusalKind.noLink;
}
