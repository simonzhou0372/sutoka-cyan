import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/glass_panel.dart';
import '../../../shared/widgets/source_media_card.dart';

class SearchTagState {
  const SearchTagState({
    this.availableTags = const [],
    this.selectedTags = const [],
    this.tagLimit = 12,
    this.tagSortMode = TagSortMode.popularity,
    this.tagSearchQuery = '',
    this.tagSearchSuggestions = const [],
    this.isSearchingTags = false,
    this.isLoadingTags = false,
    this.selectedCategory,
    this.sourceId,
  });

  final List<SourceTagSuggestion> availableTags;
  final List<String> selectedTags;
  final int tagLimit;
  final TagSortMode tagSortMode;
  final String tagSearchQuery;
  final List<SourceTagSuggestion> tagSearchSuggestions;
  final bool isSearchingTags;
  final bool isLoadingTags;
  final SourceTagCategory? selectedCategory;
  final String? sourceId;

  SearchTagState copyWith({
    List<SourceTagSuggestion>? availableTags,
    List<String>? selectedTags,
    int? tagLimit,
    TagSortMode? tagSortMode,
    String? tagSearchQuery,
    List<SourceTagSuggestion>? tagSearchSuggestions,
    bool? isSearchingTags,
    bool? isLoadingTags,
    SourceTagCategory? selectedCategory,
    String? sourceId,
  }) {
    return SearchTagState(
      availableTags: availableTags ?? this.availableTags,
      selectedTags: selectedTags ?? this.selectedTags,
      tagLimit: tagLimit ?? this.tagLimit,
      tagSortMode: tagSortMode ?? this.tagSortMode,
      tagSearchQuery: tagSearchQuery ?? this.tagSearchQuery,
      tagSearchSuggestions: tagSearchSuggestions ?? this.tagSearchSuggestions,
      isSearchingTags: isSearchingTags ?? this.isSearchingTags,
      isLoadingTags: isLoadingTags ?? this.isLoadingTags,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      sourceId: sourceId ?? this.sourceId,
    );
  }
}

enum TagSortMode { popularity, alphabetic }

class SearchTagController extends StateNotifier<SearchTagState> {
  SearchTagController(this._ref) : super(const SearchTagState());

  final Ref _ref;

  void toggleTag(String tag) {
    final next = [...state.selectedTags];
    if (next.contains(tag)) {
      next.remove(tag);
    } else {
      next.add(tag);
    }
    state = state.copyWith(selectedTags: next);
  }

  void clearSelectedTags() {
    state = state.copyWith(selectedTags: const []);
  }

  void addManualTag(String tag) {
    final normalized = tag.trim();
    if (normalized.isEmpty) return;
    final tagWithPrefix = buildTagWithCategory(normalized);
    final next = [...state.selectedTags];
    if (!next.contains(tagWithPrefix)) {
      next.add(tagWithPrefix);
    }
    state = state.copyWith(selectedTags: next, tagSearchQuery: '', tagSearchSuggestions: const []);
  }

  void updateTagSearchQuery(String query) {
    if (query.isEmpty) {
      state = state.copyWith(
        tagSearchQuery: query,
        tagSearchSuggestions: const [],
        isSearchingTags: false,
      );
      return;
    }
    state = state.copyWith(tagSearchQuery: query);
    _searchTagSuggestions(query);
  }

  Future<void> _searchTagSuggestions(String query) async {
    if (query.isEmpty) return;

    final category = state.selectedCategory;
    final prefix = category?.prefix ?? '';

    // First, filter available tags by query and category
    var matchedFromAvailable = state.availableTags
        .where((tag) => tag.text.toLowerCase().contains(query.toLowerCase()));

    // If category has prefix, filter by prefix
    if (prefix.isNotEmpty) {
      matchedFromAvailable = matchedFromAvailable.where((tag) => tag.text.startsWith(prefix));
    }

    final availableMatches = matchedFromAvailable.take(8).toList();

    if (availableMatches.isNotEmpty) {
      state = state.copyWith(
        tagSearchSuggestions: availableMatches,
        isSearchingTags: false,
      );
      return;
    }

    state = state.copyWith(isSearchingTags: true);

    try {
      final sources = _ref.read(sourceConfigsProvider);
      if (sources.isEmpty) {
        state = state.copyWith(isSearchingTags: false);
        return;
      }

      final cookies = _ref.read(sourceCookiesProvider);
      final jwtTokens = _ref.read(sourceJwtTokensProvider);

      // Use the source that has tag categories configured, or first source
      SourceConfig? selectedSource;
      for (final source in sources) {
        if (source.search.tagCategories.isNotEmpty) {
          selectedSource = source;
          break;
        }
      }
      selectedSource ??= sources.first;

      final cookieHeader = cookies[selectedSource.id];
      final jwtToken = jwtTokens[selectedSource.id];

      // Build headers with JWT if available
      Map<String, String>? extraHeaders;
      if (jwtToken != null && jwtToken.isNotEmpty) {
        extraHeaders = {'Authorization': 'Bearer $jwtToken'};
      } else if (cookieHeader != null && cookieHeader.isNotEmpty) {
        extraHeaders = {'Cookie': cookieHeader};
      }

      // Build search query with category prefix
      final searchQuery = '$prefix$query';

      final results = await _ref.read(sourceRuntimeServiceProvider).searchWithCoverEnrichment(
            selectedSource,
            keyword: searchQuery,
            extraHeaders: extraHeaders,
          );

      final extractedTags = _extractTags(results);
      var filteredTags = extractedTags
          .where((tag) => tag.text.toLowerCase().contains(query.toLowerCase()));

      // If category has prefix, also filter by prefix
      if (prefix.isNotEmpty) {
        filteredTags = filteredTags.where((tag) => tag.text.startsWith(prefix));
      }

      final finalMatches = filteredTags.take(8).toList();

      state = state.copyWith(
        tagSearchSuggestions: finalMatches,
        isSearchingTags: false,
      );
    } catch (e) {
      state = state.copyWith(
        tagSearchSuggestions: const [],
        isSearchingTags: false,
      );
    }
  }

  void selectTagSuggestion(String tag) {
    final normalized = tag.trim();
    if (normalized.isEmpty) return;
    final tagWithPrefix = buildTagWithCategory(normalized);
    final next = [...state.selectedTags];
    if (!next.contains(tagWithPrefix)) {
      next.add(tagWithPrefix);
    }
    state = state.copyWith(
      selectedTags: next,
      tagSearchQuery: '',
      tagSearchSuggestions: const [],
    );
  }

  void clearTagSearch() {
    state = state.copyWith(
      tagSearchQuery: '',
      tagSearchSuggestions: const [],
      isSearchingTags: false,
    );
  }

  void setTagLimit(int limit) {
    state = state.copyWith(tagLimit: limit);
  }

  void setTagSortMode(TagSortMode mode) {
    final sorted = _sortTags(state.availableTags, mode);
    state = state.copyWith(tagSortMode: mode, availableTags: sorted);
  }

  void setTagCategory(SourceTagCategory? category) {
    state = state.copyWith(selectedCategory: category);
  }

  void clearTagCategory() {
    state = state.copyWith(selectedCategory: null);
  }

  void filterTagsByCategory(SourceConfig source) {
    final category = state.selectedCategory;
    if (category == null || category.prefix.isEmpty) {
      // No filter, restore all tags
      return;
    }

    // Filter available tags to show only those matching the category prefix
    final prefix = category.prefix;
    final filteredTags = state.availableTags
        .where((tag) => tag.text.startsWith(prefix))
        .toList();
    state = state.copyWith(availableTags: filteredTags);
  }

  String buildTagWithCategory(String tag) {
    final category = state.selectedCategory;
    if (category == null || category.prefix.isEmpty) {
      return tag;
    }
    return '${category.prefix}$tag';
  }

  Future<void> loadTagsForSource(SourceConfig source) async {
    state = state.copyWith(isLoadingTags: true);

    try {
      final cookies = _ref.read(sourceCookiesProvider);
      final jwtTokens = _ref.read(sourceJwtTokensProvider);
      final cookieHeader = cookies[source.id];
      final jwtToken = jwtTokens[source.id];

      // Build headers with JWT if available
      Map<String, String>? extraHeaders;
      if (jwtToken != null && jwtToken.isNotEmpty) {
        extraHeaders = {'Authorization': 'Bearer $jwtToken'};
      } else if (cookieHeader != null && cookieHeader.isNotEmpty) {
        extraHeaders = {'Cookie': cookieHeader};
      }

      final results = await _ref.read(sourceRuntimeServiceProvider).searchWithCoverEnrichment(
            source,
            keyword: 'popular',
            extraHeaders: extraHeaders,
          );

      final tags = _extractTags(results);
      final sorted = _sortTags(tags, state.tagSortMode);
      state = state.copyWith(
        isLoadingTags: false,
        availableTags: sorted,
      );
    } catch (e) {
      state = state.copyWith(isLoadingTags: false);
    }
  }

  List<SourceTagSuggestion> _extractTags(List<SourceMediaListing> results) {
    final popularity = <String, int>{};
    for (final item in results) {
      for (final tag in item.tags) {
        final normalized = tag.trim();
        if (normalized.isEmpty) continue;
        popularity.update(normalized, (value) => value + 1, ifAbsent: () => 1);
      }
    }
    return popularity.entries
        .map((entry) => SourceTagSuggestion(text: entry.key, popularity: entry.value))
        .toList();
  }

  List<SourceTagSuggestion> _sortTags(List<SourceTagSuggestion> tags, TagSortMode mode) {
    final sorted = [...tags];
    switch (mode) {
      case TagSortMode.popularity:
        sorted.sort((a, b) {
          final popularityCompare = b.popularity.compareTo(a.popularity);
          if (popularityCompare != 0) return popularityCompare;
          return a.text.toLowerCase().compareTo(b.text.toLowerCase());
        });
        break;
      case TagSortMode.alphabetic:
        sorted.sort((a, b) => a.text.toLowerCase().compareTo(b.text.toLowerCase()));
        break;
    }
    return sorted;
  }
}

final searchTagProvider = StateNotifierProvider<SearchTagController, SearchTagState>(
  (ref) => SearchTagController(ref),
);

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({
    super.key,
    this.initialTag,
    this.initialCategory,
    this.initialSourceId,
  });

  final String? initialTag;
  final String? initialCategory;
  final String? initialSourceId;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  String? _selectedSourceId;
  List<SourceMediaListing> _results = const [];
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Apply initial tag if provided
    if (widget.initialTag != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _applyInitialTag();
      });
    }
  }

  void _applyInitialTag() {
    final sourceConfigs = ref.read(sourceConfigsProvider);
    if (widget.initialSourceId != null) {
      setState(() {
        _selectedSourceId = widget.initialSourceId;
      });
    }

    final selectedSource = _getSelectedSource(sourceConfigs);
    if (selectedSource == null) return;

    // Set category if provided
    final categories = selectedSource.search.tagCategories;
    final tagController = ref.read(searchTagProvider.notifier);

    if (widget.initialCategory != null && categories.isNotEmpty) {
      // Category provided - tag already has prefix removed, set category and add tag directly
      final matchedCategory = categories.where((c) => c.id == widget.initialCategory).firstOrNull;
      if (matchedCategory != null) {
        tagController.setTagCategory(matchedCategory);
        tagController.toggleTag(widget.initialTag!);
      } else {
        // Category not found in config, add tag directly (no prefix)
        tagController.toggleTag(widget.initialTag!);
      }
    } else {
      // No category provided - need to determine if tag needs prefix
      // Check if tag already has a known prefix from any category
      String? matchedPrefix;
      for (final cat in categories) {
        if (cat.prefix.isNotEmpty && widget.initialTag!.startsWith(cat.prefix)) {
          matchedPrefix = cat.prefix;
          tagController.setTagCategory(cat);
          break;
        }
      }

      if (matchedPrefix != null) {
        // Tag already has prefix, extract and add without adding again
        final cleanTag = widget.initialTag!.substring(matchedPrefix.length);
        tagController.toggleTag(cleanTag);
      } else {
        // No matching prefix, use buildTagWithCategory to add appropriate prefix
        final tagWithPrefix = tagController.buildTagWithCategory(widget.initialTag!);
        tagController.toggleTag(tagWithPrefix);
      }
    }

    // Trigger search
    _search();
  }

  SourceConfig? _getSelectedSource(List<SourceConfig> sources) {
    if (sources.isEmpty) return null;
    if (_selectedSourceId != null) {
      return sources.where((s) => s.id == _selectedSourceId).firstOrNull ?? sources.first;
    }
    return sources.first;
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {}

  Future<void> _search() async {
    final sources = ref.read(sourceConfigsProvider);
    if (sources.isEmpty) return;

    final selectedSource = _selectedSourceId != null
        ? sources.firstWhere(
            (s) => s.id == _selectedSourceId,
            orElse: () => sources.first,
          )
        : sources.first;

    final tagState = ref.read(searchTagProvider);
    final query = _buildQuery(tagState);
    final hasMultipleTags = tagState.selectedTags.length > 1;
    final useAdvSearch = hasMultipleTags && selectedSource.search.advsearch;

    if (query.isEmpty) return;

    setState(() {
      _hasSearched = true;
    });

    try {
      final cookies = ref.read(sourceCookiesProvider);
      final jwtTokens = ref.read(sourceJwtTokensProvider);
      final cookieHeader = cookies[selectedSource.id];
      final jwtToken = jwtTokens[selectedSource.id];

      // Build headers with JWT if available
      Map<String, String>? extraHeaders;
      if (jwtToken != null && jwtToken.isNotEmpty) {
        extraHeaders = {'Authorization': 'Bearer $jwtToken'};
      } else if (cookieHeader != null && cookieHeader.isNotEmpty) {
        extraHeaders = {'Cookie': cookieHeader};
      }

      final results = await ref.read(sourceRuntimeServiceProvider).searchWithCoverEnrichment(
            selectedSource,
            keyword: query,
            extraHeaders: extraHeaders,
            advsearch: useAdvSearch,
          );

      setState(() {
        _results = results;
      });
    } catch (e) {
      setState(() {
        _results = [];
      });
    }
  }

  String _buildQuery(SearchTagState tagState) {
    final parts = <String>[];
    final kw = _searchController.text.trim();
    if (kw.isNotEmpty) {
      parts.add(kw);
    }
    parts.addAll(tagState.selectedTags);
    return parts.join(' ').trim();
  }

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(sourceConfigsProvider);
    final tagState = ref.watch(searchTagProvider);
    final cookies = ref.watch(sourceCookiesProvider);

    if (sources.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('搜索'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: SafeArea(
          child: Center(
            child: GlassPanel(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('当前还没有源站配置。'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => ref
                        .read(sourceRegistryProvider.notifier)
                        .importBundledSources(),
                    child: const Text('导入内置源'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final currentSource = _selectedSourceId != null
        ? sources.firstWhere(
            (s) => s.id == _selectedSourceId,
            orElse: () => sources.first,
          )
        : sources.first;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('搜索'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(
                        hintText: '搜索作品、标签、作者',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => _showTagSelector(context, ref, currentSource),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('添加tag'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _search,
                    child: const Text('搜索'),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: sources
                    .map(
                      (source) => Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedSourceId = source.id;
                              });
                              ref.read(searchTagProvider.notifier).loadTagsForSource(source);
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: source.id == currentSource.id
                                    ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15)
                                    : Colors.white.withValues(alpha: 0.45),
                                border: Border.all(
                                  color: source.id == currentSource.id
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.white.withValues(alpha: 0.55),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(source.name),
                                  if (cookies[source.id]?.isNotEmpty == true) ...[
                                    const SizedBox(width: 8),
                                    const Icon(Icons.cookie, size: 16),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            if (tagState.selectedTags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...tagState.selectedTags.map(
                      (tag) => InputChip(
                        label: Text(tag),
                        onDeleted: () =>
                            ref.read(searchTagProvider.notifier).toggleTag(tag),
                      ),
                    ),
                    ActionChip(
                      label: const Text('清空'),
                      onPressed: () =>
                          ref.read(searchTagProvider.notifier).clearSelectedTags(),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Expanded(
              child: _buildContent(context, currentSource, cookies),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    SourceConfig currentSource,
    Map<String, String?> cookies,
  ) {
    if (!_hasSearched) {
      return const Center(
        child: GlassPanel(
          child: Text('输入关键词或选择标签开始搜索'),
        ),
      );
    }

    if (_results.isEmpty) {
      return const Center(
        child: GlassPanel(
          child: Text('没有找到结果'),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SourceMediaCard(
            item: item,
            sourceId: currentSource.id,
            sourceName: currentSource.name,
            imageHeaders: _imageHeaders(
              currentSource.headers,
              cookies[currentSource.id],
            ),
            onTagTap: (tag) {
              ref.read(searchTagProvider.notifier).toggleTag(tag);
            },
          ),
        );
      },
    );
  }

  Map<String, String>? _imageHeaders(
    Map<String, String> sourceHeaders,
    String? cookie,
  ) {
    if (sourceHeaders.isEmpty && (cookie == null || cookie.isEmpty)) {
      return null;
    }
    return {
      ...sourceHeaders,
      if (cookie != null && cookie.trim().isNotEmpty) 'Cookie': cookie.trim(),
    };
  }

  Widget _buildCategorySelector(
    BuildContext context,
    WidgetRef ref,
    SourceConfig source,
    SearchTagState state,
  ) {
    final categories = source.search.tagCategories;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChip(
            label: const Text('全部'),
            selected: state.selectedCategory == null,
            onSelected: (_) {
              ref.read(searchTagProvider.notifier).clearTagCategory();
              // Reload all tags
              ref.read(searchTagProvider.notifier).loadTagsForSource(source);
            },
          ),
          const SizedBox(width: 8),
          ...categories.map((category) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(category.label),
              selected: state.selectedCategory?.id == category.id,
              onSelected: (_) {
                ref.read(searchTagProvider.notifier).setTagCategory(category);
                ref.read(searchTagProvider.notifier).filterTagsByCategory(source);
              },
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildSelectedTagsDisplay(
    BuildContext context,
    WidgetRef ref,
    SearchTagState state,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '已选择',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const Spacer(),
            TextButton(
              onPressed: () => ref.read(searchTagProvider.notifier).clearSelectedTags(),
              child: const Text('清空全部'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: state.selectedTags.map((tag) => InputChip(
            label: Text(tag),
            onDeleted: () => ref.read(searchTagProvider.notifier).toggleTag(tag),
          )).toList(),
        ),
      ],
    );
  }

  Future<void> _showTagSelector(
    BuildContext context,
    WidgetRef ref,
    SourceConfig currentSource,
  ) async {
    final tagState = ref.read(searchTagProvider);
    final manualController = TextEditingController();

    if (tagState.availableTags.isEmpty && !tagState.isLoadingTags) {
      await ref.read(searchTagProvider.notifier).loadTagsForSource(currentSource);
    }

    if (!context.mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return Consumer(
          builder: (context, ref, _) {
            final state = ref.watch(searchTagProvider);
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${currentSource.name} 标签',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      DropdownButton<TagSortMode>(
                        value: state.tagSortMode,
                        onChanged: (value) {
                          if (value != null) {
                            ref.read(searchTagProvider.notifier).setTagSortMode(value);
                          }
                        },
                        items: const [
                          DropdownMenuItem(
                            value: TagSortMode.popularity,
                            child: Text('按热度'),
                          ),
                          DropdownMenuItem(
                            value: TagSortMode.alphabetic,
                            child: Text('按字母'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (currentSource.search.tagCategories.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildCategorySelector(context, ref, currentSource, state),
                  ],
                  if (state.selectedTags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildSelectedTagsDisplay(context, ref, state),
                  ],
                  const SizedBox(height: 12),
                  _TagInputField(
                    sourceId: currentSource.id,
                    manualController: manualController,
                    state: state,
                    onAddTag: (tag) {
                      ref.read(searchTagProvider.notifier).addManualTag(tag);
                      manualController.clear();
                    },
                    onSelectSuggestion: (tag) {
                      ref.read(searchTagProvider.notifier).selectTagSuggestion(tag);
                      manualController.clear();
                    },
                    onSearchQueryChanged: (query) {
                      ref.read(searchTagProvider.notifier).updateTagSearchQuery(query);
                    },
                    onClearSearch: () {
                      ref.read(searchTagProvider.notifier).clearTagSearch();
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      DropdownButton<int>(
                        value: state.tagLimit,
                        onChanged: (value) {
                          if (value != null) {
                            ref.read(searchTagProvider.notifier).setTagLimit(value);
                          }
                        },
                        items: const [
                          DropdownMenuItem(value: 8, child: Text('8 个')),
                          DropdownMenuItem(value: 12, child: Text('12 个')),
                          DropdownMenuItem(value: 20, child: Text('20 个')),
                          DropdownMenuItem(value: 30, child: Text('30 个')),
                        ],
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () =>
                            ref.read(searchTagProvider.notifier).loadTagsForSource(currentSource),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('重新抓取'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (state.isLoadingTags)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    Flexible(
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: state.availableTags
                              .take(state.tagLimit)
                              .map(
                                (tag) => FilterChip(
                                  selected: state.selectedTags.contains(tag.text),
                                  onSelected: (_) => ref
                                      .read(searchTagProvider.notifier)
                                      .toggleTag(tag.text),
                                  label: Text('${tag.text} (${tag.popularity})'),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('完成'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TagInputField extends StatefulWidget {
  final String sourceId;
  final TextEditingController manualController;
  final SearchTagState state;
  final void Function(String tag) onAddTag;
  final void Function(String tag) onSelectSuggestion;
  final void Function(String query) onSearchQueryChanged;
  final VoidCallback onClearSearch;

  const _TagInputField({
    required this.sourceId,
    required this.manualController,
    required this.state,
    required this.onAddTag,
    required this.onSelectSuggestion,
    required this.onSearchQueryChanged,
    required this.onClearSearch,
  });

  @override
  State<_TagInputField> createState() => _TagInputFieldState();
}

class _TagInputFieldState extends State<_TagInputField> {
  Timer? _debounceTimer;
  final FocusNode _focusNode = FocusNode();
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    setState(() {
      _showSuggestions = _focusNode.hasFocus;
    });
  }

  void _onTextChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      widget.onSearchQueryChanged(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasSuggestions = widget.state.tagSearchSuggestions.isNotEmpty;
    final isSearching = widget.state.isSearchingTags;
    final showDropdown = _showSuggestions && (hasSuggestions || isSearching);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: widget.manualController,
          focusNode: _focusNode,
          decoration: InputDecoration(
            hintText: '输入 tag 搜索或添加',
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.manualController.text.isNotEmpty)
                  IconButton(
                    onPressed: () {
                      widget.manualController.clear();
                      widget.onClearSearch();
                    },
                    icon: const Icon(Icons.clear_rounded),
                  ),
                IconButton(
                  onPressed: () {
                    final text = widget.manualController.text.trim();
                    if (text.isNotEmpty) {
                      widget.onAddTag(text);
                    }
                  },
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ],
            ),
          ),
          onChanged: _onTextChanged,
          onSubmitted: (value) {
            final text = value.trim();
            if (text.isNotEmpty) {
              widget.onAddTag(text);
            }
          },
        ),
        if (showDropdown) ...[
          const SizedBox(height: 4),
          Container(
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: isSearching
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: widget.state.tagSearchSuggestions.length,
                    itemBuilder: (context, index) {
                      final tag = widget.state.tagSearchSuggestions[index];
                      return ListTile(
                        dense: true,
                        title: Text(tag.text),
                        subtitle: Text('热度: ${tag.popularity}'),
                        onTap: () {
                          widget.onSelectSuggestion(tag.text);
                        },
                      );
                    },
                  ),
          ),
        ],
      ],
    );
  }
}