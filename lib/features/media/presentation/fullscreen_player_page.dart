import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';

import '../state/media_player_controller.dart';

class FullScreenPlayerPage extends ConsumerStatefulWidget {
  const FullScreenPlayerPage({super.key, this.item});

  final MediaPlayerItem? item;

  @override
  ConsumerState<FullScreenPlayerPage> createState() => _FullScreenPlayerPageState();
}

class _FullScreenPlayerPageState extends ConsumerState<FullScreenPlayerPage> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.item != null && widget.item!.url.isNotEmpty) {
      _initVideoPlayer(widget.item!);
    }
  }

  Future<void> _initVideoPlayer(MediaPlayerItem item) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      _videoController = VideoPlayerController.networkUrl(Uri.parse(item.url));
      await _videoController!.initialize();

      _chewieController = ChewieController(
        videoPlayerController: _videoController!,
        autoPlay: true,
        looping: false,
        aspectRatio: _videoController!.value.aspectRatio,
        placeholder: Container(color: Colors.black),
        errorBuilder: (context, errorMessage) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 48),
                const SizedBox(height: 16),
                Text(
                  '视频加载失败',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  errorMessage,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          );
        },
      );

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _chewieController?.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(mediaPlayerProvider);
    final player = ref.read(mediaPlayerProvider.notifier);
    final item = widget.item ?? playerState.currentItem;

    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('播放器')),
        body: const Center(child: Text('没有播放内容')),
      );
    }

    final isVideo = playerState.mediaType == PlayerMediaType.video;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(item.title),
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      extendBodyBehindAppBar: true,
      body: SafeArea(
        top: false,
        child: isVideo
            ? _buildVideoPlayer(item)
            : _buildAudioPlayer(context, playerState, player, item),
      ),
    );
  }

  Widget _buildVideoPlayer(MediaPlayerItem item) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text('正在加载视频...', style: TextStyle(color: Colors.white)),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 48),
            const SizedBox(height: 16),
            Text(_error!, style: const TextStyle(color: Colors.white)),
          ],
        ),
      );
    }

    if (_chewieController != null && _videoController!.value.isInitialized) {
      return Chewie(controller: _chewieController!);
    }

    return const Center(child: Text('视频初始化失败', style: TextStyle(color: Colors.white)));
  }

  Widget _buildAudioPlayer(
    BuildContext context,
    MediaPlayerState playerState,
    AudioPlayerController player,
    MediaPlayerItem item,
  ) {
    return Column(
      children: [
        const Spacer(),
        // Cover art
        Container(
          width: 300,
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 30,
                spreadRadius: 5,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: item.coverUrl != null
                ? CachedNetworkImage(
                    imageUrl: item.coverUrl!,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      color: Colors.grey[800],
                      child: const Icon(Icons.album, size: 100, color: Colors.white54),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      color: Colors.grey[800],
                      child: const Icon(Icons.album, size: 100, color: Colors.white54),
                    ),
                  )
                : Container(
                    color: Colors.grey[800],
                    child: const Icon(Icons.album, size: 100, color: Colors.white54),
                  ),
          ),
        ),
        const SizedBox(height: 40),
        // Title & artist
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            item.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (item.artist != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              item.artist!,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
        const Spacer(),
        // Progress bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                  thumbColor: Colors.white,
                  overlayColor: Colors.white.withValues(alpha: 0.2),
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                ),
                child: Slider(
                  value: playerState.progress.clamp(0.0, 1.0),
                  onChanged: (value) => player.seekToProgress(value),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(playerState.position),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12),
                  ),
                  Text(
                    _formatDuration(playerState.duration),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        // Controls
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.skip_previous_rounded),
              onPressed: playerState.hasPrevious ? () => player.skipToPrevious() : null,
              iconSize: 48,
              color: Colors.white,
              disabledColor: Colors.white38,
            ),
            const SizedBox(width: 16),
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: playerState.isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      ),
                    )
                  : IconButton(
                      icon: Icon(
                        playerState.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      ),
                      onPressed: () => player.togglePlayPause(),
                      iconSize: 48,
                      color: Colors.black,
                      padding: const EdgeInsets.all(16),
                    ),
            ),
            const SizedBox(width: 16),
            IconButton(
              icon: const Icon(Icons.skip_next_rounded),
              onPressed: playerState.hasNext ? () => player.skipToNext() : null,
              iconSize: 48,
              color: Colors.white,
              disabledColor: Colors.white38,
            ),
          ],
        ),
        const SizedBox(height: 48),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}
