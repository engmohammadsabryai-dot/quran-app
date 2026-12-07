import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_memorization_engine/core/audio/hybrid_audio_player_service.dart';
import 'package:quran_memorization_engine/core/constants/app_constants.dart';
import 'support/fake_audio_port.dart';
import 'audio_engine_test.dart' show StickyCompletedPort, settle;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Actual bundled Fatiha sources play all seven verses for every Hafs reciter without network',
    () async {
      for (final reader in AppConstants.getRecitersForRiwayah('hafs')) {
        final port = StickyCompletedPort();
        final service = HybridAudioPlayerService(
          backend: port,
          configureSession: false,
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
          expect(service.currentState.errorMessage, isNull, reason: reader.id);
          expect(
            service.currentState.currentItem?.ayahNumber,
            verse,
            reason: reader.id,
          );
          final source = port.lastSource;
          final uri = source is ClippingAudioSource
              ? source.child.uri
              : (source as UriAudioSource).uri;
          expect(uri.scheme, 'asset', reason: reader.id);
          if (source is ClippingAudioSource) {
            expect(source.end!.compareTo(source.start!), greaterThan(0));
          }
          expect(port.playing, isTrue);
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
    'All six riwayat have readers; restored non-Hafs mappings match the provider catalog',
    () {
      final evidence = jsonDecode(
        File('assets/data/riwayat-sources.json').readAsStringSync(),
      );
      for (final riwayah in AppConstants.availableRiwayat) {
        final readers = AppConstants.getRecitersForRiwayah(riwayah.id);
        expect(riwayah.isSupported, isTrue);
        expect(readers, isNotEmpty);
        if (riwayah.id == 'hafs') continue;
        for (final reader in readers) {
          final row = (evidence['readings'] as List).singleWhere(
            (r) => r['app_id'] == reader.id,
          );
          expect(reader.nameArabic, row['reciter']);
          expect(reader.directUrl, row['server']);
          expect(row['surah_total'], 114);
          expect(
            File(
              'assets/bundled_audio/riwayah_${reader.id}_001.mp3',
            ).lengthSync(),
            greaterThan(10000),
          );
        }
      }
    },
  );
  test('Every non-Hafs reciter loads verified offline Fatiha asset', () async {
    for (final riwayah in AppConstants.availableRiwayat.where(
      (r) => r.id != 'hafs',
    )) {
      for (final reader in AppConstants.getRecitersForRiwayah(riwayah.id)) {
        final port = FakeAudioPort();
        final service = HybridAudioPlayerService(
          backend: port,
          configureSession: false,
        );
        service.setRepetitionSettings(reciter: reader);
        await service.loadAyahPortion(const [
          AyahPlaybackItem(
            surahNumber: 1,
            ayahNumber: 1,
            surahArabicName: 'الفاتحة',
          ),
        ]);
        expect(service.currentState.currentItem?.isWholeSurah, isTrue);
        expect(
          (port.lastSource as UriAudioSource).uri.toString(),
          contains('riwayah_${reader.id}_001.mp3'),
        );
        await service.dispose();
      }
    }
  });

  for (final riwayah in AppConstants.availableRiwayat.where(
    (r) => r.id != 'hafs',
  )) {
    test(
      '${riwayah.id} plays one full surah without fake Hafs verse synchronization, then returns to Hafs',
      () async {
        final port = FakeAudioPort();
        final service = HybridAudioPlayerService(
          backend: port,
          configureSession: false,
        );
        service.setRepetitionSettings(
          reciter: AppConstants.getRecitersForRiwayah(riwayah.id).first,
        );
        final verses = List.generate(
          7,
          (i) => AyahPlaybackItem(
            surahNumber: 1,
            ayahNumber: i + 1,
            surahArabicName: 'الفاتحة',
          ),
        );
        await service.loadAyahPortion(verses);
        expect(service.currentState.currentItem?.isWholeSurah, isTrue);
        expect(service.currentState.totalAyahs, 1);
        expect(service.currentState.highlightedAyah, isNull);
        expect(
          (port.lastSource as UriAudioSource).uri.toString(),
          contains('riwayah_'),
        );
        await service.pause();
        service.setRepetitionSettings(
          reciter: AppConstants.getRecitersForRiwayah('hafs').first,
        );
        expect(service.currentState.totalAyahs, 7);
        expect(service.currentState.currentItem?.isWholeSurah, isFalse);
        expect(service.currentState.currentItem?.ayahNumber, 1);
        await service.dispose();
      },
    );
  }
}
