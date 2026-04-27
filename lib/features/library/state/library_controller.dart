import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/source_oauth_token.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/providers/app_providers.dart';

class LibraryState {
  const LibraryState({
    this.isLoading = false,
    this.error,
    this.favoritesBySource = const {},
    this.selectedSourceId,
    this.selectedCategoryBySource = const {},
  });

  final bool isLoading;
  final String? error;
  final Map<String, List<SourceMediaListing>> favoritesBySource;
  final String? selectedSourceId;
  final Map<String, String> selectedCategoryBySource;

  LibraryState copyWith({
    bool? isLoading,
    String? error,
    Map<String, List<SourceMediaListing>>? favoritesBySource,
    String? selectedSourceId,
    Map<String, String>? selectedCategoryBySource,
  }) {
    return LibraryState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      favoritesBySource: favoritesBySource ?? this.favoritesBySource,
      selectedSourceId: selectedSourceId ?? this.selectedSourceId,
      selectedCategoryBySource: selectedCategoryBySource ?? this.selectedCategoryBySource,
    );
  }

  List<SourceMediaListing> get selectedFavorites {
    if (selectedSourceId == null) {
      return [];
    }
    return favoritesBySource[selectedSourceId] ?? [];
  }

  String? get selectedCategory {
    if (selectedSourceId == null) {
      return null;
    }
    return selectedCategoryBySource[selectedSourceId];
  }
}

class LibraryController extends StateNotifier<LibraryState> {
  LibraryController(this._ref) : super(const LibraryState());

  final Ref _ref;

  Future<void> loadFavorites({String? forCategory}) async {
    final sources = _ref.read(sourceConfigsProvider);

    // Find sources that support favorites and have valid auth
    final sourcesWithFavorites = sources.where((s) {
      return s.favorites != null && _hasAuth(s);
    }).toList();

    if (sourcesWithFavorites.isEmpty) {
      state = state.copyWith(
        error: '没有已登录的源站支持收藏功能',
        favoritesBySource: const {},
      );
      return;
    }

    // Set initial source if not set
    final selectedSourceId = state.selectedSourceId ?? sourcesWithFavorites.first.id;

    // Determine category to use
    String? categoryId = forCategory ?? state.selectedCategory;
    if (categoryId == null && state.selectedSourceId != null) {
      categoryId = state.selectedCategoryBySource[state.selectedSourceId];
    }
    categoryId ??= sourcesWithFavorites.first.favorites?.defaultCategoryId;

    state = state.copyWith(
      isLoading: true,
      error: null,
      selectedSourceId: selectedSourceId,
    );

    try {
      final results = await Future.wait(
        sourcesWithFavorites.map((source) async {
          final extraHeaders = _buildAuthHeaders(source);
          // Extract userId from cookie or OAuth token
          String? userId;
          if (source.auth.oauth.enabled) {
            final oauthTokens = _ref.read(sourceOAuthProvider);
            final token = oauthTokens[source.id] as SourceOAuthToken?;
            userId = token?.userId;
          }
          if (userId == null) {
            userId = _ref.read(sourceCookiesProvider.notifier).extractPixivUserId(source.id);
          }
          // Use source-specific category, defaulting to source's own default
          final sourceCategory = forCategory ?? state.selectedCategoryBySource[source.id] ?? source.favorites?.defaultCategoryId;
          final favorites = await _ref.read(sourceRuntimeServiceProvider).favorites(
                source,
                extraHeaders: extraHeaders,
                userId: userId,
                categoryId: sourceCategory,
              );
          return MapEntry(source.id, favorites);
        }),
      );

      final newFavorites = Map<String, List<SourceMediaListing>>.from(state.favoritesBySource);
      final newCategories = Map<String, String>.from(state.selectedCategoryBySource);

      for (final entry in results) {
        newFavorites[entry.key] = entry.value;
        if (categoryId != null) {
          newCategories[entry.key] = categoryId;
        }
      }

      state = state.copyWith(
        isLoading: false,
        favoritesBySource: newFavorites,
        selectedCategoryBySource: newCategories,
      );
    } catch (error) {
      debugPrint('[LibraryController] loadFavorites() - error: $error');
      state = state.copyWith(
        isLoading: false,
        error: '加载收藏失败: $error',
      );
    }
  }

  void selectSource(String sourceId) {
    state = state.copyWith(selectedSourceId: sourceId);
  }

  void selectCategory(String sourceId, String categoryId) {
    final newCategories = Map<String, String>.from(state.selectedCategoryBySource);
    newCategories[sourceId] = categoryId;
    state = state.copyWith(selectedCategoryBySource: newCategories);
    // Reload favorites - per-source category will be read from selectedCategoryBySource
    loadFavorites();
  }

  void refreshFavorites() {
    loadFavorites();
  }

  Future<void> addToFavorites({
    required String sourceId,
    required SourceMediaListing listing,
    required String categoryId,
  }) async {
    // Cloud favorites addition requires source-specific implementation
    // For now, this is a placeholder - actual implementation would need
    // source-specific POST APIs to add favorites
    throw UnimplementedError('云收藏添加功能待实现');
  }

  Map<String, String>? _buildAuthHeaders(dynamic source) {
    // Check JWT token first (for ASMR.one and similar)
    if (source.auth.mode == 'jwt') {
      final jwtTokens = _ref.read(sourceJwtTokensProvider);
      final token = jwtTokens[source.id];
      if (token != null && token.isNotEmpty) {
        debugPrint('[LibraryController] Using JWT token for ${source.id}, token length: ${token.length}');
        return {'Authorization': 'Bearer $token'};
      }
      debugPrint('[LibraryController] JWT mode but no token stored for ${source.id}');
    }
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

  bool _hasAuth(dynamic source) {
    // Check JWT token first (for ASMR.one and similar)
    if (source.auth.jwtToken != null && source.auth.jwtToken!.isNotEmpty) {
      final jwtTokens = _ref.read(sourceJwtTokensProvider);
      final token = jwtTokens[source.id];
      if (token != null && token.isNotEmpty) {
        return true;
      }
    }
    // Check OAuth first
    final oauthTokens = _ref.read(sourceOAuthProvider);
    if (source.auth.oauth.enabled) {
      final token = oauthTokens[source.id] as SourceOAuthToken?;
      if (token != null && !token.isExpired) {
        return true;
      }
    }
    // Fall back to cookie
    final cookies = _ref.read(sourceCookiesProvider);
    return cookies[source.id] != null && cookies[source.id]!.isNotEmpty;
  }
}

final libraryProvider =
    StateNotifierProvider<LibraryController, LibraryState>(
  (ref) => LibraryController(ref),
);
