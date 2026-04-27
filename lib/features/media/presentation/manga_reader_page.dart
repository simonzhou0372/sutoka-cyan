import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/providers/app_providers.dart';

class MangaReaderPage extends ConsumerStatefulWidget {
  const MangaReaderPage({
    super.key,
    required this.images,
    required this.sourceId,
    required this.title,
    this.initialPage = 0,
    this.imageHeaders,
  });

  final List<String> images;
  final String sourceId;
  final String title;
  final int initialPage;
  final Map<String, String>? imageHeaders;

  @override
  ConsumerState<MangaReaderPage> createState() => _MangaReaderPageState();
}

class _MangaReaderPageState extends ConsumerState<MangaReaderPage> {
  PageController? _pageController;
  late ScrollController _verticalScrollController;
  late int _currentPage;
  final Map<String, bool> _loadedPages = {};
  bool _isVerticalMode = true;
  bool _showControls = true;
  final TransformationController _transformController = TransformationController();
  double _currentScale = 1.0;
  bool _isPinching = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initPageController();
      _preloadNearbyPages(_currentPage);
    });
  }

  void _initPageController() {
    _pageController?.dispose();
    _pageController = PageController(initialPage: widget.initialPage);
    _verticalScrollController = ScrollController();
    if (mounted) setState(() {});
  }

  void _switchMode() {
    setState(() {
      _isVerticalMode = !_isVerticalMode;
      _initPageController();
    });
  }

  @override
  void dispose() {
    _saveProgress();
    _pageController?.dispose();
    _verticalScrollController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  void _preloadImage(int index) {
    if (index < 0 || index >= widget.images.length || _loadedPages.containsKey('$index')) {
      return;
    }
    _loadedPages['$index'] = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        precacheImage(
          CachedNetworkImageProvider(widget.images[index], headers: widget.imageHeaders),
          context,
        );
      }
    });
  }

  void _preloadNearbyPages(int page) {
    for (int i = page - 2; i <= page + 2; i++) {
      _preloadImage(i);
    }
  }

  void _saveProgress() {
    if (widget.images.isEmpty) return;

    ref.read(readingProgressProvider.notifier).saveProgress(
          sourceId: widget.sourceId,
          title: widget.title,
          page: _currentPage,
          total: widget.images.length,
        );
  }

  void _onPageChanged(int page) {
    setState(() {
      _currentPage = page;
    });
    _preloadNearbyPages(page);
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
    _currentScale = 1.0;
  }

  void _showSaveDialog(int index) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('保存图片'),
        content: Text('保存第 ${index + 1} 张图片?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              ref.read(downloadQueueProvider.notifier).enqueueResolvedLink(
                    title: '${widget.title} 第${index + 1}页',
                    sourceId: widget.sourceId,
                    savePath: '',
                    link: SourceResolvedLink(
                      label: '第${index + 1}页',
                      url: widget.images[index],
                    ),
                  );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('已加入下载队列')),
              );
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('[MangaReader] images.length=${widget.images.length}');

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Main content - fills entire screen
          Positioned.fill(
            child: GestureDetector(
              onTap: _toggleControls,
              onDoubleTapDown: _isVerticalMode ? null : (details) => _onDoubleTapHorizontal(),
              onDoubleTap: _isVerticalMode ? null : _resetZoom,
              child: _isVerticalMode ? _buildVerticalReader() : _buildHorizontalReader(),
            ),
          ),

          // Top bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              opacity: _showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_showControls,
                child: Container(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 4,
                    left: 8,
                    right: 8,
                    bottom: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                      Expanded(
                        child: Text(
                          '${_currentPage + 1} / ${widget.images.length}',
                          style: const TextStyle(color: Colors.white, fontSize: 16),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        onPressed: _switchMode,
                        icon: Icon(
                          _isVerticalMode ? Icons.swap_horiz : Icons.swap_vert,
                          color: Colors.white,
                        ),
                        tooltip: _isVerticalMode ? '切换横屏' : '切换竖屏',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Bottom controls - vertical mode only
          if (_isVerticalMode)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: AnimatedOpacity(
                opacity: _showControls ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: !_showControls,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.7),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Slider(
                            value: _currentPage.toDouble().clamp(0, (widget.images.length - 1).toDouble().clamp(0, double.infinity)),
                            min: 0,
                            max: widget.images.length > 1 ? (widget.images.length - 1).toDouble() : 1,
                            divisions: widget.images.length > 1 ? widget.images.length - 1 : 1,
                            onChanged: (value) {
                              final page = value.round();
                              if (_verticalScrollController.hasClients) {
                                final targetOffset = page * MediaQuery.of(context).size.height;
                                _verticalScrollController.animateTo(
                                  targetOffset,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              }
                            },
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: _currentPage > 0
                                    ? () {
                                        if (_verticalScrollController.hasClients) {
                                          _verticalScrollController.animateTo(
                                            (_currentPage - 1) * MediaQuery.of(context).size.height,
                                            duration: const Duration(milliseconds: 300),
                                            curve: Curves.easeInOut,
                                          );
                                        }
                                      }
                                    : null,
                                child: const Text('上一页', style: TextStyle(color: Colors.white)),
                              ),
                              Text(
                                '${_currentPage + 1} / ${widget.images.length}',
                                style: const TextStyle(color: Colors.white),
                              ),
                              TextButton(
                                onPressed: _currentPage < widget.images.length - 1
                                    ? () {
                                        if (_verticalScrollController.hasClients) {
                                          _verticalScrollController.animateTo(
                                            (_currentPage + 1) * MediaQuery.of(context).size.height,
                                            duration: const Duration(milliseconds: 300),
                                            curve: Curves.easeInOut,
                                          );
                                        }
                                      }
                                    : null,
                                child: const Text('下一页', style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHorizontalReader() {
    return InteractiveViewer(
      transformationController: _transformController,
      minScale: 1.0,
      maxScale: 4.0,
      onInteractionStart: (_) {
        if (_showControls) {
          setState(() => _showControls = false);
        }
      },
      child: GestureDetector(
        onDoubleTap: _onDoubleTapHorizontal,
        onLongPress: () => _showSaveDialog(_currentPage),
        child: Center(
          child: CachedNetworkImage(
            imageUrl: widget.images[_currentPage],
            httpHeaders: widget.imageHeaders,
            fit: BoxFit.contain,
            placeholder: (context, url) => const Center(child: CircularProgressIndicator(color: Colors.white)),
            errorWidget: (context, url, error) => const Center(
              child: Icon(Icons.error, color: Colors.white, size: 48),
            ),
          ),
        ),
      ),
    );
  }

  void _onDoubleTapHorizontal() {
    if (_currentScale > 1.0) {
      _transformController.value = Matrix4.identity();
      _currentScale = 1.0;
    } else {
      // Zoom to 2.5x at center
      final matrix = Matrix4.identity();
      matrix.setEntry(0, 0, 2.5);
      matrix.setEntry(1, 1, 2.5);
      _transformController.value = matrix;
      _currentScale = 2.5;
    }
  }

  Widget _buildVerticalReader() {
    return NotificationListener<ScrollEndNotification>(
      onNotification: (notification) {
        if (!_isPinching) {
          final page = (notification.metrics.pixels / MediaQuery.of(context).size.height).round();
          if (page != _currentPage && page >= 0 && page < widget.images.length) {
            _onPageChanged(page);
          }
        }
        return false;
      },
      child: ListView.builder(
        controller: _verticalScrollController,
        physics: const BouncingScrollPhysics(),
        itemCount: widget.images.length,
        cacheExtent: 1000,
        itemBuilder: (context, index) {
          return _buildZoomableImage(index);
        },
      ),
    );
  }

  Widget _buildZoomableImage(int index) {
    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 4.0,
      onInteractionStart: (_) {
        _isPinching = true;
      },
      onInteractionEnd: (_) {
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) _isPinching = false;
        });
      },
      child: GestureDetector(
        onLongPress: () => _showSaveDialog(index),
        child: SizedBox(
          width: double.infinity,
          child: CachedNetworkImage(
            imageUrl: widget.images[index],
            httpHeaders: widget.imageHeaders,
            fit: BoxFit.fitWidth,
            placeholder: (context, url) => SizedBox(
              height: MediaQuery.of(context).size.width * 1.4,
              child: const Center(child: CircularProgressIndicator(color: Colors.white)),
            ),
            errorWidget: (context, url, error) => SizedBox(
              height: MediaQuery.of(context).size.width * 1.4,
              child: const Center(child: Icon(Icons.error, color: Colors.white, size: 48)),
            ),
          ),
        ),
      ),
    );
  }
}

// Reading progress model
class ReadingProgressModel {
  final Map<String, Map<String, int>> _progress = {};

  int? getProgress(String sourceId, String title) {
    return _progress['$sourceId:$title']?['page'];
  }

  void saveProgress(String sourceId, String title, int page, int total) {
    _progress['$sourceId:$title'] = {'page': page, 'total': total};
  }
}

class ReadingProgressNotifier extends StateNotifier<ReadingProgressModel> {
  ReadingProgressNotifier() : super(ReadingProgressModel());

  void saveProgress({
    required String sourceId,
    required String title,
    required int page,
    required int total,
  }) {
    state.saveProgress(sourceId, title, page, total);
  }

  int? getProgress(String sourceId, String title) {
    return state.getProgress(sourceId, title);
  }
}

final readingProgressProvider = StateNotifierProvider<ReadingProgressNotifier, ReadingProgressModel>((ref) {
  return ReadingProgressNotifier();
});