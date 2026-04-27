import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../shared/widgets/glass_panel.dart';
import '../state/media_player_controller.dart';

class FloatingPlayerCard extends ConsumerStatefulWidget {
  const FloatingPlayerCard({super.key});

  @override
  ConsumerState<FloatingPlayerCard> createState() => _FloatingPlayerCardState();
}

class _FloatingPlayerCardState extends ConsumerState<FloatingPlayerCard>
    with SingleTickerProviderStateMixin {
  // 0.0 = mini, 0.5 = normal, 1.0 = expanded
  double _progress = 0.5;
  Offset _position = Offset.zero;
  bool _isDragging = false;
  bool _isOverTrash = false;
  late AnimationController _animController;
  late Animation<double> _progressAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _progressAnim = Tween<double>(begin: 0.0, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    _progressAnim = Tween<double>(begin: _progress, end: target).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
    _animController.forward(from: 0.0).then((_) {
      setState(() => _progress = target);
    });
  }

  double get _currentProgress => _animController.isAnimating
      ? _progressAnim.value
      : _progress;

  bool get _isExpanded => _currentProgress > 0.75;
  bool get _isMini => _currentProgress < 0.25;

  void _collapse() {
    if (_isExpanded) {
      _animateTo(0.5);
    }
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(mediaPlayerProvider);
    final player = ref.read(mediaPlayerProvider.notifier);

    if (playerState.currentItem == null) {
      return const SizedBox.shrink();
    }

    final item = playerState.currentItem!;
    final isVideo = playerState.mediaType == PlayerMediaType.video;

    return Stack(
      children: [
        // Expanded backdrop only (block interaction + dim)
        if (_isExpanded)
          Positioned.fill(
            child: GestureDetector(
              onTap: _collapse,
              onVerticalDragEnd: (details) {
                if (details.velocity.pixelsPerSecond.dy > 200) {
                  _animateTo(0.5);
                }
              },
              child: Container(color: Colors.black.withValues(alpha: 0.3)),
            ),
          ),

        // Normal card (always visible when not mini, no overlay, full height)
        if (!_isMini)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              height: _isExpanded ? MediaQuery.of(context).size.height * 0.75 : 72,
              child: GlassPanel(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: _buildContentCard(item, playerState, player, isVideo),
              ),
            ),
          ),

        // Mini ball
        if (_isMini) _buildMiniBall(context, item, playerState, player, isVideo),

        // Trash zone
        if (_isDragging && _isMini)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              opacity: _isDragging ? 0.9 : 0.0,
              duration: const Duration(milliseconds: 150),
              child: Container(
                height: 80,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      _isOverTrash
                          ? Colors.red.withValues(alpha: 0.6)
                          : Colors.black.withValues(alpha: 0.4),
                    ],
                  ),
                ),
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _isOverTrash
                          ? Colors.red.withValues(alpha: 0.8)
                          : Colors.grey.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.delete_rounded,
                      size: 32,
                      color: _isOverTrash ? Colors.white : Colors.white60,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildContentCard(
    MediaPlayerItem item,
    MediaPlayerState playerState,
    AudioPlayerController player,
    bool isVideo,
  ) {
    return _isExpanded
        ? _buildExpandedContent(item, playerState, player, isVideo)
        : _buildNormalContent(item, playerState, player, isVideo);
  }

  Widget _buildNormalContent(
    MediaPlayerItem item,
    MediaPlayerState playerState,
    AudioPlayerController player,
    bool isVideo,
  ) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.skip_previous_rounded),
                onPressed: playerState.hasPrevious ? () => player.skipToPrevious() : null,
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
              ),
              GestureDetector(
                onTap: () => _animateTo(1.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: item.coverUrl != null
                        ? CachedNetworkImage(
                            imageUrl: item.coverUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              child: const Icon(Icons.album, size: 28),
                            ),
                            errorWidget: (_, __, ___) => Container(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              child: const Icon(Icons.album, size: 28),
                            ),
                          )
                        : Container(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            child: const Icon(Icons.album, size: 28),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.skip_next_rounded),
                onPressed: playerState.hasNext ? () => player.skipToNext() : null,
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
              ),
              playerState.isLoading
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: Padding(
                        padding: EdgeInsets.all(4),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      icon: Icon(playerState.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      onPressed: () => player.togglePlayPause(),
                      iconSize: 22,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
                    ),
              IconButton(
                icon: const Icon(Icons.minimize_rounded),
                onPressed: () => _animateTo(0.0),
                iconSize: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
                tooltip: '最小化',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            children: [
              Text(
                _formatDurationShort(playerState.position),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 9),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                    activeTrackColor: Theme.of(context).colorScheme.primary,
                    inactiveTrackColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                  child: Slider(
                    value: playerState.progress.clamp(0.0, 1.0),
                    onChanged: (value) => player.seekToProgress(value),
                  ),
                ),
              ),
              Text(
                _formatDurationShort(playerState.duration),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 9),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExpandedContent(
    MediaPlayerItem item,
    MediaPlayerState playerState,
    AudioPlayerController player,
    bool isVideo,
  ) {
    return Column(
      children: [
        const Spacer(),
        // Cover
        Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 30,
                spreadRadius: 5,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: item.coverUrl != null
                ? CachedNetworkImage(
                    imageUrl: item.coverUrl!,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.album, size: 64),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.album, size: 64),
                    ),
                  )
                : Container(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.album, size: 64),
                  ),
          ),
        ),
        const Spacer(),
        // Title
        Text(
          item.title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (item.artist != null) ...[
          const SizedBox(height: 4),
          Text(
            item.artist!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        const SizedBox(height: 12),
        // Progress
        Row(
          children: [
            Text(_formatDuration(playerState.position), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11)),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                ),
                child: Slider(
                  value: playerState.progress.clamp(0.0, 1.0),
                  onChanged: (value) => player.seekToProgress(value),
                ),
              ),
            ),
            Text(_formatDuration(playerState.duration), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11)),
          ],
        ),
        const SizedBox(height: 4),
        // Controls
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.skip_previous_rounded),
              onPressed: playerState.hasPrevious ? () => player.skipToPrevious() : null,
              iconSize: 32,
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).colorScheme.primary,
              ),
              child: playerState.isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                    )
                  : IconButton(
                      icon: Icon(playerState.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      onPressed: () => player.togglePlayPause(),
                      iconSize: 32,
                      color: Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.all(12),
                    ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.skip_next_rounded),
              onPressed: playerState.hasNext ? () => player.skipToNext() : null,
              iconSize: 32,
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Jump to detail page
        if (item.sourceId.isNotEmpty && item.listingId.isNotEmpty)
          TextButton.icon(
            onPressed: () {
              context.push('/media', extra: {
                'sourceId': item.sourceId,
                'sourceName': item.sourceId,
                'listing': {
                  'id': item.listingId,
                  'title': item.title,
                  'coverUrl': item.coverUrl ?? '',
                  'subtitle': item.artist ?? '',
                  'tags': <String>[],
                },
              });
            },
            icon: const Icon(Icons.info_outline_rounded, size: 16),
            label: const Text('跳转到详情页'),
          ),
      ],
    );
  }

  Widget _buildMiniBall(
    BuildContext context,
    MediaPlayerItem item,
    MediaPlayerState playerState,
    AudioPlayerController player,
    bool isVideo,
  ) {
    final screenSize = MediaQuery.of(context).size;
    final snappedX = _position.dx < screenSize.width / 2 ? 16.0 : screenSize.width - 56;

    return Positioned(
      left: _isDragging ? _position.dx : snappedX,
      top: _isDragging ? _position.dy : _position.dy.clamp(60.0, screenSize.height - 120),
      child: GestureDetector(
        onPanStart: (_) => setState(() => _isDragging = true),
        onPanUpdate: (details) {
          setState(() {
            _position = Offset(
              (_position.dx + details.delta.dx).clamp(0.0, screenSize.width - 56),
              (_position.dy + details.delta.dy).clamp(0.0, screenSize.height - 56),
            );
            _isOverTrash = _position.dy > screenSize.height - 140;
          });
        },
        onPanEnd: (_) {
          setState(() => _isDragging = false);
          if (_isOverTrash) {
            player.clear();
          }
          _isOverTrash = false;
        },
        onTap: () => _animateTo(0.5),
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.primaryContainer,
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 2)),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (item.coverUrl != null)
                ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: item.coverUrl!,
                    fit: BoxFit.cover,
                    width: 56,
                    height: 56,
                    placeholder: (_, __) => _miniIcon(isVideo),
                    errorWidget: (_, __, ___) => _miniIcon(isVideo),
                  ),
                )
              else
                _miniIcon(isVideo),
              if (playerState.isPlaying)
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.play_arrow, size: 10, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniIcon(bool isVideo) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
      ),
      child: Icon(
        isVideo ? Icons.videocam : Icons.music_note,
        size: 28,
        color: Theme.of(context).colorScheme.onPrimaryContainer,
      ),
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

  String _formatDurationShort(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}