import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

enum PlayerMediaType { audio, video }

class MediaPlayerItem {
  const MediaPlayerItem({
    required this.url,
    required this.title,
    this.coverUrl,
    this.artist,
    this.duration,
    this.sourceId = '',
    this.listingId = '',
  });

  final String url;
  final String title;
  final String? coverUrl;
  final String? artist;
  final Duration? duration;
  final String sourceId;
  final String listingId;
}

class MediaPlayerState {
  const MediaPlayerState({
    this.currentItem,
    this.playlist = const [],
    this.currentIndex = 0,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.mediaType = PlayerMediaType.audio,
    this.isFullScreen = false,
    this.isLoading = false,
    this.error,
  });

  final MediaPlayerItem? currentItem;
  final List<MediaPlayerItem> playlist;
  final int currentIndex;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final PlayerMediaType mediaType;
  final bool isFullScreen;
  final bool isLoading;
  final String? error;

  bool get hasNext => currentIndex < playlist.length - 1;
  bool get hasPrevious => currentIndex > 0;

  double get progress =>
      duration.inMilliseconds > 0
          ? position.inMilliseconds / duration.inMilliseconds
          : 0.0;

  MediaPlayerState copyWith({
    MediaPlayerItem? currentItem,
    List<MediaPlayerItem>? playlist,
    int? currentIndex,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    PlayerMediaType? mediaType,
    bool? isFullScreen,
    bool? isLoading,
    String? error,
  }) {
    return MediaPlayerState(
      currentItem: currentItem ?? this.currentItem,
      playlist: playlist ?? this.playlist,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      mediaType: mediaType ?? this.mediaType,
      isFullScreen: isFullScreen ?? this.isFullScreen,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class AudioPlayerController extends StateNotifier<MediaPlayerState> {
  AudioPlayerController() : super(const MediaPlayerState()) {
    _initAudioPlayer();
  }

  late final AudioPlayer _audioPlayer;
  AudioPlayer? get audioPlayer => _audioPlayer;

  void _initAudioPlayer() {
    _audioPlayer = AudioPlayer();

    _audioPlayer.playerStateStream.listen((playerState) {
      state = state.copyWith(
        isPlaying: playerState.playing,
        isLoading: playerState.processingState == ProcessingState.loading ||
            playerState.processingState == ProcessingState.buffering,
      );
    });

    _audioPlayer.positionStream.listen((position) {
      state = state.copyWith(position: position);
    });

    _audioPlayer.durationStream.listen((duration) {
      if (duration != null) {
        state = state.copyWith(duration: duration);
      }
    });

    _audioPlayer.bufferedPositionStream.listen((bufferedPosition) {
      state = state.copyWith(bufferedPosition: bufferedPosition);
    });

    _audioPlayer.processingStateStream.listen((processingState) {
      if (processingState == ProcessingState.completed) {
        if (state.hasNext) {
          skipToNext();
        } else {
          state = state.copyWith(isPlaying: false, position: Duration.zero);
        }
      }
    });
  }

  Future<void> playList(List<MediaPlayerItem> items, int startIndex) async {
    if (items.isEmpty) return;

    state = state.copyWith(
      playlist: items,
      currentIndex: startIndex,
      currentItem: items[startIndex],
      mediaType: PlayerMediaType.audio,
      isLoading: true,
      error: null,
    );

    await _loadAndPlay(items[startIndex]);
  }

  Future<void> play(MediaPlayerItem item) async {
    state = state.copyWith(
      playlist: [item],
      currentIndex: 0,
      currentItem: item,
      mediaType: PlayerMediaType.audio,
      isLoading: true,
      error: null,
    );

    await _loadAndPlay(item);
  }

  Future<void> _loadAndPlay(MediaPlayerItem item) async {
    try {
      await _audioPlayer.setUrl(item.url);
      await _audioPlayer.play();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: '播放失败: $e',
      );
    }
  }

  Future<void> playVideo(MediaPlayerItem item) async {
    state = state.copyWith(
      playlist: [item],
      currentIndex: 0,
      currentItem: item,
      mediaType: PlayerMediaType.video,
      isLoading: true,
      error: null,
    );
  }

  Future<void> playVideoList(List<MediaPlayerItem> items, int startIndex) async {
    if (items.isEmpty) return;
    state = state.copyWith(
      playlist: items,
      currentIndex: startIndex,
      currentItem: items[startIndex],
      mediaType: PlayerMediaType.video,
      isLoading: true,
      error: null,
    );
  }

  Future<void> togglePlayPause() async {
    if (state.isPlaying) {
      await _audioPlayer.pause();
    } else {
      await _audioPlayer.play();
    }
  }

  Future<void> skipToNext() async {
    if (state.hasNext) {
      final nextIndex = state.currentIndex + 1;
      state = state.copyWith(currentIndex: nextIndex, currentItem: state.playlist[nextIndex]);
      await _loadAndPlay(state.playlist[nextIndex]);
    }
  }

  Future<void> skipToPrevious() async {
    if (state.hasPrevious) {
      final prevIndex = state.currentIndex - 1;
      state = state.copyWith(currentIndex: prevIndex, currentItem: state.playlist[prevIndex]);
      await _loadAndPlay(state.playlist[prevIndex]);
    }
  }

  Future<void> seek(Duration position) async {
    await _audioPlayer.seek(position);
  }

  Future<void> seekToProgress(double progress) async {
    final position = Duration(
      milliseconds: (state.duration.inMilliseconds * progress).round(),
    );
    await seek(position);
  }

  void setFullScreen(bool isFullScreen) {
    state = state.copyWith(isFullScreen: isFullScreen);
  }

  Future<void> stop() async {
    await _audioPlayer.stop();
    state = state.copyWith(
      isPlaying: false,
      position: Duration.zero,
    );
  }

  void clear() {
    _audioPlayer.stop();
    state = const MediaPlayerState();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }
}

final mediaPlayerProvider =
    StateNotifierProvider<AudioPlayerController, MediaPlayerState>((ref) {
  return AudioPlayerController();
});
