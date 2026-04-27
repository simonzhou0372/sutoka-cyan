import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_oauth_token.dart';

class SourceOAuthService {
  SourceOAuthService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String buildAuthorizationUrl(SourceOAuthConfig config) {
    if (config.authorizationUrl == null) {
      throw Exception('OAuth authorization URL not configured');
    }

    final params = <String, String>{
      'client_id': config.clientId ?? '',
      'redirect_uri': config.redirectUri ?? '',
      'response_type': 'code',
      'scope': config.scopes.join(' '),
    };

    final queryString = params.entries
        .where((e) => e.value.isNotEmpty)
        .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');

    return '${config.authorizationUrl}?$queryString';
  }

  String? extractAuthCodeFromCallback(String callbackUrl, String tokenPathInCallback) {
    try {
      final uri = Uri.parse(callbackUrl);
      return uri.queryParameters[tokenPathInCallback];
    } catch (e) {
      debugPrint('SourceOAuthService - failed to extract auth code from callback: $e');
      return null;
    }
  }

  Future<SourceOAuthToken> exchangeCodeForToken({
    required SourceOAuthConfig config,
    required String code,
  }) async {
    if (config.tokenUrl == null) {
      throw Exception('OAuth token URL not configured');
    }

    final body = {
      'grant_type': 'authorization_code',
      'client_id': config.clientId ?? '',
      'client_secret': config.clientSecret ?? '',
      'code': code,
      'redirect_uri': config.redirectUri ?? '',
    };

    try {
      final response = await _client.post(
        Uri.parse(config.tokenUrl!),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'application/json',
        },
        body: body.entries
            .where((e) => e.value.isNotEmpty)
            .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
            .join('&'),
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Token exchange failed: ${response.statusCode} ${response.body}');
      }

      final json = jsonDecode(response.body);

      return _parseTokenResponse(json);
    } catch (e) {
      debugPrint('SourceOAuthService - token exchange error: $e');
      rethrow;
    }
  }

  Future<SourceOAuthToken> refreshToken({
    required SourceOAuthConfig config,
    required String refreshToken,
    String? accessToken,
  }) async {
    if (config.tokenUrl == null) {
      throw Exception('OAuth token URL not configured');
    }

    final body = {
      'grant_type': 'refresh_token',
      'client_id': config.clientId ?? '',
      'client_secret': config.clientSecret ?? '',
      'refresh_token': refreshToken,
    };

    try {
      final response = await _client.post(
        Uri.parse(config.tokenUrl!),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'application/json',
          if (accessToken != null) 'Authorization': 'Bearer $accessToken',
        },
        body: body.entries
            .where((e) => e.value.isNotEmpty)
            .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
            .join('&'),
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Token refresh failed: ${response.statusCode} ${response.body}');
      }

      final json = jsonDecode(response.body);
      return _parseTokenResponse(json);
    } catch (e) {
      debugPrint('SourceOAuthService - token refresh error: $e');
      rethrow;
    }
  }

  SourceOAuthToken _parseTokenResponse(Map<String, dynamic> json) {
    final accessToken = json['access_token'] as String?;
    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('No access token in response');
    }

    final refreshToken = json['refresh_token'] as String?;
    final expiresIn = json['expires_in'] as int?;
    DateTime? expiresAt;
    if (expiresIn != null) {
      expiresAt = DateTime.now().add(Duration(seconds: expiresIn));
    }

    final extra = <String, String>{};
    // Store common fields that might be useful
    for (final key in ['user_id', 'username', 'display_name']) {
      if (json.containsKey(key) && json[key] != null) {
        extra[key] = '${json[key]}';
      }
    }

    return SourceOAuthToken(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiresAt,
      userId: json['user_id']?.toString(),
      extra: extra,
    );
  }

  void dispose() {
    _client.close();
  }
}
