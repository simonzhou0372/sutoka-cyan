import 'media_type.dart';
import 'source_runtime_models.dart';

enum DetailSectionType {
  heroCover,
  titleBlock,
  metaChips,
  tagList,
  streamList,
  downloadList,
  galleryGrid,
  htmlBlock,
  descriptionBlock,
  statsBlock,
  actionsBlock,
}

class DetailSectionConfig {
  const DetailSectionConfig({
    required this.type,
    this.fields,
    this.field,
    this.showLabel = true,
  });

  final DetailSectionType type;
  final List<String>? fields;
  final String? field;
  final bool showLabel;

  factory DetailSectionConfig.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String? ?? 'titleBlock';
    final type = DetailSectionType.values.firstWhere(
      (t) => t.name == typeStr,
      orElse: () => DetailSectionType.titleBlock,
    );
    return DetailSectionConfig(
      type: type,
      fields: (json['fields'] as List<dynamic>?)?.map((e) => '$e').toList(),
      field: json['field'] as String?,
      showLabel: json['showLabel'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        if (fields != null) 'fields': fields,
        if (field != null) 'field': field,
        'showLabel': showLabel,
      };
}

class DetailLayoutConfig {
  const DetailLayoutConfig({
    this.sections = const [],
  });

  final List<DetailSectionConfig> sections;

  factory DetailLayoutConfig.fromJson(Map<String, dynamic> json) {
    final sectionsJson = json['sections'] as List<dynamic>? ?? [];
    return DetailLayoutConfig(
      sections: sectionsJson
          .map((e) => DetailSectionConfig.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'sections': sections.map((e) => e.toJson()).toList(),
      };

  static const DetailLayoutConfig defaultConfig = DetailLayoutConfig(
    sections: [
      DetailSectionConfig(type: DetailSectionType.heroCover),
      DetailSectionConfig(type: DetailSectionType.titleBlock),
      DetailSectionConfig(type: DetailSectionType.metaChips),
      DetailSectionConfig(type: DetailSectionType.tagList),
      DetailSectionConfig(type: DetailSectionType.descriptionBlock),
      DetailSectionConfig(type: DetailSectionType.streamList),
      DetailSectionConfig(type: DetailSectionType.downloadList),
      DetailSectionConfig(type: DetailSectionType.galleryGrid),
      DetailSectionConfig(type: DetailSectionType.actionsBlock),
    ],
  );
}

class DetailMappingConfig {
  const DetailMappingConfig({
    this.title,
    this.description,
    this.cover,
    this.streams,
    this.downloads,
    this.galleryUrls,
    this.tags,
    this.author,
    this.stats,
    this.extras,
    this.language,
    this.pages,
    this.favoritedCount,
    this.rating,
    this.uploader,
    this.uploadedDate,
    this.category,
    this.originalSize,
    this.currentSize,
    this.resolution,
  });

  final String? title;
  final String? description;
  final String? cover;
  final String? streams;
  final String? downloads;
  final String? galleryUrls;
  final String? tags;
  final String? author;
  final String? stats;
  final Map<String, String>? extras;
  final String? language;
  final String? pages;
  final String? favoritedCount;
  final String? rating;
  final String? uploader;
  final String? uploadedDate;
  final String? category;
  final String? originalSize;
  final String? currentSize;
  final String? resolution;

  factory DetailMappingConfig.fromJson(Map<String, dynamic> json) {
    return DetailMappingConfig(
      title: json['title'] as String?,
      description: json['description'] as String?,
      cover: json['cover'] as String?,
      streams: json['streams'] as String?,
      downloads: json['downloads'] as String?,
      galleryUrls: json['galleryUrls'] as String?,
      tags: json['tags'] as String?,
      author: json['author'] as String?,
      stats: json['stats'] as String?,
      extras: (json['extras'] as Map<String, dynamic>?)?.map(
        (k, v) => MapEntry(k, '$v'),
      ),
      language: json['language'] as String?,
      pages: json['pages'] as String?,
      favoritedCount: json['favoritedCount'] as String?,
      rating: json['rating'] as String?,
      uploader: json['uploader'] as String?,
      uploadedDate: json['uploadedDate'] as String?,
      category: json['category'] as String?,
      originalSize: json['originalSize'] as String?,
      currentSize: json['currentSize'] as String?,
      resolution: json['resolution'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        if (title != null) 'title': title,
        if (description != null) 'description': description,
        if (cover != null) 'cover': cover,
        if (streams != null) 'streams': streams,
        if (downloads != null) 'downloads': downloads,
        if (galleryUrls != null) 'galleryUrls': galleryUrls,
        if (tags != null) 'tags': tags,
        if (author != null) 'author': author,
        if (stats != null) 'stats': stats,
        if (extras != null) 'extras': extras,
        if (language != null) 'language': language,
        if (pages != null) 'pages': pages,
        if (favoritedCount != null) 'favoritedCount': favoritedCount,
        if (rating != null) 'rating': rating,
        if (uploader != null) 'uploader': uploader,
        if (uploadedDate != null) 'uploadedDate': uploadedDate,
        if (category != null) 'category': category,
        if (originalSize != null) 'originalSize': originalSize,
        if (currentSize != null) 'currentSize': currentSize,
        if (resolution != null) 'resolution': resolution,
      };
}

class SourceResolvedMeta {
  const SourceResolvedMeta({
    this.author,
    this.language,
    this.pages,
    this.favoritedCount,
    this.rating,
    this.uploader,
    this.uploadedDate,
    this.category,
    this.originalSize,
    this.currentSize,
    this.resolution,
    this.extras = const {},
  });

  final String? author;
  final String? language;
  final String? pages;
  final String? favoritedCount;
  final String? rating;
  final String? uploader;
  final String? uploadedDate;
  final String? category;
  final String? originalSize;
  final String? currentSize;
  final String? resolution;
  final Map<String, String> extras;

  factory SourceResolvedMeta.fromJson(Map<String, dynamic> json) {
    return SourceResolvedMeta(
      author: json['author'] as String?,
      language: json['language'] as String?,
      pages: json['pages'] as String?,
      favoritedCount: json['favoritedCount'] as String?,
      rating: json['rating'] as String?,
      uploader: json['uploader'] as String?,
      uploadedDate: json['uploadedDate'] as String?,
      category: json['category'] as String?,
      originalSize: json['originalSize'] as String?,
      currentSize: json['currentSize'] as String?,
      resolution: json['resolution'] as String?,
      extras: (json['extras'] as Map<String, dynamic>?)?.map(
        (k, v) => MapEntry(k, '$v'),
      ) ?? {},
    );
  }

  Map<String, dynamic> toJson() => {
        if (author != null) 'author': author,
        if (language != null) 'language': language,
        if (pages != null) 'pages': pages,
        if (favoritedCount != null) 'favoritedCount': favoritedCount,
        if (rating != null) 'rating': rating,
        if (uploader != null) 'uploader': uploader,
        if (uploadedDate != null) 'uploadedDate': uploadedDate,
        if (category != null) 'category': category,
        if (originalSize != null) 'originalSize': originalSize,
        if (currentSize != null) 'currentSize': currentSize,
        if (resolution != null) 'resolution': resolution,
        'extras': extras,
      };

  bool get isEmpty =>
      author == null &&
      language == null &&
      pages == null &&
      favoritedCount == null &&
      rating == null &&
      uploader == null &&
      uploadedDate == null &&
      category == null &&
      originalSize == null &&
      currentSize == null &&
      resolution == null &&
      extras.isEmpty;

  List<MapEntry<String, String>> toList() {
    final entries = <MapEntry<String, String>>[];
    if (category != null) entries.add(MapEntry('分类', category!));
    if (language != null) entries.add(MapEntry('语言', language!));
    if (uploader != null) entries.add(MapEntry('上传者', uploader!));
    if (uploadedDate != null) entries.add(MapEntry('上传日期', uploadedDate!));
    if (author != null) entries.add(MapEntry('作者', author!));
    if (pages != null) entries.add(MapEntry('页数', pages!));
    if (resolution != null) entries.add(MapEntry('分辨率', resolution!));
    if (originalSize != null) entries.add(MapEntry('原始大小', originalSize!));
    if (currentSize != null) entries.add(MapEntry('当前大小', currentSize!));
    if (favoritedCount != null) entries.add(MapEntry('收藏数', favoritedCount!));
    if (rating != null) entries.add(MapEntry('评分', rating!));
    for (final entry in extras.entries) {
      entries.add(entry);
    }
    return entries;
  }
}

class SourceResolvedMediaExtended {
  const SourceResolvedMediaExtended({
    required this.media,
    this.meta = const SourceResolvedMeta(),
    this.layoutConfig,
    this.mappingConfig,
  });

  final SourceResolvedMedia media;
  final SourceResolvedMeta meta;
  final DetailLayoutConfig? layoutConfig;
  final DetailMappingConfig? mappingConfig;

  String get title => media.title;
  String get description => media.description;
  String get coverUrl => media.coverUrl;
  List<String> get galleryUrls => media.galleryUrls;
  List<SourceResolvedLink> get streams => media.streams;
  List<SourceResolvedLink> get downloads => media.downloads;
  MediaType get type => media.type;
  String get id => media.id;
}
