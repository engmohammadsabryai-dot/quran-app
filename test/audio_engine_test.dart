import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_memorization_engine/core/audio/hybrid_audio_player_service.dart';
import 'package:quran_memorization_engine/core/audio/repetition_cursor.dart';
import 'package:quran_memorization_engine/core/constants/app_constants.dart';
import 'support/fake_audio_port.dart';

List<AyahPlaybackItem> portion() => List.generate(
  2,
  (i) => AyahPlaybackItem(
    surahNumber: 112,
    ayahNumber: i + 1,
    surahArabicName: 'الإخلاص',
  ),
);
Future<void> settle() => Future<void>.delayed(Duration.zero);

// just_audio retains the completed source state when stop changes playing to false.
class StickyCompletedPort extends FakeAudioPort {
  @override
  Future<void> stop() async {
    final previous = processingState;
    await super.stop();
    if (previous == ProcessingState.completed) {
      publishState(playing: false, processing: ProcessingState.completed);
      await settle();
    }
  }
}

void main() {
  test(
    'Every Hafs reader plays Fatiha 1 through 7 with sticky completion events',
    () async {
      for (final reader in AppConstants.availableReciters.where(
        (r) => r.riwayahId == 'hafs',
      )) {
        final port = StickyCompletedPort();
        final service = HybridAudioPlayerService(
          backend: port,
          configureSession: false,
          sourceResolver: (_, item) async =>
              AudioSource.uri(Uri.parse('https://example.test/${item.id}')),
        );
        service.setRepetitionSettings(
          reciter: reader,
          ayahRepeats: 1,
          intervalDelay: 0,
        );
        await service.loadAyahPortion(
          List.generate(
            7,
            (i) => AyahPlaybackItem(
              surahNumber: 1,
              ayahNumber: i + 1,
              surahArabicName: 'الفاتحة',
            ),
          ),
        );
        for (var verse = 1; verse <= 7; verse++) {
          expect(
            service.currentState.currentItem?.ayahNumber,
            verse,
            reason: reader.id,
          );
          expect(service.currentState.highlightedAyah, verse);
          port.finish();
          await settle();
          await settle();
        }
        expect(port.playCalls, 7, reason: reader.id);
        await service.dispose();
      }
    },
  );
  test(
    'Preparing a source and silent intervals never highlight a verse as audible',
    () async {
      final pending = Completer<AudioSource>();
      final port = FakeAudioPort();
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
        sourceResolver: (_, __) => pending.future,
      );
      final loading = service.loadAyahPortion(portion());
      await settle();
      expect(service.currentState.isBuffering, isTrue);
      expect(service.currentState.highlightedAyah, isNull);
      port.publishState(playing: false, processing: ProcessingState.completed);
      expect(service.currentState.currentAyahIndex, 0);
      pending.complete(
        AudioSource.uri(Uri.parse('https://example.test/audio')),
      );
      await loading;
      expect(service.currentState.highlightedAyah, 1);
      await service.pause();
      expect(service.currentState.highlightedAyah, isNull);
      await service.dispose();
    },
  );
  test(
    'Fatiha visits all seven verses despite retained completion events on stop',
    () async {
      final port = StickyCompletedPort();
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
        sourceResolver: (_, item) async =>
            AudioSource.uri(Uri.parse('https://example.test/${item.id}')),
      );
      service.setRepetitionSettings(ayahRepeats: 1, intervalDelay: 0);
      await service.loadAyahPortion(
        List.generate(
          7,
          (i) => AyahPlaybackItem(
            surahNumber: 1,
            ayahNumber: i + 1,
            surahArabicName: 'الفاتحة',
          ),
        ),
      );
      for (var verse = 1; verse <= 7; verse++) {
        expect(service.currentState.currentItem?.ayahNumber, verse);
        expect(port.playing, isTrue);
        port.finish();
        await settle();
        await settle();
      }
      expect(port.playCalls, 7);
      expect(service.currentState.isPlaying, isFalse);
      await service.dispose();
    },
  );
  test(
    'Cursor visits every ayah N times in each of M cycles including 50 × 30',
    () {
      final cursor = RepetitionCursor()
        ..repeats = 50
        ..cycles = 30;
      cursor.reset(length: 2);
      final visits = <String, int>{};
      do {
        final key = '${cursor.cycle}:${cursor.index}';
        visits[key] = (visits[key] ?? 0) + 1;
      } while (cursor.advance());
      expect(visits.length, 60);
      expect(visits.values.every((n) => n == 50), isTrue);
    },
  );
  test(
    'Real audio engine completes 2 ayahs × 2 repeats × 2 cycles without duplicate completion',
    () async {
      final port = FakeAudioPort();
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
        sourceResolver: (_, __) async =>
            AudioSource.uri(Uri.parse('https://example.test/audio')),
      );
      service.setRepetitionSettings(
        ayahRepeats: 2,
        portionCycles: 2,
        intervalDelay: 0,
      );
      final heard = <int>[];
      await service.loadAyahPortion(portion());
      for (var i = 0; i < 8; i++) {
        await settle();
        heard.add(service.currentState.currentItem!.ayahNumber);
        port.finish();
        await settle();
      }
      expect(heard, [1, 1, 2, 2, 1, 1, 2, 2]);
      expect(port.playCalls, 8);
      expect(service.currentState.isPlaying, isFalse);
      await service.dispose();
    },
  );
  testWidgets(
    'Silent interval pauses and resumes without replaying the previous verse',
    (tester) async {
      final port = FakeAudioPort();
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
        sourceResolver: (_, __) async =>
            AudioSource.uri(Uri.parse('https://example.test/audio')),
      );
      service.setRepetitionSettings(
        ayahRepeats: 1,
        portionCycles: 1,
        intervalDelay: 3,
      );
      await service.loadAyahPortion(portion());
      port.finish();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(service.currentState.intervalSecondsRemaining, 2);
      await service.pause();
      await tester.pump(const Duration(seconds: 5));
      expect(port.playCalls, 1);
      expect(service.currentState.intervalSecondsRemaining, 2);
      await service.play();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(port.playCalls, 2);
      expect(service.currentState.currentItem!.ayahNumber, 2);
      await tester.runAsync(service.dispose);
    },
  );
  test(
    'Pause preserves position, apply of same range preserves it, stop resets cursor',
    () async {
      final port = FakeAudioPort();
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
        sourceResolver: (_, __) async =>
            AudioSource.uri(Uri.parse('https://example.test/audio')),
      );
      await service.loadAyahPortion(portion());
      await port.seek(const Duration(seconds: 4));
      await service.pause();
      await service.applyPortion(portion());
      await service.play();
      expect(port.position, const Duration(seconds: 4));
      expect(port.loadCalls, 1);
      await service.seekToAyahIndex(1);
      await service.stop();
      expect(service.currentState.currentAyahIndex, 0);
      expect(service.currentState.currentItem!.ayahNumber, 1);
      expect(port.position, Duration.zero);
      expect(service.currentState.isPlaying, isFalse);
      service.setRepetitionSettings(ayahRepeats: 99, portionCycles: 99);
      expect(service.currentState.targetAyahRepeats, 50);
      expect(service.currentState.targetPortionCycles, 30);
      await service.dispose();
    },
  );
  test(
    'Reciter change reloads the selected reader and source errors stop old audio',
    () async {
      final port = FakeAudioPort();
      final readers = <String>[];
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
        sourceResolver: (reader, _) async {
          readers.add(reader.id);
          if (reader.id == 'mustafa_azzawi') throw StateError('Unavailable');
          return AudioSource.uri(Uri.parse('https://example.test/audio'));
        },
      );
      await service.loadAyahPortion(portion());
      service.setRepetitionSettings(
        reciter: AppConstants.availableReciters.firstWhere(
          (r) => r.id == 'ali_jaber',
        ),
      );
      await settle();
      expect(readers.last, 'ali_jaber');
      service.setRepetitionSettings(
        reciter: AppConstants.availableReciters.firstWhere(
          (r) => r.id == 'mustafa_azzawi',
        ),
      );
      await settle();
      expect(service.currentState.errorMessage, isNotNull);
      expect(port.playing, isFalse);
      await service.dispose();
    },
  );
  test(
    'Ayah repetition reuses loaded source without reloading or audio stutter',
    () async {
      final port = FakeAudioPort();
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
        sourceResolver: (_, item) async =>
            AudioSource.uri(Uri.parse('https://example.test/${item.id}')),
      );
      service.setRepetitionSettings(
        ayahRepeats: 3,
        portionCycles: 1,
        intervalDelay: 0,
      );
      await service.loadAyahPortion(portion());
      expect(port.loadCalls, 1);
      expect(port.playCalls, 1);

      // Finish first repeat
      port.finish();
      await settle();
      await settle();
      expect(service.currentState.currentAyahRepeatCount, 2);
      expect(port.loadCalls, 1, reason: 'Repeats must not recreate/reload media source');
      expect(port.playCalls, 2);

      // Finish second repeat
      port.finish();
      await settle();
      await settle();
      expect(service.currentState.currentAyahRepeatCount, 3);
      expect(port.loadCalls, 1);
      expect(port.playCalls, 3);

      // Finish third repeat -> advances to ayah 2
      port.finish();
      await settle();
      await settle();
      expect(service.currentState.currentItem?.ayahNumber, 2);
      expect(service.currentState.currentAyahRepeatCount, 1);
      expect(port.loadCalls, 2, reason: 'New ayah loads new media source');
      expect(port.playCalls, 4);

      await service.dispose();
    },
  );
}
