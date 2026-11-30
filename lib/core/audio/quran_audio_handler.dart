import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

class QuranAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player;
  bool? _enginePlaying;
  bool _interval = false;
  void updateEnginePlayback(bool playing, bool interval) {
    if (_enginePlaying == playing && _interval == interval) return;
    _enginePlaying = playing;
    _interval = interval;
    _broadcastState(null);
  }

  void updateDuration(Duration? duration) {
    final item = mediaItem.value;
    if (item != null && duration != null) {
      mediaItem.add(item.copyWith(duration: duration));
    }
  }

  // Callbacks for skip actions to be handled by repetition loop engine
  void Function()? onSkipNext;
  void Function()? onSkipPrevious;
  Future<void> Function()? onPlay;
  Future<void> Function()? onPause;
  Future<void> Function()? onStop;

  QuranAudioHandler(this._player) {
    // Listen to player state and broadcast to OS
    _player.playbackEventStream.listen(_broadcastState);

    // Listen to current sequence index
    _player.currentIndexStream.listen((index) {
      // Index updates can trigger media item updates
    });
  }

  void updateCurrentMediaItem({
    required String id,
    required String surahName,
    required int ayahNumber,
    required String reciterName,
    Duration? duration,
    Uri? artUri,
  }) {
    mediaItem.add(
      MediaItem(
        id: id,
        album: 'مصحف الحفظ',
        title: ayahNumber > 0
            ? 'سورة $surahName - الآية $ayahNumber'
            : 'سورة $surahName كاملة',
        artist: reciterName,
        duration: duration,
        artUri: artUri,
        displayTitle: ayahNumber > 0
            ? 'سورة $surahName - الآية $ayahNumber'
            : 'سورة $surahName كاملة',
        displaySubtitle: reciterName,
        displayDescription: 'تكرار الحفظ والورد القرآني',
      ),
    );
  }

  void _broadcastState(PlaybackEvent? event) {
    final isPlaying = _enginePlaying ?? _player.playing;
    final processingState = _interval
        ? ProcessingState.ready
        : _player.processingState;

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (isPlaying) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[processingState]!,
        playing: isPlaying,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: event?.currentIndex,
      ),
    );
  }

  @override
  Future<void> play() => onPlay?.call() ?? _player.play();

  @override
  Future<void> pause() => onPause?.call() ?? _player.pause();

  @override
  Future<void> stop() async {
    if (onStop != null) {
      await onStop!();
    } else {
      await _player.stop();
    }
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (onSkipNext != null) {
      onSkipNext!();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (onSkipPrevious != null) {
      onSkipPrevious!();
    }
  }
}
