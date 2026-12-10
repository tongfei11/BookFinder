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
import 'package:openlib/ui/components/active_downloads_widget.dart';
import 'package:openlib/ui/components/page_title_widget.dart';
import 'package:openlib/ui/components/snack_bar_widget.dart';
import 'package:openlib/ui/results_page.dart';

// ====================================================================
// Suggestion Providers
// ====================================================================

final searchSuggestionProvider = StateProvider<List<String>>((ref) => []);
final suggestionsLoadingProvider = StateProvider<bool>((ref) => false);

// ====================================================================
// SearchPage Implementation
// ====================================================================

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.showTitle = true});

  final bool showTitle;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  Timer? _debounce;
  late final TextEditingController _searchController;
  final TextEditingController _advancedController = TextEditingController();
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
    _advancedController.dispose();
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

  void onSubmit(BuildContext context) {
    final searchQuery = ref.read(searchQueryProvider).trim();
    if (searchQuery.isNotEmpty) {
      ref.read(searchSuggestionProvider.notifier).state = [];
      ref.read(enableFiltersState.notifier).state = true;
      Navigator.push(context,
          MaterialPageRoute(builder: (BuildContext context) {
        return ResultPage(searchQuery: searchQuery);
      }));
    } else {
      showSnackBar(context: context, message: 'Search field is empty');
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

  Widget _buildFilterDropdown({
    required BuildContext context,
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    required bool einkMode,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: theme.textTheme.labelMedium?.copyWith(
          color: einkMode ? Colors.black : scheme.primary,
          fontWeight: FontWeight.w600,
        ),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      ),
      icon: const Icon(Icons.arrow_drop_down),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _buildFiltersCard(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final einkMode = ref.watch(einkModeProvider);
    final dropdownTypeValue = ref.watch(selectedTypeState);
    final dropdownSortValue = ref.watch(selectedSortState);
    final dropDownFileTypeValue = ref.watch(selectedFileTypeState);
    final dropdownLanguageValue = ref.watch(selectedLanguageState);
    final dropdownYearValue = ref.watch(selectedYearState);

    final dropdowns = [
      _buildFilterDropdown(
        context: context,
        label: l10n.filterFileTypeLabel,
        value: dropDownFileTypeValue,
        einkMode: einkMode,
        items: fileType
            .map((value) => DropdownMenuItem(
                  value: value,
                  child: Text(
                    LocalizedErrors.filterAllOrValue(l10n, value),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ))
            .toList(),
        onChanged: (val) {
          ref.read(selectedFileTypeState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterFileType', val ?? 'All');
        },
      ),
      _buildFilterDropdown(
        context: context,
        label: l10n.filterLanguageLabel,
        value: dropdownLanguageValue,
        einkMode: einkMode,
        items: languageValues.keys
            .map((value) => DropdownMenuItem(
                  value: value,
                  child: Text(
                    LocalizedErrors.filterLanguage(l10n, value),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ))
            .toList(),
        onChanged: (val) {
          ref.read(selectedLanguageState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterLanguage', val ?? 'All');
        },
      ),
      _buildFilterDropdown(
        context: context,
        label: l10n.filterTypeLabel,
        value: dropdownTypeValue,
        einkMode: einkMode,
        items: typeValues.keys
            .map((value) => DropdownMenuItem(
                  value: value,
                  child: Text(
                    LocalizedErrors.filterType(l10n, value),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ))
            .toList(),
        onChanged: (val) {
          ref.read(selectedTypeState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterType', val ?? 'All');
        },
      ),
      _buildFilterDropdown(
        context: context,
        label: l10n.filterYearLabel,
        value: dropdownYearValue,
        einkMode: einkMode,
        items: yearValues
            .map((value) => DropdownMenuItem(
                  value: value,
                  child: Text(
                    LocalizedErrors.filterAllOrValue(l10n, value),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ))
            .toList(),
        onChanged: (val) {
          ref.read(selectedYearState.notifier).state = val ?? 'All';
          MyLibraryDb.instance.savePreference('filterYear', val ?? 'All');
        },
      ),
      _buildFilterDropdown(
        context: context,
        label: l10n.filterSortLabel,
        value: dropdownSortValue,
        einkMode: einkMode,
        items: sortValues.keys
            .map((value) => DropdownMenuItem(
                  value: value,
                  child: Text(
                    LocalizedErrors.filterSort(l10n, value),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ))
            .toList(),
        onChanged: (val) {
          ref.read(selectedSortState.notifier).state = val ?? 'Most Relevant';
          MyLibraryDb.instance
              .savePreference('filterSort', val ?? 'Most Relevant');
        },
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: einkMode ? Colors.black : scheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.searchFiltersTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: einkMode ? Colors.black : scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final twoColumns = constraints.maxWidth >= 340;
                if (!twoColumns) {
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
            const SizedBox(height: 8),
            Divider(color: scheme.outlineVariant),
            _AdvancedSearchPanel(controller: _advancedController),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dropdownTypeValue = ref.watch(selectedTypeState);
    final dropdownSortValue = ref.watch(selectedSortState);
    final dropDownFileTypeValue = ref.watch(selectedFileTypeState);
    final dropdownLanguageValue = ref.watch(selectedLanguageState);
    final dropdownYearValue = ref.watch(selectedYearState);
    final syncS2T = ref.watch(syncTraditionalSimplifiedProvider);
    final einkMode = ref.watch(einkModeProvider);
    final reduceAnimations = ref.watch(reduceAnimationsProvider);
    final hasAnyFilter = dropdownTypeValue != 'All' ||
        dropdownSortValue != 'Most Relevant' ||
        dropDownFileTypeValue != 'All' ||
        dropdownLanguageValue != 'All' ||
        dropdownYearValue != 'All' ||
        ref.watch(searchAuthorProvider).isNotEmpty ||
        ref.watch(searchPublisherProvider).isNotEmpty;

    final suggestions = ref.watch(searchSuggestionProvider);
    final isLoadingSuggestions = ref.watch(suggestionsLoadingProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showTitle)
          Padding(
            padding: const EdgeInsets.only(left: 5, right: 5, top: 8),
            child: TitleText(l10n.navSearch),
          ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: ActiveDownloadsWidget()),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _searchController,
                        builder: (context, value, _) {
                          return TextField(
                            controller: _searchController,
                            showCursor: true,
                            cursorColor:
                                einkMode ? Colors.black : scheme.primary,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: l10n.searchHint,
                              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                                color: einkMode
                                    ? Colors.black54
                                    : scheme.onSurfaceVariant,
                              ),
                              filled: true,
                              fillColor: einkMode
                                  ? Colors.white
                                  : scheme.surfaceContainerHigh,
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: einkMode
                                    ? Colors.black
                                    : scheme.onSurfaceVariant,
                              ),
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
                                    color: einkMode
                                        ? Colors.black
                                        : scheme.primary,
                                    tooltip: l10n.navSearch,
                                    icon: isLoadingSuggestions
                                        ? (reduceAnimations
                                            ? const Icon(Icons.hourglass_empty,
                                                size: 20)
                                            : SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.0,
                                                  color: scheme.primary,
                                                ),
                                              ))
                                        : const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 22,
                                          ),
                                    onPressed: () => onSubmit(context),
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
                                borderRadius: BorderRadius.circular(
                                    einkMode ? 4 : 28),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color:
                                      einkMode ? Colors.black : scheme.primary,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(
                                    einkMode ? 4 : 28),
                              ),
                            ),
                            onSubmitted: (_) => onSubmit(context),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: einkMode ? Colors.black : scheme.onSurface,
                            ),
                            onChanged: _onSearchQueryChanged,
                          );
                        },
                      ),
                      if (suggestions.isNotEmpty &&
                          _searchController.text.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 240),
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: suggestions.length,
                                separatorBuilder: (_, __) => Divider(
                                  height: 1,
                                  color: scheme.outlineVariant,
                                ),
                                itemBuilder: (context, index) {
                                  final suggestion = suggestions[index];
                                  return ListTile(
                                    dense: true,
                                    leading: const Icon(
                                        Icons.menu_book_outlined,
                                        size: 18),
                                    title: Text(
                                      suggestion,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    onTap: () {
                                      ref
                                          .read(searchQueryProvider.notifier)
                                          .state = suggestion;
                                      ref
                                          .read(
                                              searchSuggestionProvider.notifier)
                                          .state = [];
                                      onSubmit(context);
                                    },
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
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
                                  .read(syncTraditionalSimplifiedProvider
                                      .notifier)
                                  .state = value;
                              MyLibraryDb.instance.savePreference(
                                'syncTraditionalSimplified',
                                value ? 1 : 0,
                              );
                            },
                          ),
                          if (hasAnyFilter)
                            ActionChip(
                              key: const Key('clear-filters-button'),
                              avatar:
                                  const Icon(Icons.filter_alt_off, size: 16),
                              label: Text(
                                l10n.clearFilters,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onPressed: _resetAllFilters,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildFiltersCard(context, l10n),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ====================================================================
// ADVANCED SEARCH PANEL
// ====================================================================

class _AdvancedSearchPanel extends ConsumerStatefulWidget {
  const _AdvancedSearchPanel({required this.controller});

  final TextEditingController controller;

  @override
  ConsumerState<_AdvancedSearchPanel> createState() =>
      _AdvancedSearchPanelState();
}

class _AdvancedSearchPanelState extends ConsumerState<_AdvancedSearchPanel> {
  bool _expanded = false;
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasActiveFields = ref.watch(searchAuthorProvider).isNotEmpty ||
        ref.watch(searchPublisherProvider).isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: scheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.advancedSearch,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (hasActiveFields) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.filter_alt, size: 15, color: scheme.primary),
                ],
              ],
            ),
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Column(
              children: [
                TextField(
                  controller: _authorController,
                  decoration: InputDecoration(
                    labelText: l10n.author,
                    isDense: true,
                  ),
                  style: theme.textTheme.bodyMedium,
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
                  style: theme.textTheme.bodyMedium,
                  onChanged: (value) => ref
                      .read(searchPublisherProvider.notifier)
                      .state = value.trim(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
