import 'dart:async';
import 'package:just_audio/just_audio.dart';
import 'package:quran_memorization_engine/core/audio/audio_player_port.dart';

class FakeAudioPort implements AudioPlayerPort {
  final _states = StreamController<PlayerState>.broadcast(sync: true);
  final _positions = StreamController<Duration>.broadcast(sync: true);
  final _durations = StreamController<Duration?>.broadcast(sync: true);
  int playCalls = 0, loadCalls = 0, stopCalls = 0;
  AudioSource? lastSource;
  bool _playing = false;
  ProcessingState _processing = ProcessingState.idle;
  Duration _position = Duration.zero;
  @override
  Stream<PlayerState> get playerStateStream => _states.stream;
  @override
  Stream<Duration> get positionStream => _positions.stream;
  @override
  Stream<Duration?> get durationStream => _durations.stream;
  @override
  bool get playing => _playing;
  @override
  ProcessingState get processingState => _processing;
  @override
  Duration get position => _position;
  void _publish() => _states.add(PlayerState(_playing, _processing));
  void publishState({
    required bool playing,
    required ProcessingState processing,
  }) {
    _playing = playing;
    _processing = processing;
    _publish();
  }

  @override
  Future<void> load(AudioSource source) async {
    lastSource = source;
    loadCalls++;
    _processing = ProcessingState.ready;
    _position = Duration.zero;
    _durations.add(const Duration(seconds: 10));
    _publish();
  }

  @override
  Future<void> play() async {
    playCalls++;
    _playing = true;
    _publish();
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _publish();
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _playing = false;
    _processing = ProcessingState.idle;
    _publish();
  }

  @override
  Future<void> seek(Duration position) async {
    _position = position;
    _positions.add(position);
    if (_processing == ProcessingState.completed) {
      _processing = ProcessingState.ready;
      _publish();
    }
  }

  void finish() {
    _processing = ProcessingState.completed;
    _publish();
  }

  @override
  Future<void> dispose() async {
    unawaited(_states.close());
    unawaited(_positions.close());
    unawaited(_durations.close());
  }
}
