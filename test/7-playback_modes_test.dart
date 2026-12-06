import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_memorization_engine/core/audio/hybrid_audio_player_service.dart';
import 'support/fake_audio_port.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Recitation mode removes repetition and restores it on the way back', () {
    final service = HybridAudioPlayerService(
      backend: FakeAudioPort(),
      configureSession: false,
    );
    service.setRepetitionSettings(
      ayahRepeats: 5,
      portionCycles: 3,
      intervalDelay: 4,
    );
    expect(service.currentState.mode, PlaybackMode.hifz);
    expect(service.currentState.targetAyahRepeats, 5);

    service.setPlaybackMode(PlaybackMode.tilawa);
    expect(service.currentState.mode, PlaybackMode.tilawa);
    expect(service.currentState.targetAyahRepeats, 1);
    expect(service.currentState.targetPortionCycles, 1);
    expect(service.currentState.intervalDelaySeconds, 0);

    // A repetition change made while reciting is kept for the memorisation
    // mode instead of leaking into the continuous reading.
    service.setRepetitionSettings(ayahRepeats: 7);
    expect(service.currentState.targetAyahRepeats, 1);

    service.setPlaybackMode(PlaybackMode.hifz);
    expect(service.currentState.mode, PlaybackMode.hifz);
    expect(service.currentState.targetAyahRepeats, 7);
    expect(service.currentState.targetPortionCycles, 3);
    expect(service.currentState.intervalDelaySeconds, 4);
  });

  test('Recitation continues into the next surah when the queue ends', () async {
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
      sourceResolver: (reader, item) async => AudioSource.uri(
        Uri.parse('https://example.test/${item.surahNumber}_${item.ayahNumber}'),
      ),
    );
    final requested = <int>[];
    service.tilawaQueueBuilder = (surahNumber) async {
      requested.add(surahNumber);
      return [
        AyahPlaybackItem(
          surahNumber: surahNumber,
          ayahNumber: 1,
          surahArabicName: 'سورة $surahNumber',
        ),
      ];
    };
    service.setPlaybackMode(PlaybackMode.tilawa);
    await service.loadAyahPortion(const [
      AyahPlaybackItem(
        surahNumber: 1,
        ayahNumber: 1,
        surahArabicName: 'الفاتحة',
      ),
    ]);
    await _settle();
    expect(port.playing, isTrue);

    port.finish();
    await _settle();
    await _settle();
    await _settle();

    expect(requested, [2]);
    expect(service.currentState.currentItem?.surahNumber, 2);
    expect(service.currentState.isPlaying, isTrue);
    await service.dispose();
  });

  test('Memorisation mode still stops at the end of the queue', () async {
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
      sourceResolver: (reader, item) async => AudioSource.uri(
        Uri.parse('https://example.test/${item.surahNumber}_${item.ayahNumber}'),
      ),
    );
    service.setRepetitionSettings(
      ayahRepeats: 1,
      portionCycles: 1,
      intervalDelay: 0,
    );
    var builderCalls = 0;
    service.tilawaQueueBuilder = (surahNumber) async {
      builderCalls++;
      return const [];
    };
    await service.loadAyahPortion(const [
      AyahPlaybackItem(
        surahNumber: 1,
        ayahNumber: 1,
        surahArabicName: 'الفاتحة',
      ),
    ]);
    await _settle();
    port.finish();
    await _settle();
    await _settle();

    expect(builderCalls, 0);
    expect(service.currentState.isPlaying, isFalse);
    await service.dispose();
  });
}
