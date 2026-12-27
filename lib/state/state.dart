import 'package:openlib/core/book_language.dart';
// Dart imports:
import 'dart:io';
import 'dart:ui' as ui;

// Flutter imports:
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/account/secure_credential_store.dart';
import 'package:openlib/bookfinder/account/zlib_account_service.dart';
import 'package:openlib/bookfinder/downloads/chapter_update_service.dart';
import 'package:openlib/bookfinder/mirrors/provider_mirror_summary.dart';
import 'package:openlib/bookfinder/recommendations/locale_recommendations.dart';
// NOTE: These imports are crucial and must exist in your project structure.
import 'package:openlib/core/book_models.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/l10n/locale_resolution.dart';
import 'package:openlib/services/book_detail_routing.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/reader_apps.dart';
import 'package:openlib/services/libgen_service.dart';
import 'package:openlib/services/network_error.dart';
import 'package:openlib/services/search_manager.dart';
import 'package:openlib/services/files.dart';
import 'package:openlib/services/open_library.dart';
import 'package:openlib/services/goodreads.dart';
import 'package:openlib/services/instance_manager.dart';
import 'package:openlib/services/library_history_manifest.dart';
import 'package:openlib/services/library_organization.dart';
import 'package:openlib/services/download_manager.dart';
// Assuming OpenLibrary, Goodreads, PenguinRandomHouse, BookDigits, and SubCategoriesTypeList are defined
// or are simple placeholder services/models that work as intended.

MyLibraryDb dataBase = MyLibraryDb.instance;

// ====================================================================
// DROPDOWN/FILTER MAPPING DATA
// ====================================================================

Map<String, String> typeValues = {
  'All': '',
  'Light Novel': 'light_novel',
  'Web Novel': 'web_novel',
  'Published Books': 'book_published',
};

Map<String, String> sortValues = {
  'Most Relevant': '',
  'Newest': 'newest',
  'Oldest': 'oldest',
  'Largest': 'largest',
  'Smallest': 'smallest',
};

List<String> fileType = ["All", "Epub", "TXT", "PDF"];

// Language filter values (display name: code)
Map<String, String> languageValues = {
  'All': '',
  for (final language in bookLanguageNames.entries)
    language.value: language.key,
};

// Year filter values for publishing year range
List<String> yearValues = [
  "All",
  "2025",
  "2024",
  "2023",
  "2022",
  "2021",
  "2020",
  "2019",
  "2018",
  "2017",
  "2016",
  "2015",
  "2010-2014",
  "2005-2009",
  "2000-2004",
  "1990-1999",
  "1980-1989",
  "Before 1980",
];

// ====================================================================
// ENUMS AND DATA CLASSES
// ====================================================================

class FileName {
  final String md5;
  final String format;
  final String? fileName;

  FileName({required this.md5, required this.format, this.fileName});
}

// ====================================================================
// UI AND SIMPLE STATE PROVIDERS
// ====================================================================

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(super.state);

  Future<void> setTheme(ThemeMode mode) async {
    state = mode;

    // Save to DB
    String pref = 'system';
    if (mode == ThemeMode.light) pref = 'light';
    if (mode == ThemeMode.dark) pref = 'dark';
    await MyLibraryDb.instance.savePreference('themeMode', pref);

    updateSystemUi(mode);
  }

  static void updateSystemUi(ThemeMode mode) {
    if (Platform.isAndroid) {
      bool isDark = mode == ThemeMode.dark;
      if (mode == ThemeMode.system) {
        isDark = ui.PlatformDispatcher.instance.platformBrightness ==
            Brightness.dark;
      }
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
        systemNavigationBarColor:
            isDark ? const Color(0xFF1A1C20) : const Color(0xFFF0F4F8),
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ));
    }
  }

  static Future<ThemeMode> getInitialTheme() async {
    try {
      MyLibraryDb dataBase = MyLibraryDb.instance;
      // Check for new theme mode preference
      var themePref =
          await dataBase.getPreference('themeMode').catchError((e) => null);
      if (themePref != null && themePref is String) {
        if (themePref == 'light') return ThemeMode.light;
        if (themePref == 'dark') return ThemeMode.dark;
        return ThemeMode.system;
      } else {
        // Fallback to legacy darkMode preference
        var legacyDark =
            await dataBase.getPreference('darkMode').catchError((e) => null);
        if (legacyDark != null) {
          return (legacyDark == 0) ? ThemeMode.light : ThemeMode.dark;
        }
      }
    } catch (e) {
      // Ignore
    }
    return ThemeMode.system;
  }
}

final selectedIndexProvider = StateProvider<int>((ref) => 0);
final homePageSelectedIndexProvider = StateProvider<int>((ref) => 0);
final rankingsSelectedIndexProvider = StateProvider<int>((ref) => 0);
final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier(ThemeMode.light);
});

/// App language override: null follows the system locale; a value
/// pins the app to that locale. Persisted as the 'locale' preference.
final localeOverrideProvider = StateProvider<Locale?>((ref) => null);

// Search Filter States
final selectedTypeState = StateProvider<String>((ref) => "All");
final selectedSortState = StateProvider<String>((ref) => "Most Relevant");
final selectedFileTypeState = StateProvider<String>((ref) => "All");
final selectedLanguageState = StateProvider<String>((ref) => "All");
final selectedYearState = StateProvider<String>((ref) => "All");
final searchQueryProvider = StateProvider<String>((ref) => "");

// Advanced (metadata) search fields from the expandable panel. Empty
// strings mean "not filtering on this field".
final searchAuthorProvider = StateProvider<String>((ref) => "");
final searchPublisherProvider = StateProvider<String>((ref) => "");
// Search options
final enableFiltersState = StateProvider<bool>((ref) => true);
final syncTraditionalSimplifiedProvider = StateProvider<bool>((ref) => true);

// E-Ink & Display adaptation state
final einkModeProvider = StateProvider<bool>((ref) => false);
final lowSpecModeProvider = StateProvider<bool>((ref) => false);
final reduceAnimationsProvider = StateProvider<bool>((ref) => false);
final einkHideCoversProvider = StateProvider<bool>((ref) => false);
final deviceTotalRamBytesProvider = StateProvider<int?>((ref) => null);

// Z-Library account & quota state
final zlibAccountServiceProvider = Provider<ZlibraryAccountService>(
  (ref) => ZlibraryAccountService.instance,
);

final zlibCredentialsProvider = FutureProvider<ZlibraryCredentials?>((ref) async {
  return ref.watch(zlibAccountServiceProvider).loadCredentials();
});

class ZlibraryQuotaNotifier extends StateNotifier<AsyncValue<ZlibraryQuota?>> {
  ZlibraryQuotaNotifier(this._service, {bool autoLoad = true})
      : super(const AsyncValue.loading()) {
    if (autoLoad) _loadInitial();
  }

  final ZlibraryAccountService _service;

  Future<void> _loadInitial() async {
    final creds = await _service.loadCredentials();
    if (creds == null) {
      if (mounted) state = const AsyncValue.data(null);
      return;
    }
    final cached = await _service.loadCachedQuota(expectedUserId: creds.userId);
    if (mounted) state = AsyncValue.data(cached);
  }

  Future<ZlibraryQuota?> refresh({String? origin}) async {
    final creds = await _service.loadCredentials();
    if (creds == null) {
      if (mounted) state = const AsyncValue.data(null);
      return null;
    }
    final previous = state.valueOrNull;
    if (previous != null && previous.userId == creds.userId && mounted) {
      state = AsyncValue.data(previous.copyWith(stale: true));
    }
    final fresh = await _service.refreshQuota(origin: origin);
    if (mounted) state = AsyncValue.data(fresh);
    return fresh;
  }

  void setQuota(ZlibraryQuota? quota) {
    if (mounted) state = AsyncValue.data(quota);
  }

  void clear() {
    if (mounted) state = const AsyncValue.data(null);
  }
}

final zlibQuotaProvider =
    StateNotifierProvider<ZlibraryQuotaNotifier, AsyncValue<ZlibraryQuota?>>(
        (ref) {
  return ZlibraryQuotaNotifier(ref.watch(zlibAccountServiceProvider));
});

// Web/Download States
final cookieProvider = StateProvider<String>((ref) => "");
final userAgentProvider = StateProvider<String>((ref) => "");
final webViewLoadingState = StateProvider.autoDispose<bool>((ref) => true);

// External Reader States
final readerPreferencesProvider =
    Provider<ReaderPreferences>((ref) => ReaderPreferences());
final readerAppsProvider = Provider<ReaderApps>((ref) => const ReaderApps());
final readerPreferenceProvider =
    FutureProvider.family<String, String>((ref, format) {
  return ref.watch(readerPreferencesProvider).read(format);
});
final installedReadersProvider = FutureProvider.family<List<ReaderApp>, String>(
    (ref, format) => ref.watch(readerAppsProvider).installedReaders(format));

// Download Settings
final showManualDownloadButtonProvider = StateProvider<bool>((ref) => false);

// DDoS challenge solving: headless (invisible) vs visible window.
// Default on - most devices clear DDoS-Guard headlessly. Devices where
// the invisible webview never finishes fall back better to a visible
// window, which the user turns on here.
final backgroundVerificationProvider = StateProvider<bool>((ref) => true);

// Mirror ordering mode. Auto (the default) follows open-slum.org's
// protection/latency priority; the user flips it to manual in
// Settings > Mirrors and orders the list by hand.
final instanceAutoModeProvider = StateProvider<bool>((ref) => true);

// Instance Management States
final instanceManagerProvider =
    Provider<InstanceManager>((ref) => InstanceManager());

// Download Manager States
final downloadManagerProvider = Provider<DownloadManager>((ref) {
  final manager = DownloadManager();
  ref.onDispose(() => manager.dispose());
  return manager;
});

final activeDownloadsProvider =
    StreamProvider<Map<String, DownloadTask>>((ref) {
  final manager = ref.watch(downloadManagerProvider);
  return manager.downloadsStream;
});

/// Bumped whenever mirror catalogues, probes, or custom nodes change.
final mirrorStatusRevisionProvider = StateProvider<int>((ref) => 0);

/// Mirrors of one service (SLUM reading + the user's enable choice), as
/// shown in Settings > Mirrors.
final serviceInstancesProvider =
    FutureProvider.family<List<InstanceView>, MirrorService>((ref, service) {
  ref.watch(mirrorStatusRevisionProvider);
  return ref.watch(instanceManagerProvider).instances(service);
});

/// Non-network summary of a provider's mirror/endpoint status for Settings.
final providerMirrorSummaryProvider = FutureProvider.family<
    ProviderMirrorSummary, SearchProviderId>((ref, id) async {
  ref.watch(mirrorStatusRevisionProvider);
  final manager = ref.watch(instanceManagerProvider);
  switch (id) {
    case SearchProviderId.libgen:
      final views = await manager.cachedInstances(MirrorService.libgen);
      return ProviderMirrorSummary.fromInstances(id, views);
    case SearchProviderId.zlibrary:
      final views = await manager.cachedInstances(MirrorService.zlibrary);
      return ProviderMirrorSummary.fromInstances(id, views);
    case SearchProviderId.welib:
      final views = await manager.cachedInstances(MirrorService.welib);
      return ProviderMirrorSummary.fromInstances(id, views);
    case SearchProviderId.haodoo:
      final host = manager.effectiveDirectSiteHost('haodoo');
      return ProviderMirrorSummary.fromDirectProbe(
        id,
        host,
        manager.directProbeResultFor('haodoo'),
      );
    case SearchProviderId.kgbook:
      final host = manager.effectiveDirectSiteHost('kgbook');
      return ProviderMirrorSummary.fromDirectProbe(
        id,
        host,
        manager.directProbeResultFor('kgbook'),
      );
    case SearchProviderId.ixdzs8:
      final host = manager.effectiveDirectSiteHost('ixdzs8');
      return ProviderMirrorSummary.fromDirectProbe(
        id,
        host,
        manager.directProbeResultFor('ixdzs8'),
      );
    case SearchProviderId.yabook:
      final host = manager.effectiveDirectSiteHost('yabook');
      return ProviderMirrorSummary.fromDirectProbe(
        id,
        host,
        manager.directProbeResultFor('yabook'),
      );
    case SearchProviderId.copymanga:
    case SearchProviderId.novelia:
    case SearchProviderId.wenku8:
    case SearchProviderId.sfacg:
    case SearchProviderId.linovelib:
    case SearchProviderId.xbiqugeInfo:
    case SearchProviderId.quanben:
    case SearchProviderId.dingdian888:
    case SearchProviderId.sudugu:
    case SearchProviderId.shuhaige:
      final key = id.name;
      final host = manager.effectiveDirectSiteHost(key);
      return ProviderMirrorSummary.fromDirectProbe(
        id,
        host,
        manager.directProbeResultFor(key),
      );
  }
});

// ====================================================================
// DERIVED (COMPUTED) STATE PROVIDERS
// ====================================================================

final getTypeValue = Provider.autoDispose<String>((ref) {
  return typeValues[ref.watch(selectedTypeState)] ?? '';
});

final getSortValue = Provider.autoDispose<String>((ref) {
  return sortValues[ref.watch(selectedSortState)] ?? '';
});

final getFileTypeValue = Provider.autoDispose<String>((ref) {
  final selectedFile = ref.watch(selectedFileTypeState);
  return selectedFile == "All" ? '' : selectedFile.toLowerCase();
});

final getLanguageValue = Provider.autoDispose<String>((ref) {
  return languageValues[ref.watch(selectedLanguageState)] ?? '';
});

final getYearValue = Provider.autoDispose<String>((ref) {
  return ref.watch(selectedYearState) == "All"
      ? ''
      : ref.watch(selectedYearState);
});

// ====================================================================
// ASYNCHRONOUS DATA (FUTURE) PROVIDERS
// ====================================================================

// Provider for Trending Books (locale-aware with domestic Chinese sources)
final trendingBooksForLocaleProvider =
    FutureProvider.family<List<TrendingBookData>, String>((ref, langCode) async {
  return fetchTrendingForLanguage(langCode);
});

final getTrendingBooks = FutureProvider<List<TrendingBookData>>((ref) async {
  final overrideLocale = ref.watch(localeOverrideProvider);
  final langCode = overrideLocale?.languageCode ??
      resolveAppLocale(
        ui.PlatformDispatcher.instance.locales,
        AppLocalizations.supportedLocales,
      ).languageCode;
  return ref.watch(trendingBooksForLocaleProvider(langCode).future);
});

// Provider for Sub Category Books (supports WeRead/Douban tags and GoodReads)
final getSubCategoryTypeList = FutureProvider.family
    .autoDispose<List<CategoryBookData>, String>((ref, url) async {
  return fetchCategoryForTag(url);
});

/// One page of search results: the query and the 1-based page number
/// ride together as the family key so page 2 of "docker" and page 1 of
/// "docker" are separate cache entries.
@immutable
class SearchPageKey {
  final String query;
  final int page;

  final SearchProviderId? source;

  const SearchPageKey(this.query, this.page, {this.source});

  @override
  bool operator ==(Object other) =>
      other is SearchPageKey &&
      other.query == query &&
      other.page == page &&
      other.source == source;

  @override
  int get hashCode => Object.hash(query, page, source);
}

// Provider for SearchManager
final searchManagerProvider = Provider<SearchManager>((ref) => SearchManager());

// Streaming search results for incremental provider rendering
final searchStreamProvider = StreamProvider.family
    .autoDispose<SearchStreamUpdate, SearchPageKey>((ref, key) async* {
  final author = ref.watch(searchAuthorProvider);
  final publisher = ref.watch(searchPublisherProvider);
  if (key.query.trim().isEmpty &&
      author.trim().isEmpty &&
      publisher.trim().isEmpty) {
    yield const SearchStreamUpdate(
      books: [],
      providerStatuses: {},
      failedProviders: [],
      isComplete: true,
    );
    return;
  }

  final manager = ref.watch(searchManagerProvider);
  final lowSpecMode = ref.watch(lowSpecModeProvider);
  final query = SearchQuery(
    text: key.query,
    content: ref.watch(getTypeValue),
    sort: ref.watch(getSortValue),
    fileType: ref.watch(getFileTypeValue),
    language: ref.watch(getLanguageValue),
    year: '',
    author: author,
    publisher: '',
    filtersEnabled: ref.watch(enableFiltersState),
    page: key.page,
    source: key.source,
    syncTraditionalSimplified:
        lowSpecMode ? false : ref.watch(syncTraditionalSimplifiedProvider),
    maxConcurrency: lowSpecMode ? 2 : null,
    emitThrottle:
        lowSpecMode ? const Duration(milliseconds: 450) : Duration.zero,
  );

  final enabledCount = (await manager.enabledProviders()).length;
  await for (final update in manager.searchStream(query)) {
    if (update.isComplete &&
        update.books.isEmpty &&
        update.failedProviders.length == enabledCount &&
        enabledCount > 0 &&
        key.source == null) {
      throw Exception(
          'All search sources are unreachable: ${update.failedProviders.join(', ')}');
    }
    yield update;
  }
});

// Provider for one page of search results across all enabled providers
final searchProvider = FutureProvider.family
    .autoDispose<List<BookData>, SearchPageKey>((ref, key) async {
  final author = ref.watch(searchAuthorProvider);
  final publisher = ref.watch(searchPublisherProvider);
  if (key.query.trim().isEmpty &&
      author.trim().isEmpty &&
      publisher.trim().isEmpty) {
    return []; // Return empty list if search query is empty
  }

  // A provider failure must not swallow results from the others: the
  // manager returns what it got and lists the stragglers by name.
  final manager = ref.watch(searchManagerProvider);
  final result = await manager.search(SearchQuery(
    text: key.query,
    content: ref.watch(getTypeValue),
    sort: ref.watch(getSortValue),
    fileType: ref.watch(getFileTypeValue),
    language: ref.watch(getLanguageValue),
    year: '',
    author: author,
    publisher: '',
    filtersEnabled: ref.watch(enableFiltersState),
    page: key.page,
    source: key.source,
    syncTraditionalSimplified: ref.watch(syncTraditionalSimplifiedProvider),
  ));
  final enabledCount = (await manager.enabledProviders()).length;
  if (result.books.isEmpty &&
      result.failedProviders.length == enabledCount &&
      enabledCount > 0) {
    // Every enabled provider failed: surface a real error. One failing
    // provider with others merely finding nothing is NOT an error - an
    // empty result from a working source is a valid "no matches".
    throw Exception('All search sources are unreachable: '
        '${result.failedProviders.join(', ')}');
  }
  return result.books;
});

// Which sources the user turned on in settings.
final searchProviderToggles = FutureProvider<Set<SearchProviderId>>(
    (ref) => SearchManager().enabledProviders());

// Provider for Book Info Details
//
// Routes by URL through routeBookDetail: LibGen URLs to LibgenService
// (ads.php?md5=), Z-Library /book/ pages to ZlibraryProvider, and
// Haodoo/KGbook to their respective providers. Unsupported URLs fail cleanly.
final bookInfoProvider =
    FutureProvider.family<BookInfoData, String>((ref, url) async {
  final route = await routeBookDetail(url);
  switch (route) {
    case BookDetailRoute.libgen:
      final data = await LibgenService().bookInfo(url);
      if (data == null) {
        throw Exception('Could not read this libgen book page');
      }
      return data;
    case BookDetailRoute.zlibrary:
      final result = await ZlibraryProvider().fetchBookInfoWithDiagnostics(url);
      if (result.data != null) return result.data!;
      throw result.error ??
          NetworkError(
            type: NetworkErrorType.unknown,
            userMessage: 'Could not read this Z-Library book page',
            solution:
                'Try switching proxy region or mirror and retry.',
            blockedUrl: url,
          );
    case BookDetailRoute.haodoo:
      final data = await HaodooProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('haodoo'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('Could not read this Haodoo book page');
      }
      return data;
    case BookDetailRoute.kgbook:
      final data = await KgbookProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('kgbook'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('Could not read this KGbook book page');
      }
      return data;
    case BookDetailRoute.welib:
      final data = await WelibProvider().bookInfo(url);
      if (data == null) {
        throw Exception('Could not read this WeLib book page');
      }
      return data;
    case BookDetailRoute.ixdzs8:
      final data = await Ixdzs8Provider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('ixdzs8'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('Could not read this Ixdzs8 book page');
      }
      return data;
    case BookDetailRoute.yabook:
      final data = await YabookProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('yabook'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('Could not read this Yabook book page');
      }
      return data;
    case BookDetailRoute.copymanga:
      final data = await CopyMangaNovelProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('copymanga'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('无法读取该 CopyManga 轻小说详情页');
      }
      return data;
    case BookDetailRoute.novelia:
      final data = await NoveliaProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('novelia'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('无法读取该轻小说机翻机器人详情页');
      }
      return data;
    case BookDetailRoute.wenku8:
      final data = await Wenku8Provider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('wenku8'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('无法读取该轻小说文库详情页');
      }
      return data;
    case BookDetailRoute.sfacg:
      final data = await SfacgProvider(
        baseUrl: InstanceManager().effectiveDirectSiteUrl('sfacg'),
      ).bookInfo(url);
      if (data == null) {
        throw Exception('无法读取该 SF轻小说详情页');
      }
      return data;
    case BookDetailRoute.webNovel:
      final data = await WebNovelHtmlProvider.fetchBookInfo(url);
      if (data == null) {
        throw Exception('无法读取该网文详情页');
      }
      return data;
    case null:
      throw Exception('Unsupported book source');
  }
});

// My Library Database Providers
final myLibraryProvider = FutureProvider((ref) async {
  void onLibraryChanged() => ref.invalidateSelf();
  DownloadManager().libraryRevision.addListener(onLibraryChanged);
  ref.onDispose(
    () => DownloadManager().libraryRevision.removeListener(onLibraryChanged),
  );
  var books = await dataBase.getAll();
  if (books.isEmpty) {
    final restored = await importLibraryHistoryManifest();
    if (restored > 0) {
      books = await dataBase.getAll();
    }
  }
  return books;
});

// ====================================================================
// LIBRARY ORGANIZATION (sorting, tags, reading status filters)
// ====================================================================

/// The library enriched with tags, reading status and file sizes -
/// the data every sort/filter view derives from.
final libraryBooksProvider = FutureProvider<List<LibraryBook>>((ref) async {
  void onLibraryChanged() => ref.invalidateSelf();
  DownloadManager().libraryRevision.addListener(onLibraryChanged);
  ref.onDispose(
    () => DownloadManager().libraryRevision.removeListener(onLibraryChanged),
  );
  var books = await dataBase.getAll();
  if (books.isEmpty) {
    final restored = await importLibraryHistoryManifest();
    if (restored > 0) {
      books = await dataBase.getAll();
    }
  }
  if (books.isEmpty) return const [];
  final tags = await dataBase.getTagsForAll();
  final positions = await dataBase.getPositionsForAll();
  final completed = await dataBase.getCompletedForAll();
  return [
    for (final book in books)
      LibraryBook(
        book: book,
        tags: tags[book.id] ?? const {},
        status: _readingStatus(
          position: positions[book.getFileName()],
          completed: completed[book.getFileName()] ?? false,
        ),
        fileSizeBytes: await _fileSizeOf(book),
      ),
  ];
});

ReadingStatus _readingStatus({String? position, required bool completed}) {
  if (completed) return ReadingStatus.completed;
  if (position == null || position.isEmpty) return ReadingStatus.unread;
  return ReadingStatus.inProgress;
}

Future<int?> _fileSizeOf(MyBook book) async {
  try {
    final path = await getFilePath(book.getFileName());
    final file = File(path);
    if (await file.exists()) return await file.length();
  } catch (_) {}
  return null;
}

/// User's chosen sort order, persisted as its stable key.
final librarySortModeProvider =
    StateProvider<LibrarySortMode>((ref) => LibrarySortMode.dateAddedDesc);

/// Active tag filters; empty set means no tag filter.
final libraryTagFilterProvider = StateProvider<Set<String>>((ref) => {});

/// Active reading-status filter; null means no status filter.
final libraryStatusFilterProvider =
    StateProvider<ReadingStatus?>((ref) => null);

/// Free-text filter over library metadata (title, author, publisher,
/// info line). Empty string means no filter.
final librarySearchQueryProvider = StateProvider<String>((ref) => "");

/// All tags in use across the library.
final libraryTagsProvider = FutureProvider<Set<String>>((ref) async {
  return (await dataBase.getAllTags()).toSet();
});

/// The final, organized library: filtered then sorted.
final organizedLibraryProvider = Provider<List<LibraryBook>>((ref) {
  final books = ref.watch(libraryBooksProvider).valueOrNull ?? const [];
  final mode = ref.watch(librarySortModeProvider);
  final tagFilter = ref.watch(libraryTagFilterProvider);
  final statusFilter = ref.watch(libraryStatusFilterProvider);
  final searchQuery = ref.watch(librarySearchQueryProvider);
  return sortLibrary(
    filterLibrary(books,
        tagFilter: tagFilter, statusFilter: statusFilter, query: searchQuery),
    mode,
  );
});

final checkIdExists =
    FutureProvider.family.autoDispose<bool, String>((ref, id) async {
  return await dataBase.checkIdExists(id);
});

/// Lazily resolves a cover URL for a result that has none (LibGen
/// search rows ship without covers). Keyed by the book page URL so the
/// same book across pages shares one lookup; autoDispose keeps the
/// cache tied to what is on screen.
final resultCoverProvider =
    FutureProvider.family.autoDispose<String?, String>((ref, url) async {
  final uri = Uri.tryParse(url);
  if (uri != null && (uri.host == 'haodoo.net' || uri.host.endsWith('.haodoo.net'))) {
    return (await HaodooProvider().bookInfo(url))?.thumbnail;
  }
  if (url.contains('ads.php?md5=')) return LibgenService().fetchCover(url);
  return null;
});

final getBookByIdProvider =
    FutureProvider.family.autoDispose<MyBook?, String>((ref, id) async {
  return await dataBase.getId(id);
});

final deleteFileFromMyLib =
    FutureProvider.autoDispose.family<bool, FileName>((ref, fileName) async {
  final link = ref.keepAlive();
  try {
    return await deleteFileWithDbData(ref, fileName.md5, fileName.format,
        fileName: fileName.fileName);
  } finally {
    link.close();
  }
});

final filePathProvider =
    FutureProvider.family<String, String>((ref, fileName) async {
  // NOTE: Assuming getFilePath is a function in files.dart
  String path = await getFilePath(fileName);
  return path;
});

final getBookPosition =
    FutureProvider.family.autoDispose<String?, String>((ref, fileName) async {
  return await dataBase.getBookState(fileName);
});

/// Latest chapter update check results keyed by `book.id`, shared across
/// Download History ([MyLibraryPage]), local detail ([BookPage]), and online
/// detail ([BookInfoPage]).
final chapterUpdateResultsProvider =
    StateProvider<Map<String, ChapterUpdateCheckResult>>((ref) => const {});
