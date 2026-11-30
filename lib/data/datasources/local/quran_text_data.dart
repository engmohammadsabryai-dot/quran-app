import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../../../core/constants/app_constants.dart';
import 'quran_metadata.dart';
import '../../../domain/models/mutashabiha_item.dart';

class MadaniPageInfo {
  final int pageNumber;
  final int surahNumber;
  final String surahArabicName;
  final int startAyah;
  final int endAyah;
  final int juzNumber;
  final int hizbNumber;
  final int rubNumber;

  const MadaniPageInfo({
    required this.pageNumber,
    required this.surahNumber,
    required this.surahArabicName,
    required this.startAyah,
    required this.endAyah,
    required this.juzNumber,
    required this.hizbNumber,
    required this.rubNumber,
  });
}

class QuranSearchResult {
  final int surahNumber;
  final int ayahNumber;
  final String surahArabicName;
  final String uthmanicText;
  final String imlaeyText;
  final int pageNumber;
  final int juzNumber;
  final int hizbNumber;
  final int rubNumber;

  const QuranSearchResult({
    required this.surahNumber,
    required this.ayahNumber,
    required this.surahArabicName,
    required this.uthmanicText,
    required this.imlaeyText,
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbNumber,
    required this.rubNumber,
  });
}

class QuranTextData {
  static final Map<String, String> _allVerses = {};
  static final Map<String, String> _allImlaeyVerses = {};
  static bool _isInitialized = false;
  static Map<String, dynamic> _originalPages = {};
  static int originalPageForAyah(int surah, int ayah) =>
      _originalPages['${surah}_$ayah'] as int? ??
      getAyahInfo(surah, ayah).pageNumber;

  static List<MutashabihaItem> exactVerbalSimilarities() {
    final groups = <String, List<(int, int, String)>>{};
    for (final entry in _allVerses.entries) {
      final key = entry.key.split('_');
      final normalized = entry.value
          .replaceAll(
            RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'),
            '',
          )
          .replaceAll(RegExp('[أإآٱ]'), 'ا')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (normalized.split(' ').length < 4) continue;
      groups.putIfAbsent(normalized, () => []).add((
        int.parse(key[0]),
        int.parse(key[1]),
        entry.value,
      ));
    }
    final result = <MutashabihaItem>[];
    for (final group in groups.values.where((g) => g.length > 1)) {
      for (var i = 0; i < group.length - 1; i++) {
        final a = group[i], b = group[i + 1];
        result.add(
          MutashabihaItem(
            id: 10000 + result.length,
            surah1: a.$1,
            surah1Name: AppConstants.getSurah(a.$1).nameArabic,
            ayah1: a.$2,
            text1: a.$3,
            surah2: b.$1,
            surah2Name: AppConstants.getSurah(b.$1).nameArabic,
            ayah2: b.$2,
            text2: b.$3,
            category: 'تطابق لفظي',
            differenceHighlight: 'النص متطابق لفظيًا في الموضعين.',
            ruleMnemonic:
                'اربط كل موضع بسياقه والآيات التي قبله وبعده لتثبيت ترتيب المواضع.',
          ),
        );
      }
    }
    return result;
  }

  /// Loads complete 6,236 Uthmanic verses of all 114 Surahs from bundled asset
  static Future<void> initialize() async {
    if (_isInitialized && _allVerses.isNotEmpty) return;
    try {
      final jsonStr = await rootBundle.loadString(
        'assets/data/kfgqpc-hafs.json',
      );
      loadFromJsonString(jsonStr);
      _originalPages =
          jsonDecode(await rootBundle.loadString('assets/mushaf/page-map.json'))
              as Map<String, dynamic>;
      if (!_isInitialized) {
        throw const FormatException('Incomplete Quran dataset');
      }
    } catch (e) {
      debugPrint('⚠️ Error loading full Quran Uthmanic JSON: $e');
      rethrow;
    }
  }

  /// Populate verse map synchronously from decoded JSON string
  static void loadFromJsonString(String jsonStr) {
    try {
      final data = jsonDecode(jsonStr) as Map<String, dynamic>;
      final list = data['quran'] as List;
      final verses = <String, String>{};
      final imlaeyVerses = <String, String>{};
      for (final item in list) {
        final chapter = item['chapter'];
        final verse = item['verse'];
        final text = item['text'] as String;
        final imlaey = (item['imlaey'] as String?) ?? '';
        if (chapter is! int ||
            chapter < 1 ||
            chapter > 114 ||
            verse is! int ||
            verse < 1 ||
            verse > AppConstants.getSurah(chapter).totalAyahs ||
            text.trim().isEmpty) {
          throw const FormatException('Invalid Quran verse');
        }
        final key = '${chapter}_$verse';
        if (verses.containsKey(key)) {
          throw const FormatException('Duplicate Quran verse');
        }
        verses[key] = text;
        if (imlaey.isNotEmpty) {
          imlaeyVerses[key] = imlaey;
        }
      }
      _allVerses
        ..clear()
        ..addAll(verses);
      _allImlaeyVerses
        ..clear()
        ..addAll(imlaeyVerses);
      _isInitialized = verses.length == 6236;
      debugPrint(
        '📖 Loaded ${_allVerses.length} authentic Uthmanic verses successfully (with ${_allImlaeyVerses.length} Imlaey references)',
      );
    } catch (e) {
      debugPrint('⚠️ Error parsing Quran JSON: $e');
    }
  }

  static String getAyahImlaeyText(int surah, int ayah) =>
      _allImlaeyVerses['${surah}_$ayah'] ?? '';

  static String normalizeArabic(String text) {
    return text
        .replaceAll(
          RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'),
          '',
        )
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll(RegExp('[ى]'), 'ي')
        .replaceAll(RegExp('[ة]'), 'ه')
        .replaceAll(RegExp('[ؤ]'), 'و')
        .replaceAll(RegExp('[ئ]'), 'ي')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<QuranSearchResult> searchQuran(String query, {int limit = 50}) {
    final q = normalizeArabic(query);
    if (q.length < 2) return const [];
    final results = <QuranSearchResult>[];
    for (final entry in _allVerses.entries) {
      final key = entry.key.split('_');
      final surah = int.parse(key[0]);
      final ayah = int.parse(key[1]);
      final uthmanic = entry.value;
      final imlaey = _allImlaeyVerses[entry.key] ?? '';

      final normImlaey = normalizeArabic(imlaey);
      final normUthmanic = normalizeArabic(uthmanic);

      if (normImlaey.contains(q) || normUthmanic.contains(q)) {
        final info = getAyahInfo(surah, ayah);
        final surahInfo = AppConstants.getSurah(surah);
        results.add(
          QuranSearchResult(
            surahNumber: surah,
            ayahNumber: ayah,
            surahArabicName: surahInfo.nameArabic,
            uthmanicText: uthmanic,
            imlaeyText: imlaey,
            pageNumber: originalPageForAyah(surah, ayah),
            juzNumber: info.juzNumber,
            hizbNumber: info.hizbNumber,
            rubNumber: info.rubNumber,
          ),
        );
        if (results.length >= limit) break;
      }
    }
    return results;
  }

  // Convert Western numbers to Arabic-Indic digits (١, ٢, ٣...)
  static String toArabicDigits(int number) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number.toString().split('').map((char) {
      final digit = int.tryParse(char);
      return digit != null ? arabicDigits[digit] : char;
    }).join();
  }

  // Ordinal words for Juz and Hizb
  static const Map<int, String> arabicOrdinalWords = {
    1: 'الأَوَّلُ',
    2: 'الثَّانِي',
    3: 'الثَّالِثُ',
    4: 'الرَّابِعُ',
    5: 'الخَامِسُ',
    6: 'السَّادِسُ',
    7: 'السَّابِعُ',
    8: 'الثَّامِنُ',
    9: 'التَّاسِعُ',
    10: 'العَاشِرُ',
    11: 'الحَادِي عَشَرَ',
    12: 'الثَّانِي عَشَرَ',
    13: 'الثَّالِثَ عَشَرَ',
    14: 'الرَّابِعَ عَشَرَ',
    15: 'الخَامِسَ عَشَرَ',
    16: 'السَّادِسَ عَشَرَ',
    17: 'السَّابِعَ عَشَرَ',
    18: 'الثَّامِنَ عَشَرَ',
    19: 'التَّاسِعَ عَشَرَ',
    20: 'العِشْرُونَ',
    21: 'الحَادِي وَالعِشْرُونَ',
    22: 'الثَّانِي وَالعِشْرُونَ',
    23: 'الثَّالِثُ وَالعِشْرُونَ',
    24: 'الرَّابِعُ وَالعِشْرُونَ',
    25: 'الخَامِسُ وَالعِشْرُونَ',
    26: 'السَّادِسُ وَالعِشْرُونَ',
    27: 'السَّابِعُ وَالعِشْرُونَ',
    28: 'الثَّامِنُ وَالعِشْرُونَ',
    29: 'التَّاسِعُ وَالعِشْرُونَ',
    30: 'الثَّلَاثُونَ',
  };

  // Uthmanic Verses Dictionary
  static const Map<String, String> uthmanicVerses = {
    // Surah 1: Al-Fatihah
    '1_1': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
    '1_2': 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ',
    '1_3': 'الرَّحْمَٰنِ الرَّحِيمِ',
    '1_4': 'مَالِكِ يَوْمِ الدِّينِ',
    '1_5': 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
    '1_6': 'اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ',
    '1_7':
        'صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ عَلَيْهِمْ وَلَا الضَّالِّينَ',

    // Surah 2: Al-Baqarah (1 - 25)
    '2_1': 'الم',
    '2_2': 'ذَٰلِكَ الْكِتَابُ لَا رَيْبَ ۛ فِيهِ ۛ هُدًى لِّلْمُتَّقِينَ',
    '2_3':
        'الَّذِينَ يُؤْمِنُونَ بِالْغَيْبِ وَيُقِيمُونَ الصَّلَاةَ وَمِمَّا رَزَقْنَاهُمْ يُنفِقُونَ',
    '2_4':
        'وَالَّذِينَ يُؤْمِنُونَ بِمَا أُنزِلَ إِلَيْكَ وَمَا أُنزِلَ مِن قَبْلِكَ وَبِالْآخِرَةِ هُمْ يُوقِنُونَ',
    '2_5':
        'أُولَـٰئِكَ عَلَىٰ هُدًى مِّن رَّبِّهِمْ ۖ وَأُولَـٰئِكَ هُمُ الْمُفْلِحُونَ',
    '2_6':
        'إِنَّ الَّذِينَ كَفَرُوا سَوَاءٌ عَلَيْهِمْ أَأَنذَرْتَهُمْ أَمْ لَمْ تُنذِرْهُمْ لَا يُؤْمِنُونَ',
    '2_7':
        'خَتَمَ اللَّهُ عَلَىٰ قُلُوبِهِمْ وَعَلَىٰ سَمْعِهِمْ ۖ وَعَلَىٰ أَبْصَارِهِمْ غِشَاوَةٌ ۖ وَلَهُمْ عَذَابٌ عَظِيمٌ',
    '2_8':
        'وَمِنَ النَّاسِ مَن يَقُولُ آمَنَّا بِاللَّهِ وَبِالْيَوْمِ الْآخِرِ وَمَا هُم بِمُؤْمِنِينَ',
    '2_9':
        'يُخَادِعُونَ اللَّهَ وَالَّذِينَ آمَنُوا وَمَا يَخْدَعُونَ إِلَّا أَنفُسَهُمْ وَمَا يَشْعُرُونَ',
    '2_10':
        'فِي قُلُوبِهِم مَّرَضٌ فَزَادَهُمُ اللَّهُ مَرَضًا ۖ وَلَهُمْ عَذَابٌ أَلِيمٌ بِمَا كَانُوا يَكْذِبُونَ',
    '2_11':
        'وَإِذَا قِيلَ لَهُمْ لَا تُفْسِدُوا فِي الْأَرْضِ قَالُوا إِنَّمَا نَحْنُ مُصْلِحُونَ',
    '2_12': 'أَلَا إِنَّهُمْ هُمُ الْمُفْسِدُونَ وَلَـٰكِن لَّا يَشْعُرُونَ',
    '2_13':
        'وَإِذَا قِيلَ لَهُمْ آمِنُوا كَمَا آمَنَ النَّاسُ قَالُوا أَنُؤْمِنُ كَمَا آمَنَ السُّفَهَاءُ ۗ أَلَا إِنَّهُمْ هُمُ السُّفَهَاءُ وَلَـٰكِن لَّا يَعْلَمُونَ',
    '2_14':
        'وَإِذَا لَقُوا الَّذِينَ آمَنُوا قَالُوا آمَنَّا وَإِذَا خَلَوْا إِلَىٰ شَيَاطِينِهِمْ قَالُوا إِنَّا مَعَكُمْ إِنَّمَا نَحْنُ مُسْتَهْزِئُونَ',
    '2_15':
        'اللَّهُ يَسْتَهْزِئُ بِهِمْ وَيَمُدُّهُمْ فِي طُغْيَانِهِمْ يَعْمَهُونَ',
    '2_16':
        'أُولَـٰئِكَ الَّذِينَ اشْتَرَوُا الضَّلَالَةَ بِالْهُدَىٰ فَمَا رَبِحَت تِّجَارَتُهُمْ وَمَا كَانُوا مُهْتَدِينَ',
    '2_17':
        'مَثَلُهُمْ كَمَثَلِ الَّذِي اسْتَوْقَدَ نَارًا فَلَمَّا أَضَاءَتْ مَا حَوْلَهُ ذَهَبَ اللَّهُ بِنُورِهِمْ وَتَرَكَهُمْ فِي ظُلُمَاتٍ لَّا يُبْصِرُونَ',
    '2_18': 'صُمٌّ بُكْمٌ عُمْيٌ فَهُمْ لَا يَرْجِعُونَ',
    '2_19':
        'أَوْ كَصَيِّبٍ مِّنَ السَّمَاءِ فِيهِ ظُلُمَاتٌ وَرَعْدٌ وَبَرْقٌ يَجْعَلُونَ أَصَابِعَهُمْ فِي آذَانِهِم مِّنَ الصَّوَاعِقِ حَذَرَ الْمَوْتِ ۚ وَاللَّهُ مُحِيطٌ بِالْكَافِرِينَ',
    '2_20':
        'يَكَادُ الْبَرْقُ يَخْطَفُ أَبْصَارَهُمْ ۖ كُلَّمَا أَضَاءَ لَهُم مَّشَوْا فِيهِ وَإِذَا أَظْلَمَ عَلَيْهِمْ قَامُوا ۚ وَلَوْ شَاءَ اللَّهُ لَذَهَبَ بِسَمْعِهِمْ وَأَبْصَارِهِمْ ۚ إِنَّ اللَّهَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
    '2_21':
        'يَا أَيُّهَا النَّاسُ اعْبُدُوا رَبَّكُمُ الَّذِي خَلَقَكُمْ وَالَّذِينَ مِن قَبْلِكُمْ لَعَلَّكُمْ تَتَّقُونَ',
    '2_22':
        'الَّذِي جَعَلَ لَكُمُ الْأَرْضَ فِرَاشًا وَالسَّمَاءَ بِنَاءً وَأَنزَلَ مِنَ السَّمَاءِ مَاءً فَأَخْرَجَ بِهِ مِنَ الثَّمَرَاتِ رِزْقًا لَّكُمْ ۖ فَلَا تَجْعَلُوا لِلَّهِ أَندَادًا وَأَنتُمْ تَعْلَمُونَ',
    '2_23':
        'وَإِن كُنتُمْ فِي رَيْبٍ مِّمَّا نَزَّلْنَا عَلَىٰ عَبْدِنَا فَأْتُوا بِسُورَةٍ مِّن مِّثْلِهِ وَادْعُوا شُهَدَاءَكُم مِّن دُونِ اللَّهِ إِن كُنتُمْ صَادِقِينَ',
    '2_24':
        'فَإِن لَّمْ تَفْعَلُوا وَلَن تَفْعَلُوا فَاتَّقُوا النَّارَ الَّتِي وَقُودُهَا النَّاسُ وَالْحِجَارَةُ ۖ أُعِدَّتْ لِلْكَافِرِينَ',
    '2_25':
        'وَبَشِّرِ الَّذِينَ آمَنُوا وَعَمِلُوا الصَّالِحَاتِ أَنَّ لَهُمْ جَنَّاتٍ تَجْرِي مِن تَحْتِهَا الْأَنْهَارُ ۖ كُلَّمَا رُزِقُوا مِنْهَا مِن ثَمَرَةٍ رِّزْقًا ۙ قَالُوا هَـٰذَا الَّذِي رُزِقْنَا مِن قَبْلُ ۖ وَأُتُوا بِهِ مُتَشَابِهًا ۖ وَلَهُمْ فِيهَا أَزْوَاجٌ مُّطَهَّرَةٌ ۖ وَهُمْ فِيهَا خَالِدُونَ',

    // Surah 36: Ya-Sin (1 - 5)
    '36_1': 'يس',
    '36_2': 'وَالْقُرْآنِ الْحَكِيمِ',
    '36_3': 'إِنَّكَ لَمِنَ الْمُرْسَلِينَ',
    '36_4': 'عَلَىٰ صِرَاطٍ مُّسْتَقِيمٍ',
    '36_5': 'تَنزِيلَ الْعَزِيزِ الرَّحِيمِ',

    // Surah 67: Al-Mulk (1 - 5)
    '67_1':
        'تَبَارَكَ الَّذِي بِيَدِهِ الْمُلْكُ وَهُوَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
    '67_2':
        'الَّذِي خَلَقَ الْمَوْتَ وَالْحَيَاةَ لِيَبْلُوَكُمْ أَيُّكُمْ أَحْسَنُ عَمَلًا ۚ وَهُوَ الْعَزِيزُ الْغَفُورُ',
    '67_3':
        'الَّذِي خَلَقَ سَبْعَ سَمَاوَاتٍ طِبَاقًا ۖ مَّا تَرَىٰ فِي خَلْقِ الرَّحْمَٰنِ مِن تَفَاوُتٍ ۖ فَارْجِعِ الْبَصَرَ هَلْ تَرَىٰ مِن فُطُورٍ',
    '67_4':
        'ثُمَّ ارْجِعِ الْبَصَرَ كَرَّتَيْنِ يَنقَلِبْ إِلَيْكَ الْبَصَرُ خَاسِئًا وَهُوَ حَسِيرٌ',
    '67_5':
        'وَلَقَدْ زَيَّنَّا السَّمَاءَ الدُّنْيَا بِمَصَابِيحَ وَجَعَلْنَاهَا رُجُومًا لِّلشَّيَاطِينِ ۖ وَأَعْتَدْنَا لَهُمْ عَذَابَ السَّعِيرِ',

    // Surah 108: Al-Kawthar (1 - 3)
    '108_1': 'إِنَّا أَعْطَيْنَاكَ الْكَوْثَرَ',
    '108_2': 'فَصَلِّ لِرَبِّكَ وَانْحَرْ',
    '108_3': 'إِنَّ شَانِئَكَ هُوَ الْأَبْتَرُ',

    // Surah 109: Al-Kafirun (1 - 6)
    '109_1': 'قُلْ يَا أَيُّهَا الْكَافِرُونَ',
    '109_2': 'لَا أَعْبُدُ مَا تَعْبُدُونَ',
    '109_3': 'وَلَا أَنتُمْ عَابِدُونَ مَا أَعْبُدُ',
    '109_4': 'وَلَا أَنَا عَابِدٌ مَّا عَبَدتُّمْ',
    '109_5': 'وَلَا أَنتُمْ عَابِدُونَ مَا أَعْبُدُ',
    '109_6': 'لَكُمْ دِينُكُمْ وَلِيَ دِينِ',

    // Surah 110: An-Nasr (1 - 3)
    '110_1': 'إِذَا جَاءَ نَصْرُ اللَّهِ وَالْفَتْحُ',
    '110_2': 'وَرَأَيْتَ النَّاسَ يَدْخُلُونَ فِي دِينِ اللَّهِ أَفْوَاجًا',
    '110_3':
        'فَسَبِّحْ بِحَمْدِ رَبِّكَ وَاسْتَغْفِرْهُ ۚ إِنَّهُ كَانَ تَوَّابًا',

    // Surah 111: Al-Masad (1 - 5)
    '111_1': 'تَبَّتْ يَدَا أَبِي لَهَبٍ وَتَبَّ',
    '111_2': 'مَا أَغْنَىٰ عَنْهُ مَالُهُ وَمَا كَسَبَ',
    '111_3': 'سَيَصْلَىٰ نَارًا ذَاتَ لَهَبٍ',
    '111_4': 'وَامْرَأَتُهُ حَمَّالَةَ الْحَطَبِ',
    '111_5': 'فِي جِيدِهَا حَبْلٌ مِّن مَّسَدٍ',

    // Surah 112: Al-Ikhlas (1 - 4)
    '112_1': 'قُلْ هُوَ اللَّهُ أَحَدٌ',
    '112_2': 'اللَّهُ الصَّمَدُ',
    '112_3': 'لَمْ يَلِدْ وَلَمْ يُولَدْ',
    '112_4': 'وَلَمْ يَكُن لَّهُ كُفُوًا أَحَدٌ',

    // Surah 113: Al-Falaq (1 - 5)
    '113_1': 'قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ',
    '113_2': 'مِن شَرِّ مَا خَلَقَ',
    '113_3': 'وَمِن شَرِّ غَاسِقٍ إِذَا وَقَبَ',
    '113_4': 'وَمِن شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ',
    '113_5': 'وَمِن شَرِّ حَاسِدٍ إِذَا حَسَدَ',

    // Surah 114: An-Nas (1 - 6)
    '114_1': 'قُلْ أَعُوذُ بِرَبِّ النَّاسِ',
    '114_2': 'مَلِكِ النَّاسِ',
    '114_3': 'إِلَٰهِ النَّاسِ',
    '114_4': 'مِن شَرِّ الْوَسْوَاسِ الْخَنَّاسِ',
    '114_5': 'الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ',
    '114_6': 'مِنَ الْجِنَّةِ وَالنَّاسِ',
  };

  // Madani Pages Canonical Mapping
  static const Map<int, MadaniPageInfo> madaniPages = {
    1: MadaniPageInfo(
      pageNumber: 1,
      surahNumber: 1,
      surahArabicName: 'الفَاتِحَة',
      startAyah: 1,
      endAyah: 7,
      juzNumber: 1,
      hizbNumber: 1,
      rubNumber: 1,
    ),
    2: MadaniPageInfo(
      pageNumber: 2,
      surahNumber: 2,
      surahArabicName: 'البَقَرَة',
      startAyah: 1,
      endAyah: 5,
      juzNumber: 1,
      hizbNumber: 1,
      rubNumber: 1,
    ),
    3: MadaniPageInfo(
      pageNumber: 3,
      surahNumber: 2,
      surahArabicName: 'البَقَرَة',
      startAyah: 6,
      endAyah: 16,
      juzNumber: 1,
      hizbNumber: 1,
      rubNumber: 1,
    ),
    4: MadaniPageInfo(
      pageNumber: 4,
      surahNumber: 2,
      surahArabicName: 'البَقَرَة',
      startAyah: 17,
      endAyah: 24,
      juzNumber: 1,
      hizbNumber: 1,
      rubNumber: 1,
    ),
    5: MadaniPageInfo(
      pageNumber: 5,
      surahNumber: 2,
      surahArabicName: 'البَقَرَة',
      startAyah: 25,
      endAyah: 29,
      juzNumber: 1,
      hizbNumber: 1,
      rubNumber: 1,
    ),
    604: MadaniPageInfo(
      pageNumber: 604,
      surahNumber: 112,
      surahArabicName: 'الإِخْلَاص',
      startAyah: 1,
      endAyah: 4,
      juzNumber: 30,
      hizbNumber: 60,
      rubNumber: 240,
    ),
  };

  // Get Page Details dynamically
  static MadaniPageInfo getPageInfo(int page) {
    return getPageSegments(page).first;
  }

  static int _absolute((int, int) verse) {
    return _surahOffsets[verse.$1 - 1] + verse.$2;
  }

  static final List<int> _surahOffsets = List.generate(
    114,
    (index) => AppConstants.quranSurahs
        .take(index)
        .fold(0, (sum, s) => sum + s.totalAyahs),
  );
  static final Map<int, List<MadaniPageInfo>> _pageSegments = {};
  static final Map<int, List<MadaniPageInfo>> _quarterSegments = {};

  static int _division(List<(int, int)> starts, int absolute) =>
      starts.lastIndexWhere((v) => _absolute(v) <= absolute) + 1;

  static MadaniPageInfo getAyahInfo(int surah, int ayah) {
    RangeError.checkValueInInterval(surah, 1, 114);
    final info = AppConstants.getSurah(surah);
    RangeError.checkValueInInterval(ayah, 1, info.totalAyahs);
    final absolute = _absolute((surah, ayah));
    final quarter = _division(quarterStarts, absolute);
    return MadaniPageInfo(
      pageNumber: _division(pageStarts, absolute),
      surahNumber: surah,
      surahArabicName: info.nameArabic,
      startAyah: ayah,
      endAyah: ayah,
      juzNumber: _division(juzStarts, absolute),
      hizbNumber: (quarter - 1) ~/ 4 + 1,
      rubNumber: quarter,
    );
  }

  static List<MadaniPageInfo> _segments(List<(int, int)> starts, int index) {
    RangeError.checkValueInInterval(index, 1, starts.length);
    final start = starts[index - 1];
    final end = index == starts.length ? (114, 7) : starts[index];
    final endAbsolute = _absolute(end) - 1;
    final result = <MadaniPageInfo>[];
    for (var surah = start.$1; surah <= end.$1; surah++) {
      final info = AppConstants.getSurah(surah);
      final from = surah == start.$1 ? start.$2 : 1;
      final to = surah == end.$1 ? end.$2 - 1 : info.totalAyahs;
      if (to < from) continue;
      final absolute = _absolute((surah, from));
      if (absolute > endAbsolute) break;
      final quarter = _division(quarterStarts, absolute);
      result.add(
        MadaniPageInfo(
          pageNumber: _division(pageStarts, absolute),
          surahNumber: surah,
          surahArabicName: info.nameArabic,
          startAyah: from,
          endAyah: to,
          juzNumber: _division(juzStarts, absolute),
          hizbNumber: (quarter - 1) ~/ 4 + 1,
          rubNumber: quarter,
        ),
      );
    }
    return List.unmodifiable(result);
  }

  static List<MadaniPageInfo> getPageSegments(int page) =>
      _pageSegments.putIfAbsent(page, () => _segments(pageStarts, page));
  static List<MadaniPageInfo> getQuarterSegments(int quarter) =>
      _quarterSegments.putIfAbsent(
        quarter,
        () => _segments(quarterStarts, quarter),
      );

  // Get authentic verse text with complete Uthmanic dataset integration
  static String getAyahText(
    int surahNumber,
    int ayahNumber, [
    String surahName = '',
  ]) {
    final key = '${surahNumber}_$ayahNumber';
    if (_allVerses.containsKey(key)) {
      return _allVerses[key]!;
    }
    if (uthmanicVerses.containsKey(key)) {
      return uthmanicVerses[key]!;
    }
    return 'تعذر تحميل نص الآية؛ أعد تشغيل التطبيق.';
  }
}
