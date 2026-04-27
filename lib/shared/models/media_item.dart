import 'media_type.dart';

class MediaItem {
  const MediaItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.coverColorHex,
    required this.tags,
    required this.sourceName,
    this.progressLabel,
    this.description = '',
  });

  final String id;
  final String title;
  final String subtitle;
  final MediaType type;
  final String coverColorHex;
  final List<String> tags;
  final String sourceName;
  final String? progressLabel;
  final String description;
}
