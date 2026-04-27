import 'package:flutter/material.dart';

import '../models/detail_layout_config.dart';
import '../models/source_runtime_models.dart';
import 'glass_panel.dart';

class DetailSectionRenderer extends StatelessWidget {
  const DetailSectionRenderer({
    super.key,
    required this.sections,
    required this.media,
    required this.meta,
    this.onStreamTap,
    this.onDownloadTap,
    this.onGalleryItemTap,
    this.sourceName,
    this.imageHeaders,
  });

  final List<DetailSectionConfig> sections;
  final SourceResolvedMedia media;
  final SourceResolvedMeta meta;
  final void Function(SourceResolvedLink)? onStreamTap;
  final void Function(SourceResolvedLink)? onDownloadTap;
  final void Function(String url, int index)? onGalleryItemTap;
  final String? sourceName;
  final Map<String, String>? imageHeaders;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections.map((section) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _buildSection(context, section),
        );
      }).toList(),
    );
  }

  Widget _buildSection(BuildContext context, DetailSectionConfig section) {
    switch (section.type) {
      case DetailSectionType.heroCover:
        return _HeroCoverSection(coverUrl: media.coverUrl);
      case DetailSectionType.titleBlock:
        return _TitleBlockSection(title: media.title);
      case DetailSectionType.metaChips:
        if (meta.isEmpty) return const SizedBox.shrink();
        return _MetaChipsSection(meta: meta);
      case DetailSectionType.tagList:
        return const SizedBox.shrink();
      case DetailSectionType.streamList:
        if (media.streams.isEmpty) return const SizedBox.shrink();
        return _StreamListSection(
          streams: media.streams,
          onTap: onStreamTap,
        );
      case DetailSectionType.downloadList:
        if (media.downloads.isEmpty) return const SizedBox.shrink();
        return _DownloadListSection(
          downloads: media.downloads,
          onTap: onDownloadTap,
        );
      case DetailSectionType.galleryGrid:
        if (media.galleryUrls.isEmpty) return const SizedBox.shrink();
        return _GalleryGridSection(
          urls: media.galleryUrls,
          onItemTap: onGalleryItemTap,
          imageHeaders: imageHeaders,
        );
      case DetailSectionType.htmlBlock:
        return const SizedBox.shrink();
      case DetailSectionType.descriptionBlock:
        if (media.description.isEmpty) return const SizedBox.shrink();
        return _DescriptionBlockSection(description: media.description);
      case DetailSectionType.statsBlock:
        return const SizedBox.shrink();
      case DetailSectionType.actionsBlock:
        return const SizedBox.shrink();
    }
  }
}

class _HeroCoverSection extends StatelessWidget {
  const _HeroCoverSection({required this.coverUrl});

  final String coverUrl;

  @override
  Widget build(BuildContext context) {
    if (coverUrl.isEmpty) {
      return _fallback(context);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Image.network(
        coverUrl,
        height: 280,
        width: double.infinity,
        fit: BoxFit.cover,
        headers: const {},
        errorBuilder: (_, __, ___) => _fallback(context),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            height: 280,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: Colors.white.withValues(alpha: 0.4),
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
        },
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    return Container(
      height: 280,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [Color(0xFFBFD4FF), Color(0xFFFFD5DB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: const Icon(Icons.image_rounded, size: 64),
    );
  }
}

class _TitleBlockSection extends StatelessWidget {
  const _TitleBlockSection({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }
}

class _MetaChipsSection extends StatelessWidget {
  const _MetaChipsSection({required this.meta});

  final SourceResolvedMeta meta;

  @override
  Widget build(BuildContext context) {
    final items = meta.toList();
    if (items.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((entry) {
        return GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                entry.key,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 6),
              Text(entry.value, style: const TextStyle(fontSize: 13)),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _StreamListSection extends StatelessWidget {
  const _StreamListSection({
    required this.streams,
    this.onTap,
  });

  final List<SourceResolvedLink> streams;
  final void Function(SourceResolvedLink)? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.play_circle_fill_rounded,
                  color: Theme.of(context).colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                '播放资源',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...streams.map((stream) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () => onTap?.call(stream),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.play_arrow_rounded, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          stream.label,
                          style: const TextStyle(fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded, size: 16),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _DownloadListSection extends StatelessWidget {
  const _DownloadListSection({
    required this.downloads,
    this.onTap,
  });

  final List<SourceResolvedLink> downloads;
  final void Function(SourceResolvedLink)? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.download_rounded,
                  color: Theme.of(context).colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                '下载资源',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...downloads.map((download) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                onTap: () => onTap?.call(download),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.save_alt_rounded, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          download.label,
                          style: const TextStyle(fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded, size: 16),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _GalleryGridSection extends StatelessWidget {
  const _GalleryGridSection({
    required this.urls,
    this.onItemTap,
    this.imageHeaders,
  });

  final List<String> urls;
  final void Function(String url, int index)? onItemTap;
  final Map<String, String>? imageHeaders;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.photo_library_rounded,
                color: Theme.of(context).colorScheme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              '图库 (${urls.length})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 0.7,
          ),
          itemCount: urls.length > 12 ? 12 : urls.length,
          itemBuilder: (context, index) {
            final url = urls[index];
            return GestureDetector(
              onTap: () => onItemTap?.call(url, index),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  headers: imageHeaders,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.broken_image_rounded),
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      color: Colors.grey.shade100,
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        if (urls.length > 12) ...[
          const SizedBox(height: 8),
          Center(
            child: Text(
              '还有 ${urls.length - 12} 张图片...',
              style: TextStyle(
                color: Theme.of(context).colorScheme.secondary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DescriptionBlockSection extends StatelessWidget {
  const _DescriptionBlockSection({required this.description});

  final String description;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.description_rounded,
                  color: Theme.of(context).colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                '简介',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
