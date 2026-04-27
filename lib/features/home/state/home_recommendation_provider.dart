import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/media_type.dart';
import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_oauth_token.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/providers/app_providers.dart';

class HomeRecommendationSection {
  const HomeRecommendationSection({
    required this.source,
    required this.keyword,
    required this.items,
  });

  final SourceConfig source;
  final String keyword;
  final List<SourceMediaListing> items;
}

final homeRecommendationsProvider =
    FutureProvider<List<HomeRecommendationSection>>((ref) async {
  final sources = ref.watch(sourceConfigsProvider);
  final cookies = ref.watch(sourceCookiesProvider);
  final oauthTokens = ref.watch(sourceOAuthProvider);
  final runtime = ref.watch(sourceRuntimeServiceProvider);

  if (sources.isEmpty) {
    return const [];
  }

  final futures = sources.map((source) async {
    final keyword = _recommendKeyword(source);
    try {
      final items = await runtime
          .search(
            source,
            keyword: keyword,
            extraHeaders: _buildAuthHeaders(source, cookies, oauthTokens),
          )
          .timeout(const Duration(seconds: 12));
      if (items.isEmpty) {
        return null;
      }
      return HomeRecommendationSection(
        source: source,
        keyword: keyword,
        items: items.take(6).toList(),
      );
    } catch (_) {
      return null;
    }
  });

  final sections = await Future.wait(futures);
  return sections.whereType<HomeRecommendationSection>().toList();
});

Map<String, String>? _buildAuthHeaders(
  SourceConfig source,
  Map<String, String> cookies,
  Map<String, dynamic> oauthTokens,
) {
  // Check OAuth first
  if (source.auth.oauth.enabled) {
    final token = oauthTokens[source.id] as SourceOAuthToken?;
    if (token != null && !token.isExpired) {
      return {'Authorization': 'Bearer ${token.accessToken}'};
    }
  }
  // Fall back to cookie
  final cookie = cookies[source.id];
  if (cookie != null && cookie.isNotEmpty) {
    return {'Cookie': cookie.trim()};
  }
  return null;
}

String _recommendKeyword(SourceConfig source) {
  // Use configured homepageKeyword if available
  if (source.homepageKeyword != null && source.homepageKeyword!.isNotEmpty) {
    return source.homepageKeyword!;
  }

  // Fall back to media type heuristics
  if (source.mediaTypes.contains(MediaType.video)) {
    return 'popular';
  }
  if (source.mediaTypes.contains(MediaType.audio)) {
    return 'voice';
  }
  if (source.mediaTypes.contains(MediaType.manga)) {
    return 'comic';
  }
  return 'art';
}
