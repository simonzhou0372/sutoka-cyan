import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/models/source_runtime_models.dart';

class LocalFavoriteItem {
  const LocalFavoriteItem({
    required this.listing,
    required this.sourceId,
    required this.sourceName,
    required this.addedAt,
  });

  final SourceMediaListing listing;
  final String sourceId;
  final String sourceName;
  final DateTime addedAt;

  Map<String, dynamic> toJson() => {
        'listing': {
          'id': listing.id,
          'title': listing.title,
          'subtitle': listing.subtitle,
          'coverUrl': listing.coverUrl,
          'tags': listing.tags,
          'detailUrl': listing.detailUrl,
        },
        'sourceId': sourceId,
        'sourceName': sourceName,
        'addedAt': addedAt.toIso8601String(),
      };

  factory LocalFavoriteItem.fromJson(Map<String, dynamic> json) {
    return LocalFavoriteItem(
      listing: SourceMediaListing(
        id: json['listing']['id'] as String,
        title: json['listing']['title'] as String,
        subtitle: json['listing']['subtitle'] as String? ?? '',
        coverUrl: json['listing']['coverUrl'] as String? ?? '',
        tags: (json['listing']['tags'] as List<dynamic>?)?.cast<String>() ?? [],
        detailUrl: json['listing']['detailUrl'] as String? ?? '',
      ),
      sourceId: json['sourceId'] as String,
      sourceName: json['sourceName'] as String,
      addedAt: DateTime.parse(json['addedAt'] as String),
    );
  }
}

class LocalFavoritesState {
  const LocalFavoritesState({
    this.items = const [],
    this.isLoading = false,
    this.error,
  });

  final List<LocalFavoriteItem> items;
  final bool isLoading;
  final String? error;

  LocalFavoritesState copyWith({
    List<LocalFavoriteItem>? items,
    bool? isLoading,
    String? error,
  }) {
    return LocalFavoritesState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class LocalFavoritesController extends StateNotifier<LocalFavoritesState> {
  LocalFavoritesController() : super(const LocalFavoritesState()) {
    _load();
  }

  static const _storageKey = 'local_favorites';

  Future<void> _load() async {
    state = state.copyWith(isLoading: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_storageKey);
      if (jsonStr != null) {
        final List<dynamic> jsonList = jsonDecode(jsonStr);
        final items = jsonList
            .map((e) => LocalFavoriteItem.fromJson(e as Map<String, dynamic>))
            .toList();
        state = state.copyWith(items: items, isLoading: false);
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '$e');
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = state.items.map((e) => e.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(jsonList));
  }

  Future<void> addFavorite({
    required SourceMediaListing listing,
    required String sourceId,
    required String sourceName,
  }) async {
    // Check if already exists
    if (state.items.any((e) =>
        e.listing.id == listing.id && e.sourceId == sourceId)) {
      return;
    }
    final newItem = LocalFavoriteItem(
      listing: listing,
      sourceId: sourceId,
      sourceName: sourceName,
      addedAt: DateTime.now(),
    );
    final updated = [...state.items, newItem];
    state = state.copyWith(items: updated);
    await _save();
  }

  Future<void> removeFavorite({
    required String listingId,
    required String sourceId,
  }) async {
    final updated = state.items
        .where((e) =>
            !(e.listing.id == listingId && e.sourceId == sourceId))
        .toList();
    state = state.copyWith(items: updated);
    await _save();
  }

  bool isFavorite({
    required String listingId,
    required String sourceId,
  }) {
    return state.items.any((e) =>
        e.listing.id == listingId && e.sourceId == sourceId);
  }
}

final localFavoritesProvider =
    StateNotifierProvider<LocalFavoritesController, LocalFavoritesState>(
  (ref) => LocalFavoritesController(),
);
