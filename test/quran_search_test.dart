import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_memorization_engine/data/datasources/local/quran_text_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final raw = File('assets/data/kfgqpc-hafs.json').readAsStringSync();
    QuranTextData.loadFromJsonString(raw);
  });

  group('Quran Search & Imlaey Dataset Tests', () {
    test(
      'Dataset contains both Uthmanic text and Imlaey text for all 6236 verses',
      () {
        final file = File('assets/data/kfgqpc-hafs.json');
        expect(file.existsSync(), isTrue);

        final data =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final list = data['quran'] as List;
        expect(list.length, equals(6236));

        for (final item in list) {
          final text = item['text'] as String?;
          final imlaey = item['imlaey'] as String?;
          expect(text, isNotNull);
          expect(text!.trim().isNotEmpty, isTrue);
          expect(imlaey, isNotNull);
          expect(imlaey!.trim().isNotEmpty, isTrue);
        }
      },
    );

    test('getAyahImlaeyText retrieves accurate Imlaey text for key verses', () {
      final fatihah1 = QuranTextData.getAyahImlaeyText(1, 1);
      expect(fatihah1, equals('بسم الله الرحمن الرحيم'));

      final ikhlas1 = QuranTextData.getAyahImlaeyText(112, 1);
      expect(ikhlas1, equals('قل هو الله أحد'));

      final hijr9 = QuranTextData.getAyahImlaeyText(15, 9);
      expect(hijr9, contains('نزلنا الذكر'));
    });

    test(
      'normalizeArabic properly normalizes hamzas, alifs and diacritics',
      () {
        expect(
          QuranTextData.normalizeArabic('بِسۡمِ ٱللَّهِ'),
          equals('بسم الله'),
        );
        expect(
          QuranTextData.normalizeArabic('إِنَّا أَنزَلْنَاهُ'),
          equals('انا انزلناه'),
        );
        expect(QuranTextData.normalizeArabic('الصَّلَاةَ'), equals('الصلاه'));
        expect(QuranTextData.normalizeArabic('يُؤْمِنُونَ'), equals('يومنون'));
      },
    );

    test(
      'searchQuran matches verses accurately without sensitive diacritics',
      () {
        // 1. Search for Al-Hijr Ayah 9
        final hijrResults = QuranTextData.searchQuran('نزلنا الذكر');
        expect(hijrResults.isNotEmpty, isTrue);
        final matchHijr = hijrResults.firstWhere(
          (r) => r.surahNumber == 15 && r.ayahNumber == 9,
        );
        expect(matchHijr.surahArabicName, equals('الحجر'));
        expect(matchHijr.pageNumber, equals(262));

        // 2. Search for Ayat Al-Kursi
        final kursiResults = QuranTextData.searchQuran('الحي القيوم');
        expect(kursiResults.isNotEmpty, isTrue);
        expect(
          kursiResults.any((r) => r.surahNumber == 2 && r.ayahNumber == 255),
          isTrue,
        );

        // 3. Search for Al-Ikhlas
        final ikhlasResults = QuranTextData.searchQuran('قل هو الله احد');
        expect(ikhlasResults.isNotEmpty, isTrue);
        expect(ikhlasResults.first.surahNumber, equals(112));
        expect(ikhlasResults.first.ayahNumber, equals(1));
      },
    );

    test(
      'searchQuran returns empty list for single character or non-matching queries',
      () {
        expect(QuranTextData.searchQuran('ا'), isEmpty);
        expect(QuranTextData.searchQuran(''), isEmpty);
        expect(QuranTextData.searchQuran('كلمة_غير_موجودة_نهائيا'), isEmpty);
      },
    );
  });
}
