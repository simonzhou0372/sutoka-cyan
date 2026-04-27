import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/models/source_oauth_token.dart';

class SourceOAuthController extends StateNotifier<Map<String, SourceOAuthToken>> {
  SourceOAuthController() : super(const {}) {
    _hydrate();
  }

  static const _storageKey = 'source.oauth.tokens';

  Future<void> _hydrate() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      state = decoded.map(
        (key, value) => MapEntry(
          key,
          SourceOAuthToken.fromJson(value as Map<String, dynamic>),
        ),
      );
    } catch (e) {
      // If decoding fails, start fresh
      state = {};
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final json = state.map((key, value) => MapEntry(key, value.toJson()));
    await prefs.setString(_storageKey, jsonEncode(json));
  }

  Future<void> setToken(String sourceId, SourceOAuthToken token) async {
    final next = {...state, sourceId: token};
    state = next;
    await _persist();
  }

  Future<void> clearToken(String sourceId) async {
    final next = {...state}..remove(sourceId);
    state = next;
    await _persist();
  }

  SourceOAuthToken? getToken(String sourceId) {
    return state[sourceId];
  }

  bool hasValidToken(String sourceId) {
    final token = state[sourceId];
    if (token == null) return false;
    if (token.isExpired) return false;
    return true;
  }

  bool needsRefresh(String sourceId) {
    final token = state[sourceId];
    if (token == null) return false;
    return token.needsRefresh;
  }
}

final sourceOAuthProvider =
    StateNotifierProvider<SourceOAuthController, Map<String, SourceOAuthToken>>(
  (ref) => SourceOAuthController(),
);
