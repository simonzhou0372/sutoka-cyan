import 'media_type.dart';

class SourceMediaListing {
  const SourceMediaListing({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    required this.tags,
    required this.detailUrl,
  });

  final String id;
  final String title;
  final String subtitle;
  final String coverUrl;
  final List<String> tags;
  final String detailUrl;
}

class SourceResolvedLink {
  const SourceResolvedLink({
    required this.label,
    required this.url,
    this.type = 'file',
    this.children = const [],
  });

  final String label;
  final String url;
  final String type; // 'file' or 'folder'
  final List<SourceResolvedLink> children;
}

class SourceTagSuggestion {
  const SourceTagSuggestion({
    required this.text,
    required this.popularity,
  });

  final String text;
  final int popularity;
}

class SourceResolvedMedia {
  const SourceResolvedMedia({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.coverUrl,
    required this.galleryUrls,
    required this.streams,
    required this.downloads,
    this.currentPath = const [],
    this.hasMore = false,
  });

  final String id;
  final MediaType type;
  final String title;
  final String description;
  final String coverUrl;
  final List<String> galleryUrls;
  final List<SourceResolvedLink> streams;
  final List<SourceResolvedLink> downloads;
  final List<String> currentPath; // folder navigation path
  final bool hasMore; // indicates if current items are from a folder
}

class SourceMediaRoutePayload {
  const SourceMediaRoutePayload({
    required this.sourceId,
    required this.sourceName,
    required this.listing,
    this.preview,
  });

  final String sourceId;
  final String sourceName;
  final SourceMediaListing listing;
  final SourceResolvedMedia? preview;
}
