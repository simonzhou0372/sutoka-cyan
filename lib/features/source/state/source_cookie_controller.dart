import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SourceCookieController extends StateNotifier<Map<String, String>> {
  SourceCookieController() : super(const {}) {
    _hydrate();
  }

  static const _storageKey = 'source.cookies';

  Future<void> _hydrate() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return;
    }
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      state = decoded.map((key, value) => MapEntry('$key', '$value'));
    }
  }

  Future<void> setCookie(String sourceId, String rawCookie) async {
    final next = {...state, sourceId: rawCookie.trim()};
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(next));
  }

  Future<void> setCookieParts(
    String sourceId,
    Map<String, String> cookieParts,
  ) async {
    final rawCookie = cookieParts.entries
        .where((entry) => entry.key.trim().isNotEmpty)
        .map((entry) => '${entry.key}=${entry.value}')
        .join('; ');
    await setCookie(sourceId, rawCookie);
  }

  Future<void> clearCookie(String sourceId) async {
    final next = {...state}..remove(sourceId);
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(next));
  }

  String? extractPixivUserId(String sourceId) {
    final cookie = state[sourceId];
    if (cookie == null || cookie.isEmpty) {
      return null;
    }
    // PHPSESSID format: "userId_randomstring"
    final match = RegExp(r'(\d+)_\w+').firstMatch(cookie);
    return match?.group(1);
  }
}

class SourceJwtTokenController extends StateNotifier<Map<String, String>> {
  SourceJwtTokenController() : super(const {}) {
    _hydrate();
  }

  static const _storageKey = 'source.jwt_tokens';

  Future<void> _hydrate() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return;
    }
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      state = decoded.map((key, value) => MapEntry('$key', '$value'));
    }
  }

  Future<void> setToken(String sourceId, String token) async {
    final next = {...state, sourceId: token.trim()};
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(next));
  }

  Future<void> clearToken(String sourceId) async {
    final next = {...state}..remove(sourceId);
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(next));
  }
}
