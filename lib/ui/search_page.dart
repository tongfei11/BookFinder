// Dart imports:
import 'dart:async';

// Flutter imports:
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Project imports:
import 'package:openlib/bookfinder/l10n/localized_errors.dart';
import 'package:openlib/l10n/app_localizations.dart';
import 'package:openlib/services/database.dart';
import 'package:openlib/services/google_suggest_api.dart';
import 'package:openlib/state/state.dart'
    show
        einkModeProvider,
        enableFiltersState,
        fileType,
        languageValues,
        reduceAnimationsProvider,
        searchAuthorProvider,
        searchPublisherProvider,
        searchQueryProvider,
        selectedFileTypeState,
        selectedLanguageState,
        selectedSortState,
        selectedTypeState,
        selectedYearState,
        sortValues,
        syncTraditionalSimplifiedProvider,
        typeValues,
        yearValues;
import 'package:openlib/ui/components/snack_bar_widget.dart';
import 'package:openlib/ui/results_page.dart';

final searchSuggestionProvider = StateProvider<List<String>>((ref) => []);
final suggestionsLoadingProvider = StateProvider<bool>((ref) => false);

/// Google MD3 SearchView-style route with compact filter chips and modal sheet.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.showTitle = true});

  final bool showTitle;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  Timer? _debounce;
  late final TextEditingController _searchController;
  final GoogleSuggestApi _apiService = GoogleSuggestApi();

  @override
  void initState() {
    super.initState();
    _searchController =
        TextEditingController(text: ref.read(searchQueryProvider));

    ref.listenManual(searchQueryProvider, (previous, next) {
      if (_searchController.text != next) {
        _searchController.text = next;
        _searchController.selection =
            TextSelection.fromPosition(TextPosition(offset: next.length));
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchSuggestions(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) {
      ref.read(searchSuggestionProvider.notifier).state = [];
      return;
    }

    ref.read(suggestionsLoadingProvider.notifier).state = true;
    final realSuggestions = await _apiService.fetchSuggestions(cleanQuery);
    if (!mounted) return;
    ref.read(searchSuggestionProvider.notifier).state = realSuggestions;
    ref.read(suggestionsLoadingProvider.notifier).state = false;
  }

  void _onSearchQueryChanged(String value) {
    ref.read(searchQueryProvider.notifier).state = value;
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _fetchSuggestions(value);
    });
  }

  void _clearSearchQuery() {
    _debounce?.cancel();
    _searchController.clear();
    ref.read(searchQueryProvider.notifier).state = '';
    ref.read(searchSuggestionProvider.notifier).state = [];
    ref.read(suggestionsLoadingProvider.notifier).state = false;
  }

  void _submit(BuildContext context) {
    final searchQuery = ref.read(searchQueryProvider).trim();
    if (searchQuery.isNotEmpty) {
      ref.read(searchSuggestionProvider.notifier).state = [];
      ref.read(enableFiltersState.notifier).state = true;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ResultPage(searchQuery: searchQuery)),
      );
    } else {
      showSnackBar(
        context: context,
        message: AppLocalizations.of(context).searchPromptEmpty,
      );
    }
  }

  void _resetAllFilters() {
    ref.read(selectedTypeState.notifier).state = 'All';
    ref.read(selectedSortState.notifier).state = 'Most Relevant';
    ref.read(selectedFileTypeState.notifier).state = 'All';
    ref.read(selectedLanguageState.notifier).state = 'All';
    ref.read(selectedYearState.notifier).state = 'All';
    ref.read(searchAuthorProvider.notifier).state = '';
    ref.read(searchPublisherProvider.notifier).state = '';
    MyLibraryDb.instance.savePreference('filterType', 'All');
    MyLibraryDb.instance.savePreference('filterSort', 'Most Relevant');
    MyLibraryDb.instance.savePreference('filterFileType', 'All');
    MyLibraryDb.instance.savePreference('filterLanguage', 'All');
    MyLibraryDb.instance.savePreference('filterYear', 'All');
  }

  Future<void> _openFiltersSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SearchFiltersSheet(onReset: _resetAllFilters),
    );
  }

  int _activeFilterCount() {
    var count = 0;
    if (ref.watch(selectedTypeState) != 'All') count++;
    if (ref.watch(selectedSortState) != 'Most Relevant') count++;
    if (ref.watch(selectedFileTypeState) != 'All') count++;
    if (ref.watch(selectedLanguageState) != 'All') count++;
    if (ref.watch(selectedYearState) != 'All') count++;
    if (ref.watch(searchAuthorProvider).isNotEmpty) count++;
    if (ref.watch(searchPublisherProvider).isNotEmpty) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final syncS2T = ref.watch(syncTraditionalSimplifiedProvider);
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final activeCount = _activeFilterCount();
    final suggestions = ref.watch(searchSuggestionProvider);
    final isLoadingSuggestions = ref.watch(suggestionsLoadingProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 8, 4),
              child: Row(
                children: [
                  if (Navigator.canPop(context))
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.pop(context),
                    )
                  else
                    const SizedBox(width: 12),
                  Expanded(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchController,
                      builder: (context, value, _) {
                        return TextField(
                          controller: _searchController,
                          autofocus: Navigator.canPop(context),
                          showCursor: true,
                          cursorColor:
                              einkMode ? Colors.black : scheme.primary,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: l10n.searchHint,
                            filled: true,
                            fillColor: einkMode
                                ? Colors.white
                                : scheme.surfaceContainerHigh,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            suffixIcon: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (value.text.isNotEmpty)
                                  IconButton(
                                    tooltip: l10n.close,
                                    icon: const Icon(Icons.clear_rounded,
                                        size: 20),
                                    onPressed: _clearSearchQuery,
                                  ),
                                IconButton(
                                  color:
                                      einkMode ? Colors.black : scheme.primary,
                                  tooltip: l10n.navSearch,
                                  icon: isLoadingSuggestions
                                      ? (reduceAnimations
                                          ? const Icon(Icons.hourglass_empty,
                                              size: 20)
                                          : SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: scheme.primary,
                                              ),
                                            ))
                                      : const Icon(Icons.search_rounded),
                                  onPressed: () => _submit(context),
                                ),
                              ],
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color: einkMode
                                    ? Colors.black
                                    : scheme.outlineVariant,
                                width: einkMode ? 1.5 : 1,
                              ),
                              borderRadius:
                                  BorderRadius.circular(einkMode ? 4 : 28),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                color:
                                    einkMode ? Colors.black : scheme.primary,
                                width: 1.8,
                              ),
                              borderRadius:
                                  BorderRadius.circular(einkMode ? 4 : 28),
                            ),
                          ),
                          onSubmitted: (_) => _submit(context),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: einkMode ? Colors.black : scheme.onSurface,
                          ),
                          onChanged: _onSearchQueryChanged,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    key: const Key('sync-s2t-toggle'),
                    selected: syncS2T,
                    label: Text(
                      l10n.syncTraditionalSimplified,
                      style: const TextStyle(fontSize: 12),
                    ),
                    tooltip: l10n.syncTraditionalSimplifiedHint,
                    onSelected: (value) {
                      ref
                          .read(syncTraditionalSimplifiedProvider.notifier)
                          .state = value;
                      MyLibraryDb.instance.savePreference(
                        'syncTraditionalSimplified',
                        value ? 1 : 0,
                      );
                    },
                  ),
                  FilterChip(
                    key: const Key('open-filters-sheet-button'),
                    selected: activeCount > 0,
                    avatar: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(
                      activeCount > 0
                          ? l10n.filtersActiveCount(activeCount)
                          : l10n.filtersButtonLabel,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onSelected: (_) => _openFiltersSheet(),
                  ),
                  if (activeCount > 0)
                    ActionChip(
                      key: const Key('clear-filters-button'),
                      avatar: const Icon(Icons.filter_alt_off, size: 16),
                      label: Text(
                        l10n.clearFilters,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: _resetAllFilters,
                    ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: einkMode ? Colors.black : scheme.outlineVariant,
            ),
            Expanded(
              child: suggestions.isNotEmpty && _searchController.text.isNotEmpty
                  ? ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: suggestions.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        indent: 56,
                        color: einkMode ? Colors.black : scheme.outlineVariant,
                      ),
                      itemBuilder: (context, index) {
                        final suggestion = suggestions[index];
                        return ListTile(
                          leading: Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: einkMode
                                ? Colors.black
                                : scheme.onSurfaceVariant,
                          ),
                          title: Text(
                            suggestion,
                            style: theme.textTheme.bodyMedium,
                          ),
                          onTap: () {
                            ref.read(searchQueryProvider.notifier).state =
                                suggestion;
                            ref.read(searchSuggestionProvider.notifier).state =
                                [];
                            _submit(context);
                          },
                        );
                      },
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 40,
                              color: einkMode
                                  ? Colors.black54
                                  : scheme.onSurfaceVariant
                                      .withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              l10n.searchPromptEmpty,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: einkMode
                                    ? Colors.black87
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchFiltersSheet extends ConsumerStatefulWidget {
  const _SearchFiltersSheet({required this.onReset});

  final VoidCallback onReset;

  @override
  ConsumerState<_SearchFiltersSheet> createState() =>
      _SearchFiltersSheetState();
}

class _SearchFiltersSheetState extends ConsumerState<_SearchFiltersSheet> {
  late final TextEditingController _authorController;
  late final TextEditingController _publisherController;

  @override
  void initState() {
    super.initState();
    _authorController =
        TextEditingController(text: ref.read(searchAuthorProvider));
    _publisherController =
        TextEditingController(text: ref.read(searchPublisherProvider));
  }

  @override
  void dispose() {
    _authorController.dispose();
    _publisherController.dispose();
    super.dispose();
  }

  Widget _dropdown({
    required BuildContext context,
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final viewInsets = MediaQuery.of(context).viewInsets;

    final dropdowns = [
      _dropdown(
        context: context,
        label: l10n.filterFileTypeLabel,
        value: fileType.contains(ref.watch(selectedFileTypeState))
            ? ref.watch(selectedFileTypeState)
            : 'All',
        items: [
          for (final value in fileType)
            DropdownMenuItem(
              value: value,
              child: Text(LocalizedErrors.filterAllOrValue(l10n, value)),
            ),
        ],
        onChanged: (val) {
          ref.read(selectedFileTypeState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterFileType', val ?? 'All');
        },
      ),
      _dropdown(
        context: context,
        label: l10n.filterLanguageLabel,
        value: ref.watch(selectedLanguageState),
        items: [
          for (final value in languageValues.keys)
            DropdownMenuItem(
              value: value,
              child: Text(LocalizedErrors.filterLanguage(l10n, value)),
            ),
        ],
        onChanged: (val) {
          ref.read(selectedLanguageState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterLanguage', val ?? 'All');
        },
      ),
      _dropdown(
        context: context,
        label: l10n.filterTypeLabel,
        value: typeValues.containsKey(ref.watch(selectedTypeState))
            ? ref.watch(selectedTypeState)
            : 'All',
        items: [
          for (final value in typeValues.keys)
            DropdownMenuItem(
              value: value,
              child: Text(LocalizedErrors.filterType(l10n, value)),
            ),
        ],
        onChanged: (val) {
          ref.read(selectedTypeState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterType', val ?? 'All');
        },
      ),
      _dropdown(
        context: context,
        label: l10n.filterYearLabel,
        value: ref.watch(selectedYearState),
        items: [
          for (final value in yearValues)
            DropdownMenuItem(
              value: value,
              child: Text(LocalizedErrors.filterAllOrValue(l10n, value)),
            ),
        ],
        onChanged: (val) {
          ref.read(selectedYearState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterYear', val ?? 'All');
        },
      ),
      _dropdown(
        context: context,
        label: l10n.filterSortLabel,
        value: ref.watch(selectedSortState),
        items: [
          for (final value in sortValues.keys)
            DropdownMenuItem(
              value: value,
              child: Text(LocalizedErrors.filterSort(l10n, value)),
            ),
        ],
        onChanged: (val) {
          ref.read(selectedSortState.notifier).state = val ?? 'Most Relevant';
          MyLibraryDb.instance
              .savePreference('filterSort', val ?? 'Most Relevant');
        },
      ),
    ];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.searchFiltersTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _authorController.clear();
                      _publisherController.clear();
                      widget.onReset();
                    },
                    child: Text(l10n.clearFilters),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.done),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final twoCols = constraints.maxWidth >= 340;
                  if (!twoCols) {
                    return Column(
                      children: [
                        for (var i = 0; i < dropdowns.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          dropdowns[i],
                        ],
                      ],
                    );
                  }
                  final itemWidth = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < dropdowns.length; i++)
                        SizedBox(
                          width: i == dropdowns.length - 1 &&
                                  dropdowns.length.isOdd
                              ? constraints.maxWidth
                              : itemWidth,
                          child: dropdowns[i],
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _authorController,
                decoration: InputDecoration(
                  labelText: l10n.author,
                  isDense: true,
                ),
                onChanged: (value) => ref
                    .read(searchAuthorProvider.notifier)
                    .state = value.trim(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _publisherController,
                decoration: InputDecoration(
                  labelText: l10n.publisher,
                  isDense: true,
                ),
                onChanged: (value) => ref
                    .read(searchPublisherProvider.notifier)
                    .state = value.trim(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
