import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_oauth_token.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/glass_panel.dart';
import '../../../shared/widgets/network_image_with_headers.dart';
import '../../../shared/providers/app_providers.dart' show historyProvider;
import '../state/media_player_controller.dart';
import 'fullscreen_player_page.dart';

final _mediaDetailProvider = FutureProvider.autoDispose
    .family<SourceResolvedMedia, SourceMediaRoutePayload>(
  (ref, payload) async {
    final sources = ref.watch(sourceConfigsProvider);
    SourceConfig? source;
    for (final item in sources) {
      if (item.id == payload.sourceId) {
        source = item;
        break;
      }
    }

    if (payload.preview != null) {
      return payload.preview!;
    }
    if (source == null) {
      throw Exception('未找到对应源站配置: ${payload.sourceId}');
    }

    // No JWT for now - causing issues
    Map<String, String>? extraHeaders;
    if (source.auth.oauth.enabled) {
      final oauthTokens = ref.watch(sourceOAuthProvider);
      final token = oauthTokens[source.id] as SourceOAuthToken?;
      if (token != null && !token.isExpired) {
        extraHeaders = {'Authorization': 'Bearer ${token.accessToken}'};
      }
    }

    return ref.read(sourceRuntimeServiceProvider).resolve(
          source,
          id: payload.listing.id,
          extraHeaders: extraHeaders,
        );
  },
);

class MediaDetailPage extends ConsumerStatefulWidget {
  const MediaDetailPage({super.key, required this.payload});

  final SourceMediaRoutePayload? payload;

  @override
  ConsumerState<MediaDetailPage> createState() => _MediaDetailPageState();
}

class _MediaDetailPageState extends ConsumerState<MediaDetailPage> {
  int _displayedImageCount = 5;
  SourceResolvedMedia? _currentPreview;
  List<String> _currentFolderPath = [];
  List<SourceResolvedLink> _displayedStreams = [];
  List<SourceResolvedLink> _displayedDownloads = [];
  final List<List<SourceResolvedLink>> _folderHistory = [];

  @override
  Widget build(BuildContext context) {
    if (widget.payload == null) {
      return const Scaffold(
        body: SafeArea(
          child: Center(child: Text('没有可展示的详情内容。')),
        ),
      );
    }

    final settings = ref.watch(appSettingsProvider);
    final previewAsync = ref.watch(_mediaDetailProvider(widget.payload!));

    previewAsync.whenData((preview) {
      if (_currentPreview?.id != preview.id) {
        _currentPreview = preview;
        _currentFolderPath = [];
        _displayedStreams = List.from(preview.streams);
        _displayedDownloads = List.from(preview.downloads);
        _folderHistory.clear();
        ref.read(historyProvider.notifier).addToHistory(
              widget.payload!.listing,
              widget.payload!.sourceId,
            );
      }
    });

    return Scaffold(
      body: SafeArea(
        child: previewAsync.when(
          data: (preview) => _buildContent(context, ref, preview, settings),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => _buildError(context, ref, error),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    SourceResolvedMedia preview,
    dynamic settings,
  ) {
    final savePath = _preferredSavePath(preview, settings.downloadPath, settings.imageSavePath);

    final sources = ref.watch(sourceConfigsProvider);
    SourceConfig? source;
    for (final item in sources) {
      if (item.id == widget.payload!.sourceId) {
        source = item;
        break;
      }
    }
    final cookie = ref.watch(sourceCookiesProvider)[widget.payload!.sourceId];
    final imageHeaders = _buildImageHeaders(source, cookie);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          floating: true,
          snap: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(widget.payload!.sourceName, style: const TextStyle(fontSize: 16)),
          actions: [
            if (preview.streams.isNotEmpty)
              IconButton(
                onPressed: () => _launchUrl(preview.streams.first.url),
                icon: const Icon(Icons.play_circle_fill_rounded),
                tooltip: '立即播放',
              ),
            IconButton(
              onPressed: () => _showFavoriteDialog(context, ref),
              icon: const Icon(Icons.bookmark_add_rounded),
              tooltip: '收藏',
            ),
            IconButton(
              onPressed: () => _showDownloadDialog(context, ref, preview, savePath),
              icon: const Icon(Icons.download_rounded),
              tooltip: '下载',
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 176),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (widget.payload!.listing.coverUrl.isNotEmpty) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: NetworkImageWithHeaders(
                        url: widget.payload!.listing.coverUrl,
                        headers: imageHeaders,
                        height: 240,
                        width: 160,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            preview.title.isNotEmpty ? preview.title : widget.payload!.listing.title,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (widget.payload!.listing.subtitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(widget.payload!.listing.subtitle, style: Theme.of(context).textTheme.bodySmall),
                          ],
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: widget.payload!.listing.id));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('链接已复制到剪贴板'), duration: Duration(seconds: 1)),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('复制链接'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
              if (widget.payload!.listing.tags.isNotEmpty) ...[
                GlassPanel(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('标签', style: Theme.of(context).textTheme.labelMedium),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: widget.payload!.listing.tags.map((tag) {
                          return ActionChip(
                            label: Text(tag, style: const TextStyle(fontSize: 11)),
                            padding: EdgeInsets.zero,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            onPressed: () {
                              String? category;
                              String searchTag = tag;
                              if (source != null && source.search.tagCategories.isNotEmpty) {
                                for (final cat in source.search.tagCategories) {
                                  if (tag.startsWith(cat.prefix) && cat.prefix.isNotEmpty) {
                                    category = cat.id;
                                    searchTag = tag.substring(cat.prefix.length);
                                    break;
                                  }
                                }
                              }
                              context.push('/search', extra: {'tag': searchTag, 'category': category, 'sourceId': widget.payload!.sourceId});
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
              if (_cleanDescription(preview.description).isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(_cleanDescription(preview.description), style: Theme.of(context).textTheme.bodyMedium),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  if (preview.streams.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () => _launchUrl(preview.streams.first.url),
                      icon: const Icon(Icons.play_circle_fill_rounded),
                      label: Text(preview.galleryUrls.isNotEmpty ? '开始浏览' : '立即播放'),
                    ),
                  if (preview.galleryUrls.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: () => _openReader(context, preview, imageHeaders),
                      icon: const Icon(Icons.auto_stories_rounded),
                      label: const Text('漫画阅读'),
                    ),
                  ],
                ],
              ),
              if (_displayedStreams.isNotEmpty) ...[
                const SizedBox(height: 20),
                GlassPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.play_circle_fill_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
                          const SizedBox(width: 8),
                          Text('播放资源', style: Theme.of(context).textTheme.titleMedium),
                          if (_currentFolderPath.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text('> ${_currentFolderPath.join(" > ")}', style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      ..._displayedStreams.map((s) {
                        final isFolder = s.type == 'folder';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            onTap: () {
                              if (isFolder && s.children.isNotEmpty) {
                                setState(() {
                                  _folderHistory.add(List.from(_displayedStreams));
                                  _currentFolderPath = [..._currentFolderPath, s.label];
                                  _displayedStreams = s.children;
                                });
                              } else if (!isFolder) {
                                _playStream(s);
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  Icon(isFolder ? Icons.folder_rounded : Icons.play_arrow_rounded, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(s.label, overflow: TextOverflow.ellipsis)),
                                  if (!isFolder) ...[
                                    IconButton(
                                      icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                                      onPressed: () => _playStream(s),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      tooltip: '内置播放',
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.open_in_new_rounded, size: 16),
                                  ] else ...[
                                    const Icon(Icons.chevron_right_rounded, size: 20),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      if (_currentFolderPath.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            if (_folderHistory.isNotEmpty) {
                              final previousStreams = _folderHistory.removeLast();
                              setState(() {
                                _currentFolderPath = _currentFolderPath.length <= 1 ? [] : _currentFolderPath.sublist(0, _currentFolderPath.length - 1);
                                _displayedStreams = previousStreams;
                              });
                            }
                          },
                          icon: const Icon(Icons.arrow_back_rounded, size: 16),
                          label: const Text('返回上级'),
                        ),
                    ],
                  ),
                ),
              ],
              if (preview.galleryUrls.isNotEmpty) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Icon(Icons.photo_library_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
                    const SizedBox(width: 8),
                    Text('图库 (${preview.galleryUrls.length})', style: Theme.of(context).textTheme.titleMedium),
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
                  itemCount: _displayedImageCount < preview.galleryUrls.length ? _displayedImageCount : preview.galleryUrls.length,
                  itemBuilder: (context, index) {
                    return GestureDetector(
                      onTap: () => _openReaderAt(context, preview, imageHeaders, index),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: NetworkImageWithHeaders(url: preview.galleryUrls[index], headers: imageHeaders),
                      ),
                    );
                  },
                ),
                if (_displayedImageCount < preview.galleryUrls.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Center(
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _displayedImageCount += 5;
                            if (_displayedImageCount > preview.galleryUrls.length) {
                              _displayedImageCount = preview.galleryUrls.length;
                            }
                          });
                        },
                        icon: const Icon(Icons.expand_more_rounded),
                        label: Text('加载更多 (${preview.galleryUrls.length - _displayedImageCount} 剩余)'),
                      ),
                    ),
                  ),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  String _cleanDescription(String description) {
    if (description.contains('urls') || description.contains('furls') ||
        description.contains('width') || description.startsWith('[{') || description.startsWith('{')) {
      return '';
    }
    return description;
  }

  void _showDownloadDialog(BuildContext context, WidgetRef ref, SourceResolvedMedia preview, String savePath) {
    final selectedUrls = <String>{};
    final selectedDownloads = <SourceResolvedLink>{};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return DraggableScrollableSheet(
            initialChildSize: 0.7,
            minChildSize: 0.5,
            maxChildSize: 0.9,
            builder: (context, scrollController) => GlassPanel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Text('下载资源', style: Theme.of(context).textTheme.titleMedium),
                        const Spacer(),
                        if (selectedUrls.isNotEmpty || selectedDownloads.isNotEmpty)
                          FilledButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _startDownload(ref, preview, selectedUrls, selectedDownloads, savePath);
                            },
                            child: Text('下载 (${selectedUrls.length + selectedDownloads.length})'),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      children: [
                        if (preview.galleryUrls.isNotEmpty) ...[
                          CheckboxListTile(
                            value: selectedUrls.length == preview.galleryUrls.length,
                            onChanged: (v) {
                              setModalState(() {
                                if (v == true) {
                                  selectedUrls.addAll(preview.galleryUrls);
                                } else {
                                  selectedUrls.clear();
                                }
                              });
                            },
                            title: const Text('全部图库'),
                            subtitle: Text('${preview.galleryUrls.length} 张图片'),
                          ),
                        ],
                        if (_displayedDownloads.isNotEmpty)
                          ..._displayedDownloads.map((d) => CheckboxListTile(
                                value: selectedDownloads.contains(d),
                                onChanged: (v) {
                                  setModalState(() {
                                    if (v == true) {
                                      selectedDownloads.add(d);
                                    } else {
                                      selectedDownloads.remove(d);
                                    }
                                  });
                                },
                                title: Text(d.label),
                                subtitle: Text(d.url, maxLines: 1, overflow: TextOverflow.ellipsis),
                              )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _startDownload(WidgetRef ref, SourceResolvedMedia preview, Set<String> selectedUrls, Set<SourceResolvedLink> selectedDownloads, String savePath) {
    final downloadController = ref.read(downloadQueueProvider.notifier);
    for (final url in selectedUrls) {
      downloadController.enqueueResolvedLink(
        title: preview.title,
        sourceId: widget.payload!.sourceId,
        savePath: savePath,
        link: SourceResolvedLink(url: url, label: url.split('/').last, type: 'image'),
      );
    }
    for (final d in selectedDownloads) {
      downloadController.enqueueResolvedLink(
        title: preview.title,
        sourceId: widget.payload!.sourceId,
        savePath: savePath,
        link: d,
      );
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已添加 ${selectedUrls.length + selectedDownloads.length} 个下载任务')),
    );
  }

  void _showFavoriteDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加收藏'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.payload?.listing.title ?? ''),
            const SizedBox(height: 8),
            Text('来源: ${widget.payload?.sourceName}', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              ref.read(localFavoritesProvider.notifier).addFavorite(
                                      listing: widget.payload!.listing,
                                      sourceId: widget.payload!.sourceId,
                                      sourceName: widget.payload!.sourceName,
                                    );
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已添加到收藏')));
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }

  void _openReader(BuildContext context, SourceResolvedMedia preview, Map<String, String>? imageHeaders) {
    context.push('/reader', extra: {
      'images': preview.galleryUrls,
      'sourceId': widget.payload!.sourceId,
      'title': preview.title,
      'imageHeaders': imageHeaders,
    });
  }

  void _openReaderAt(BuildContext context, SourceResolvedMedia preview, Map<String, String>? imageHeaders, int index) {
    context.push('/reader', extra: {
      'images': preview.galleryUrls,
      'sourceId': widget.payload!.sourceId,
      'title': preview.title,
      'initialPage': index,
      'imageHeaders': imageHeaders,
    });
  }

  Widget _buildError(BuildContext context, WidgetRef ref, Object error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 16),
          Text('加载失败: $error', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => ref.invalidate(_mediaDetailProvider(widget.payload!)), child: const Text('重试')),
        ],
      ),
    );
  }

  String _preferredSavePath(SourceResolvedMedia preview, String downloadPath, String imageSavePath) {
    final basePath = preview.galleryUrls.isNotEmpty ? imageSavePath : downloadPath;
    final folderName = preview.title.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
    return '$basePath/$folderName';
  }

  Map<String, String>? _buildImageHeaders(SourceConfig? source, String? cookie) {
    if (source == null) return null;

    // For image loading, don't add JWT - images don't need auth and might cause issues
    if (source.auth.oauth.enabled) {
      final oauthTokens = ref.watch(sourceOAuthProvider);
      final token = oauthTokens[source.id] as SourceOAuthToken?;
      if (token != null && !token.isExpired) {
        return {'Authorization': 'Bearer ${token.accessToken}'};
      }
    }
    if (cookie != null && cookie.isNotEmpty) {
      return {'Cookie': cookie};
    }
    return null;
  }

  void _playStream(SourceResolvedLink stream) {
    final playerController = ref.read(mediaPlayerProvider.notifier);
    final url = stream.url.toLowerCase();
    final label = stream.label.toLowerCase();
    final isImage = url.contains('.jpg') || url.contains('.jpeg') || url.contains('.png') ||
        url.contains('.gif') || url.contains('.webp') || label.contains('image') || label.contains('图片');
    final isAudio = label.contains('audio') || label.contains('mp3') || label.contains('m4a') ||
        url.contains('.mp3') || url.contains('.m4a') || url.contains('.ogg') ||
        url.contains('.flac') || url.contains('.wav') || url.contains('.aac') || url.contains('.wma') || url.contains('.opus');

    if (isImage) {
      _launchUrl(stream.url);
      return;
    }

    final allItems = _flattenStreams(_displayedStreams);
    final items = allItems.map((s) => MediaPlayerItem(
      url: s.url,
      title: widget.payload?.listing.title ?? s.label,
      coverUrl: widget.payload?.listing.coverUrl,
      artist: s.label,
      sourceId: widget.payload?.sourceId ?? '',
      listingId: widget.payload?.listing.id ?? '',
    )).toList();
    final currentIndex = items.indexWhere((it) => it.url == stream.url);

    if (isAudio) {
      playerController.playList(items, currentIndex >= 0 ? currentIndex : 0);
    } else {
      playerController.playVideoList(items, currentIndex >= 0 ? currentIndex : 0);
      _showFullscreenPlayerAsOverlay(context);
    }
  }

  List<SourceResolvedLink> _flattenStreams(List<SourceResolvedLink> streams) {
    final result = <SourceResolvedLink>[];
    for (final s in streams) {
      if (s.type == 'folder') {
        result.addAll(_flattenStreams(s.children));
      } else {
        result.add(s);
      }
    }
    return result;
  }

  void _showFullscreenPlayerAsOverlay(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, __, ___) => const FullScreenPlayerPage(),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}