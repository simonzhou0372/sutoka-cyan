import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/source_runtime_models.dart';
import 'network_image_with_headers.dart';

class SourceMediaCard extends StatelessWidget {
  const SourceMediaCard({
    super.key,
    required this.item,
    required this.sourceId,
    required this.sourceName,
    required this.imageHeaders,
    required this.onTagTap,
    this.preview,
  });

  final SourceMediaListing item;
  final String sourceId;
  final String sourceName;
  final Map<String, String>? imageHeaders;
  final ValueChanged<String> onTagTap;
  final SourceResolvedMedia? preview;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.push(
            '/media',
            extra: SourceMediaRoutePayload(
              sourceId: sourceId,
              sourceName: sourceName,
              listing: item,
              preview: preview,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: Colors.white.withValues(alpha: 0.45),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PreviewImage(
                  url: item.coverUrl,
                  headers: imageHeaders,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                      ),
                      if (item.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.black.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                      if (item.tags.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: item.tags
                              .take(6)
                              .map(
                                (tag) => _TagChip(
                                  text: tag,
                                  onTap: () => onTagTap(tag),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewImage extends StatelessWidget {
  const _PreviewImage({
    required this.url,
    required this.headers,
  });

  final String url;
  final Map<String, String>? headers;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: 88,
        height: 118,
        child: url.isEmpty
            ? _fallback()
            : NetworkImageWithHeaders(
                url: url,
                headers: headers,
                borderRadius: BorderRadius.circular(18),
              ),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      color: const Color(0xFFE4ECFF),
      alignment: Alignment.center,
      child: const Icon(Icons.image_rounded),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 88),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: Colors.white.withValues(alpha: 0.62),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11),
        ),
      ),
    );
  }
}
