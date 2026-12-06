import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_memorization_engine/core/audio/hybrid_audio_player_service.dart';
import 'package:quran_memorization_engine/core/constants/app_constants.dart';
import 'support/fake_audio_port.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

List<AyahPlaybackItem> fatiha() => List.generate(
  7,
  (i) => AyahPlaybackItem(
    surahNumber: 1,
    ayahNumber: i + 1,
    surahArabicName: 'الفاتحة',
  ),
);

List<dynamic> fakeTimings(int surah, {int? count}) {
  final total = count ?? AppConstants.getSurah(surah).totalAyahs;
  return List.generate(
    total,
    (i) => {
      'ayah': i + 1,
      'start_time': i * 2000,
      'end_time': (i + 1) * 2000,
    },
  );
}

ReciterInfo readerOf(String id) =>
    AppConstants.availableReciters.firstWhere((r) => r.id == id);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('The highlight holds on the verse through the silent repeat pause', () async {
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
      sourceResolver: (_, __) async => AudioSource.asset('assets/audio/v.mp3'),
    );
    service.setRepetitionSettings(ayahRepeats: 2, intervalDelay: 3);
    await service.loadAyahPortion(fatiha());
    expect(service.currentState.highlightedAyah, 1);
    port.finish();
    await settle();
    await settle();
    expect(service.currentState.isInIntervalDelay, isTrue);
    expect(service.currentState.highlightedAyah, 1);
    await service.dispose();
  });

  test('The highlight holds on the previous verse while the next one loads', () async {
    final gate = Completer<AudioSource>();
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
      sourceResolver: (_, item) => item.id == '1_2'
          ? gate.future
          : Future.value(AudioSource.asset('assets/audio/v.mp3')),
    );
    service.setRepetitionSettings(ayahRepeats: 1, intervalDelay: 0);
    await service.loadAyahPortion(fatiha());
    expect(service.currentState.highlightedAyah, 1);
    port.finish();
    await settle();
    await settle();
    expect(service.currentState.isBuffering, isTrue);
    expect(service.currentState.highlightedAyah, 1);
    gate.complete(AudioSource.asset('assets/audio/v.mp3'));
    await settle();
    await settle();
    expect(service.currentState.highlightedAyah, 2);
    await service.dispose();
  });

  test('Verified non-Hafs timings play verse by verse from the chosen verse', () async {
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
      timingsLoader: (reader, surah) async => fakeTimings(surah),
    );
    service.setRepetitionSettings(
      reciter: readerOf('husary_warsh'),
      ayahRepeats: 1,
      intervalDelay: 0,
    );
    await service.loadAyahPortion(fatiha(), startIndex: 2);
    expect(service.currentState.errorMessage, isNull);
    expect(service.currentState.totalAyahs, 7);
    expect(service.currentState.currentItem?.ayahNumber, 3);
    expect(service.currentState.highlightedAyah, 3);
    expect(service.currentState.notice, isNull);
    final source = port.lastSource;
    expect(source, isA<ClippingAudioSource>());
    final clip = source as ClippingAudioSource;
    expect(clip.start, const Duration(milliseconds: 4000));
    expect(clip.end, const Duration(milliseconds: 6000));
    expect(
      clip.child.uri.toString(),
      contains('riwayah_husary_warsh_001.mp3'),
    );
    await service.dispose();
  });

  test('A reading with a different verse count plays the surah whole and says why', () async {
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
      timingsLoader: (reader, surah) async => fakeTimings(surah, count: 6),
    );
    service.setRepetitionSettings(
      reciter: readerOf('kouchi_warsh'),
      ayahRepeats: 1,
      intervalDelay: 0,
    );
    await service.loadAyahPortion(fatiha(), startIndex: 2);
    expect(service.currentState.totalAyahs, 1);
    expect(service.currentState.currentItem?.isWholeSurah, isTrue);
    expect(service.currentState.highlightedAyah, isNull);
    expect(service.currentState.notice, contains('يختلف'));
    await service.dispose();
  });

  test('A reading without any timing source plays whole and says why', () async {
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
    );
    service.setRepetitionSettings(
      reciter: readerOf('soufi_hamzah'),
      ayahRepeats: 1,
      intervalDelay: 0,
    );
    await service.loadAyahPortion(fatiha());
    expect(service.currentState.totalAyahs, 1);
    expect(service.currentState.currentItem?.isWholeSurah, isTrue);
    expect(service.currentState.notice, contains('لا يتوفر مصدر توقيتات'));
    await service.dispose();
  });

  test('The next verse source is prepared while the current verse plays', () async {
    final resolved = <String>[];
    final port = FakeAudioPort();
    final service = HybridAudioPlayerService(
      backend: port,
      configureSession: false,
      sourceResolver: (reader, item) async {
        resolved.add(item.id);
        return AudioSource.asset('assets/audio/${item.id}.mp3');
      },
    );
    await service.loadAyahPortion(fatiha());
    await settle();
    expect(resolved.first, '1_1');
    expect(resolved, contains('1_2'));
    await service.dispose();
  });

  test('A reader with no audio URL fails loudly instead of playing another reciter', () {
    const orphan = ReciterInfo(
      id: 'orphan',
      nameArabic: 'قارئ بلا رابط',
      nameEnglish: 'Orphan',
      riwayahId: 'hafs',
      cdnSubfolder: '',
      style: '',
    );
    expect(() => orphan.getSurahAudioUrl(1), throwsStateError);
  });
}
