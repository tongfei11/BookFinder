// Project imports:
import 'package:openlib/services/annas_archieve.dart';

/// Live search lifecycle of one search provider during a streaming search.
enum ProviderSearchPhase {
  idle,
  searching,
  completed,
  failed,
  rateLimited,
  challengeRequired,
}

/// Snapshot of a single provider's search progress/result.
class ProviderSearchStatus {
  const ProviderSearchStatus({
    required this.providerId,
    required this.displayName,
    required this.phase,
    this.resultCount = 0,
    this.error,
    this.retryAfter,
    this.blockedUrl,
  });

  final String providerId;
  final String displayName;
  final ProviderSearchPhase phase;
  final int resultCount;
  final Object? error;
  final Duration? retryAfter;
  final String? blockedUrl;

  bool get isDone =>
      phase == ProviderSearchPhase.completed ||
      phase == ProviderSearchPhase.failed ||
      phase == ProviderSearchPhase.rateLimited ||
      phase == ProviderSearchPhase.challengeRequired;
}

/// Incremental update emitted by `SearchManager.searchStream`.
class SearchStreamUpdate {
  const SearchStreamUpdate({
    required this.books,
    required this.providerStatuses,
    required this.failedProviders,
    required this.isComplete,
    this.resultSource = '',
    this.usedAlternateScriptQuery,
  });

  final List<BookData> books;
  final Map<String, ProviderSearchStatus> providerStatuses;
  final List<String> failedProviders;
  final bool isComplete;
  final String resultSource;
  final String? usedAlternateScriptQuery;
}
