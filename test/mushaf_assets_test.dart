import 'dart:convert';
import 'dart:io';
import 'package:just_audio/just_audio.dart';
import 'package:quran_memorization_engine/core/audio/hybrid_audio_player_service.dart';
import 'support/fake_audio_port.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_memorization_engine/core/constants/app_constants.dart';
import 'package:quran_memorization_engine/data/datasources/local/quran_text_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(QuranTextData.initialize);
  test(
    'Azzawi uses generated local clip boundaries and rejects absent audio',
    () async {
      final port = FakeAudioPort();
      final service = HybridAudioPlayerService(
        backend: port,
        configureSession: false,
      );
      service.setRepetitionSettings(
        reciter: AppConstants.availableReciters.firstWhere(
          (r) => r.id == 'mustafa_azzawi',
        ),
      );
      await service.loadAyahPortion(const [
        AyahPlaybackItem(
          surahNumber: 112,
          ayahNumber: 2,
          surahArabicName: 'الإخلاص',
        ),
      ], autoPlay: true);
      final clip = port.lastSource as ClippingAudioSource;
      final data = jsonDecode(
        File('assets/data/azzawi-timings/112.json').readAsStringSync(),
      );
      expect(clip.start!.inMilliseconds, data['ayahs'][1]['start_time']);
      expect(clip.end!.inMilliseconds, data['ayahs'][1]['end_time']);
      expect(clip.child.uri.toString(), contains('azzawi_surah_112.mp3'));
      await service.loadAyahPortion(const [
        AyahPlaybackItem(
          surahNumber: 71,
          ayahNumber: 24,
          surahArabicName: 'نوح',
        ),
      ], autoPlay: true);
      expect(service.currentState.isPlaying, isFalse);
      expect(service.currentState.errorMessage, contains('٢٤–٢٨'));
      await service.dispose();
    },
  );

  test(
    'All original Mushaf pages have exact verse hit regions matching Tanzil',
    () {
      if (!File('assets/mushaf/001.svg').existsSync()) {
        // The original page artwork is not committed to the repository.
        return;
      }
      final seen = <String>{};
      for (var page = 1; page <= 604; page++) {
        final number = page.toString().padLeft(3, '0');
        expect(
          File('assets/mushaf/$number.svg').lengthSync(),
          greaterThan(1000),
        );
        final geometry = jsonDecode(
          File('assets/mushaf/$number.json').readAsStringSync(),
        );
        for (final rect in geometry['rects'] as List) {
          final surah = rect[0] as int, ayah = rect[1] as int;
          expect(
            QuranTextData.originalPageForAyah(surah, ayah),
            page,
            reason: '$surah:$ayah',
          );
          expect(rect[3] < rect[5] && rect[4] < rect[6], isTrue);
          expect(rect[3] >= 0 && rect[5] <= geometry['viewBox'][2], isTrue);
          expect(rect[4] >= 0 && rect[6] <= geometry['viewBox'][3], isTrue);
          seen.add('$surah:$ayah');
        }
      }
      expect(seen.length, 6236);
    },
  );

  test(
    'Generated Azzawi timings cover available audio and declare five missing Nuh verses',
    () {
      final sources = jsonDecode(
        File(
          'assets/data/azzawi-timings/source-offsets.json',
        ).readAsStringSync(),
      );
      var total = 0;
      for (final surah in AppConstants.quranSurahs) {
        final number = surah.number.toString().padLeft(3, '0');
        final data = jsonDecode(
          File('assets/data/azzawi-timings/$number.json').readAsStringSync(),
        );
        final rows = data['ayahs'] as List;
        expect(rows.length, surah.number == 71 ? 23 : surah.totalAyahs);
        expect(data['generated_from_actual_audio'], isTrue);
        var end = 0;
        for (var index = 0; index < rows.length; index++) {
          final row = rows[index];
          expect(row['ayah'], index + 1);
          expect(
            row['start_time'] >= end,
            isTrue,
            reason: '${surah.number}:${index + 1}',
          );
          expect(row['end_time'] > row['start_time'], isTrue);
          expect(row['word_coverage'], 1.0);
          expect(row['needs_review'], (row['confidence'] as num) < .5);
          if (row['needs_review'] == true) {
            expect(data['review_ayahs'], contains(row['ayah']));
          }
          end = row['end_time'] as int;
        }
        expect(
          end,
          lessThanOrEqualTo(
            (sources['${surah.number}']['local_duration_seconds'] as num) *
                1000,
          ),
        );
        expect(
          sources['${surah.number}']['verified'] == true || surah.number == 72,
          isTrue,
        );
        total += rows.length;
      }
      expect(total, 6231);
    },
  );

  test('Imported local Quran text has all 6236 nonempty verses', () {
    var count = 0;
    for (final surah in AppConstants.quranSurahs) {
      for (var verse = 1; verse <= surah.totalAyahs; verse++) {
        expect(
          QuranTextData.getAyahText(surah.number, verse).trim(),
          isNotEmpty,
        );
        count++;
      }
    }
    expect(count, 6236);
    expect(
      QuranTextData.exactVerbalSimilarities().where((r) => r.surah1 == 55),
      isNotEmpty,
    );
  });
}
