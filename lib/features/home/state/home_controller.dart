import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/source_oauth_token.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/providers/app_providers.dart';

class HomeState {
  const HomeState({
    this.selectedSourceId,
    this.selectedSectionId,
    this.selectedSortId,
    this.items = const [],
    this.isLoading = false,
    this.hasMore = false,
    this.currentPage = 1,
    this.error,
  });

  final String? selectedSourceId;
  final String? selectedSectionId;
  final String? selectedSortId;
  final List<SourceMediaListing> items;
  final bool isLoading;
  final bool hasMore;
  final int currentPage;
  final String? error;

  HomeState copyWith({
    String? selectedSourceId,
    String? selectedSectionId,
    String? selectedSortId,
    List<SourceMediaListing>? items,
    bool? isLoading,
    bool? hasMore,
    int? currentPage,
    String? error,
  }) {
    return HomeState(
      selectedSourceId: selectedSourceId ?? this.selectedSourceId,
      selectedSectionId: selectedSectionId ?? this.selectedSectionId,
      selectedSortId: selectedSortId ?? this.selectedSortId,
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      error: error,
    );
  }
}

class HomeController extends StateNotifier<HomeState> {
  HomeController(this._ref) : super(const HomeState());

  final Ref _ref;

  Future<void> selectSource(String sourceId) async {
    final sources = _ref.read(sourceConfigsProvider);
    final source = sources.firstWhere((s) => s.id == sourceId, orElse: () => sources.first);
    final defaultSection = source.search.sections.isNotEmpty
        ? source.search.sections.firstWhere(
            (s) => s.id == source.search.defaultSectionId,
            orElse: () => source.search.sections.first,
          )
        : null;

    state = HomeState(
      selectedSourceId: sourceId,
      selectedSectionId: defaultSection?.id,
      selectedSortId: defaultSection?.sortOptions.isNotEmpty == true
          ? defaultSection!.sortOptions.first.id
          : null,
      currentPage: 1,
    );
    await _load();
  }

  Future<void> selectSection(String sectionId) async {
    if (state.selectedSourceId == null) return;
    final sources = _ref.read(sourceConfigsProvider);
    final source = sources.firstWhere((s) => s.id == state.selectedSourceId);
    final section = source.search.sections.firstWhere((s) => s.id == sectionId);

    state = state.copyWith(
      selectedSectionId: sectionId,
      selectedSortId: section.sortOptions.isNotEmpty ? section.sortOptions.first.id : null,
      items: const [],
      currentPage: 1,
      hasMore: false,
    );
    await _load();
  }

  Future<void> selectSort(String sortId) async {
    if (state.selectedSourceId == null) return;
    state = state.copyWith(
      selectedSortId: sortId,
      items: const [],
      currentPage: 1,
      hasMore: false,
    );
    await _load();
  }

  Future<void> _load() async {
    // Cancel any in-progress background enrichment from previous session
    _ref.read(sourceRuntimeServiceProvider).cancelBackgroundEnrichment();

    final sources = _ref.read(sourceConfigsProvider);
    if (sources.isEmpty) {
      state = state.copyWith(error: '没有可用源站');
      return;
    }

    final sourceId = state.selectedSourceId ?? sources.first.id;
    final source = sources.firstWhere((s) => s.id == sourceId, orElse: () => sources.first);

    if (source.search.sections.isEmpty) {
      state = state.copyWith(error: '该源站没有配置 sections');
      return;
    }

    final sectionId = state.selectedSectionId ?? source.search.defaultSectionId ?? source.search.sections.first.id;
    final section = source.search.sections.firstWhere((s) => s.id == sectionId, orElse: () => source.search.sections.first);

    final sortId = state.selectedSortId ?? (section.sortOptions.isNotEmpty ? section.sortOptions.first.id : null);
    final sort = sortId != null ? section.sortOptions.firstWhere((s) => s.id == sortId, orElse: () => section.sortOptions.first) : null;

    state = state.copyWith(isLoading: true, error: null);

    try {
      final extraHeaders = _buildAuthHeaders(source);

      final page = state.currentPage;
      String keyword = section.defaultKeyword;

      // Build path template with substitutions
      String pathTemplate = sort?.pathTemplate ?? source.search.pathTemplate;
      pathTemplate = pathTemplate
          .replaceAll('{{keyword}}', Uri.encodeComponent(keyword))
          .replaceAll('{{page}}', '$page');

      final runtime = _ref.read(sourceRuntimeServiceProvider);

      // Use searchWithCoverEnrichment with background enrichment for fast initial display
      // Note: searchWithCoverEnrichment uses config.search.pathTemplate internally
      final results = await runtime.searchWithCoverEnrichment(
        source,
        keyword: keyword,
        pathTemplateOverride: pathTemplate,
        extraHeaders: extraHeaders,
        enrichInBackground: true,
        onBatchEnriched: (enriched) {
          state = state.copyWith(items: enriched);
        },
        method: sort?.method ?? 'GET',
        bodyTemplate: sort?.bodyTemplate,
      );

      state = state.copyWith(
        isLoading: false,
        items: results,
        hasMore: results.isNotEmpty,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        error: '加载失败: $error',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || !state.hasMore) return;

    state = state.copyWith(currentPage: state.currentPage + 1, isLoading: true);

    final sources = _ref.read(sourceConfigsProvider);
    final sourceId = state.selectedSourceId ?? sources.first.id;
    final source = sources.firstWhere((s) => s.id == sourceId, orElse: () => sources.first);
    final section = source.search.sections.firstWhere((s) => s.id == state.selectedSectionId, orElse: () => source.search.sections.first);
    final sort = state.selectedSortId != null ? section.sortOptions.firstWhere((s) => s.id == state.selectedSortId, orElse: () => section.sortOptions.first) : null;

    try {
      final extraHeaders = _buildAuthHeaders(source);
      final runtime = _ref.read(sourceRuntimeServiceProvider);

      final page = state.currentPage;
      String keyword = section.defaultKeyword;

      String pathTemplate = sort?.pathTemplate ?? source.search.pathTemplate;
      pathTemplate = pathTemplate
          .replaceAll('{{keyword}}', Uri.encodeComponent(keyword))
          .replaceAll('{{page}}', '$page');

      final results = await runtime.searchRaw(
        source,
        pathTemplate: pathTemplate,
        itemSelectorOrPath: source.search.itemSelectorOrPath,
        extraHeaders: extraHeaders,
        method: sort?.method ?? 'GET',
        bodyTemplate: sort?.bodyTemplate,
      );

      state = state.copyWith(
        isLoading: false,
        items: [...state.items, ...results],
        hasMore: results.isNotEmpty,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        error: '加载更多失败: $error',
      );
    }
  }

  Map<String, String>? _buildAuthHeaders(dynamic source) {
    // For homepage/search, don't add JWT - it causes 401 on GET requests
    // Only detail page needs JWT for ASMR.one
    // Check OAuth first
    final oauthTokens = _ref.read(sourceOAuthProvider);
    if (source.auth.oauth.enabled) {
      final token = oauthTokens[source.id] as SourceOAuthToken?;
      if (token != null && !token.isExpired) {
        return {'Authorization': 'Bearer ${token.accessToken}'};
      }
    }
    // Fall back to cookie
    final cookies = _ref.read(sourceCookiesProvider);
    final cookieHeader = cookies[source.id];
    return cookieHeader != null && cookieHeader.isNotEmpty
        ? {'Cookie': cookieHeader}
        : null;
  }
}

final homeControllerProvider =
    StateNotifierProvider<HomeController, HomeState>((ref) {
  return HomeController(ref);
});