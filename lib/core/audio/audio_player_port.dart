import 'package:just_audio/just_audio.dart';

abstract class AudioPlayerPort {
  Stream<PlayerState> get playerStateStream;
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  bool get playing;
  ProcessingState get processingState;
  Duration get position;
  Future<void> load(AudioSource source);
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> dispose();
}

class JustAudioPort implements AudioPlayerPort {
  final AudioPlayer player;
  JustAudioPort(this.player);
  @override
  Stream<PlayerState> get playerStateStream => player.playerStateStream;
  @override
  Stream<Duration> get positionStream => player.positionStream;
  @override
  Stream<Duration?> get durationStream => player.durationStream;
  @override
  bool get playing => player.playing;
  @override
  ProcessingState get processingState => player.processingState;
  @override
  Duration get position => player.position;
  @override
  Future<void> load(AudioSource source) async {
    await player.setAudioSource(source, initialPosition: Duration.zero);
  }

  @override
  Future<void> play() => player.play();
  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> stop() => player.stop();
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> dispose() => player.dispose();
}
