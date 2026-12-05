import 'quran_text_data.dart';
import '../../../domain/models/mutashabiha_item.dart';
import '../../../domain/models/user_profile.dart';
import '../../../domain/models/parental_reward.dart';

class SeedQuarterData {
  final int quarterIndex; // 1 to 240
  final int juzNumber; // 1 to 30
  final int hizbNumber; // 1 to 60
  final int quarterOfHizb; // 1 to 4
  final int surahNumber;
  final String surahArabicName;
  final int fromAyah;
  final int toAyah;
  final int pageNumber;
  final String firstWords;

  const SeedQuarterData({
    required this.quarterIndex,
    required this.juzNumber,
    required this.hizbNumber,
    required this.quarterOfHizb,
    required this.surahNumber,
    required this.surahArabicName,
    required this.fromAyah,
    required this.toAyah,
    required this.pageNumber,
    required this.firstWords,
  });
}

class AppSeedData {
  // Initial Profiles for Dual-UI demonstration
  static final List<UserProfile> initialProfiles = [
    UserProfile(
      userId: 'usr-adult-001',
      name: 'عبد الرحمن الصالح',
      age: 28,
      gender: 'male',
      avatarId: 'adult_avatar_1',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
    ),
    UserProfile(
      userId: 'usr-kid-001',
      name: 'سالم الشجاع',
      age: 9, // Trigger Kids Mode (< 15)
      gender: 'male',
      avatarId: 'kid_salem',
      isActive: false,
      createdAt: DateTime.now().subtract(const Duration(days: 15)),
    ),
    UserProfile(
      userId: 'usr-kid-002',
      name: 'سارة الزكية',
      age: 11, // Trigger Kids Mode (< 15)
      gender: 'female',
      avatarId: 'kid_sarah',
      isActive: false,
      createdAt: DateTime.now().subtract(const Duration(days: 10)),
    ),
  ];

  // Initial Parental Rewards aligned with Kids Juz Amma plan (8 quarters max)
  static final List<ParentalReward> initialRewards = [
    ParentalReward(
      rewardId: 'rew-001',
      userId: 'usr-kid-001',
      title: 'مجموعة تركيب روبوت أو ليغو',
      description: 'مكافأة إتقان حفظ أول ربع مع الالتزام بالتتابع ٣ أيام',
      targetQuarterMilestone: 1,
      targetStreakMilestone: 3,
      isUnlocked: false,
      isClaimed: false,
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
    ),
    ParentalReward(
      rewardId: 'rew-002',
      userId: 'usr-kid-001',
      title: 'رحلة عائلية إلى مدينة الملاهي الترفيهية',
      description: 'عند إتمام حفظ نصف جزء عم (٤ أرباع متقنة) وتتابع ٧ أيام',
      targetQuarterMilestone: 4,
      targetStreakMilestone: 7,
      isUnlocked: false,
      isClaimed: false,
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
    ),
    ParentalReward(
      rewardId: 'rew-003',
      userId: 'usr-kid-001',
      title: 'دراجة هوائية رياضية جديدة + حفل تكريم',
      description: 'مكافأة إتمام حفظ جزء عم كاملاً (٨ أرباع) مع تتابع ١٤ يوماً',
      targetQuarterMilestone: 8,
      targetStreakMilestone: 14,
      isUnlocked: false,
      isClaimed: false,
      createdAt: DateTime.now().subtract(const Duration(days: 14)),
    ),
  ];

  // Comprehensive Mutashabihat relations with Mnemonic anchors (قاعدة الضبط والربط)
  static const List<MutashabihaItem> mutashabihatCatalog = [
    MutashabihaItem(
      id: 1,
      surah1: 2,
      surah1Name: 'البقرة',
      ayah1: 48,
      text1:
          'وَاتَّقُوا يَوْمًا لَّا تَجْزِي نَفْسٌ عَن نَّفْسٍ شَيْئًا وَلَا يُقْبَلُ مِنْهَا شَفَاعَةٌ وَلَا يُؤْخَذُ مِنْهَا عَدْلٌ وَلَا هُمْ يُنصَرُونَ',
      surah2: 2,
      surah2Name: 'البقرة',
      ayah2: 123,
      text2:
          'وَاتَّقُوا يَوْمًا لَّا تَجْزِي نَفْسٌ عَن نَّفْسٍ شَيْئًا وَلَا يُقْبَلُ مِنْهَا عَدْلٌ وَلَا تَنفَعُهَا شَفَاعَةٌ وَلَا هُمْ يُنصَرُونَ',
      ruleMnemonic:
          'قاعدة الترتيب الهجائي والأسبقية: في الموضع الأول (٤٨) قُدِّمت الشفاعة لأن الشين تسبق العين في الذكر، وتأخرت في الموضع الثاني (١٢٣)؛ ومع الشفاعة في الأول: (يُقْبَلُ) بالتذكير، وفي الثاني: (تَنفَعُهَا) بالتأنيث.',
      differenceHighlight:
          'الموضع الأول: (وَلَا يُقْبَلُ مِنْهَا شَفَاعَةٌ وَلَا يُؤْخَذُ مِنْهَا عَدْلٌ) ⟷ الموضع الثاني: (وَلَا يُقْبَلُ مِنْهَا عَدْلٌ وَلَا تَنفَعُهَا شَفَاعَةٌ)',
      category: 'تقديم وتأخير وإبدال فعل',
    ),
    MutashabihaItem(
      id: 2,
      surah1: 2,
      surah1Name: 'البقرة',
      ayah1: 61,
      text1:
          'ذَٰلِكَ بِأَنَّهُمْ كَانُوا يَكْفُرُونَ بِآيَاتِ اللَّهِ وَيَقْتُلُونَ النَّبِيِّينَ بِغَيْرِ الْحَقِّ',
      surah2: 3,
      surah2Name: 'آل عمران',
      ayah2: 112,
      text2:
          'ذَٰلِكَ بِأَنَّهُمْ كَانُوا يَكْفُرُونَ بِآيَاتِ اللَّهِ وَيَقْتُلُونَ الْأَنبِيَاءَ بِغَيْرِ حَقٍّ',
      ruleMnemonic:
          'قاعدة توافق الحروف: (الأنبياء) و (بغير حق) في آل عمران بدأت بهمزة في الأنبياء وتنكير حق، بينما في البقرة جمع مذكر سالم (النبيين) وتعريف (الحق). اضبطها بعبارة: "أنبياء آل عمران بغير حق".',
      differenceHighlight:
          'البقرة: (النَّبِيِّينَ بِغَيْرِ الْحَقِّ) ⟷ آل عمران: (الْأَنبِيَاءَ بِغَيْرِ حَقٍّ)',
      category: 'جمع وإفراد وتعريف',
    ),
    MutashabihaItem(
      id: 3,
      surah1: 2,
      surah1Name: 'البقرة',
      ayah1: 126,
      text1:
          'وَإِذْ قَالَ إِبْرَاهِيمُ رَبِّ اجْعَلْ هَٰذَا بَلَدًا آمِنًا وَارْزُقْ أَهْلَهُ مِنَ الثَّمَرَاتِ',
      surah2: 14,
      surah2Name: 'إبراهيم',
      ayah2: 35,
      text2:
          'وَإِذْ قَالَ إِبْرَاهِيمُ رَبِّ اجْعَلْ هَٰذَا الْبَلَدَ آمِنًا وَاجْنُبْنِي وَبَنِيَّ أَن نَّعْبُدَ الْأَصْنَامَ',
      ruleMnemonic:
          'قاعدة السياق الزمني: في سورة البقرة كان دعاء إبراهيم عند بناء البيت الحرام قبل أن تكون مكة بلداً مأهولاً فجاءت نكرة (بَلَدًا آمِنًا)، وفي سورة إبراهيم كان الدعاء بعدما سكنت وصارت بلداً معروفاً فجاءت معرفة (الْبَلَدَ آمِنًا).',
      differenceHighlight:
          'البقرة: (بَلَدًا آمِنًا) [تنكير] ⟷ إبراهيم: (هَٰذَا الْبَلَدَ آمِنًا) [تعريف]',
      category: 'التعريف والتنكير',
    ),
    MutashabihaItem(
      id: 4,
      surah1: 4,
      surah1Name: 'النساء',
      ayah1: 135,
      text1:
          'يَا أَيُّهَا الَّذِينَ آمَنُوا كُونُوا قَوَّامِينَ بِالْقِسْطِ شُهَدَاءَ لِلَّهِ وَلَوْ عَلَىٰ أَنفُسِكُمْ',
      surah2: 5,
      surah2Name: 'المائدة',
      ayah2: 8,
      text2:
          'يَا أَيُّهَا الَّذِينَ آمَنُوا كُونُوا قَوَّامِينَ لِلَّهِ شُهَدَاءَ بِالْقِسْطِ وَلَا يَجْرِمَنَّكُمْ شَنَآنُ قَوْمٍ',
      ruleMnemonic:
          'قاعدة مقصد السورة: سورة النساء محورها القسط والعدل في المواريث واليتامى والنساء فبُدئ بـ (بِالْقِسْطِ شُهَدَاءَ لِلَّهِ)، أما سورة المائدة فسورة العهود والوفاء مع الله فبُدئ بـ (لِلَّهِ شُهَدَاءَ بِالْقِسْطِ).',
      differenceHighlight:
          'النساء: (قَوَّامِينَ بِالْقِسْطِ شُهَدَاءَ لِلَّهِ) ⟷ المائدة: (قَوَّامِينَ لِلَّهِ شُهَدَاءَ بِالْقِسْطِ)',
      category: 'تقديم وتأخير مراعاة للمقصد',
    ),
    MutashabihaItem(
      id: 5,
      surah1: 6,
      surah1Name: 'الأنعام',
      ayah1: 151,
      text1:
          'وَلَا تَقْتُلُوا أَوْلَادَكُم مِّنْ إِمْلَاقٍ نَّحْنُ نَرْزُقُكُمْ وَإِيَّاهُمْ',
      surah2: 17,
      surah2Name: 'الإسراء',
      ayah2: 31,
      text2:
          'وَلَا تَقْتُلُوا أَوْلَادَكُمْ خَشْيَةَ إِمْلَاقٍ نَّحْنُ نَرْزُقُهُمْ وَإِيَّاكُمْ إِنَّ قَتْلَهُمْ كَانَ خِطْئًا كَبِيرًا',
      ruleMnemonic:
          'قاعدة علة النهي: في الأنعام الفقر حاصل وموجود (مِّنْ إِمْلَاقٍ) فرُزق المخاطبون أولاً (نَّرْزُقُكُمْ وَإِيَّاهُمْ)، وفي الإسراء الفقر متوقع في المستقبل بدافع الخوف (خَشْيَةَ إِمْلَاقٍ) فرُزق الأبناء أولاً (نَّرْزُقُهُمْ وَإِيَّاكُمْ).',
      differenceHighlight:
          'الأنعام: (مِّنْ إِمْلَاقٍ نَّحْنُ نَرْزُقُكُمْ وَإِيَّاهُمْ) ⟷ الإسراء: (خَشْيَةَ إِمْلَاقٍ نَّحْنُ نَرْزُقُهُمْ وَإِيَّاكُمْ)',
      category: 'تقديم الضمير بحسب الحال',
    ),
    MutashabihaItem(
      id: 6,
      surah1: 3,
      surah1Name: 'آل عمران',
      ayah1: 133,
      text1:
          'وَسَارِعُوا إِلَىٰ مَغْفِرَةٍ مِّن رَّبِّكُمْ وَجَنَّةٍ عَرْضُهَا السَّمَاوَاتُ وَالْأَرْضُ أُعِدَّتْ لِلْمُتَّقِينَ',
      surah2: 57,
      surah2Name: 'الحديد',
      ayah2: 21,
      text2:
          'سَابِقُوا إِلَىٰ مَغْفِرَةٍ مِّن رَّبِّكُمْ وَجَنَّةٍ عَرْضُهَا كَعَرْضِ السَّمَاءِ وَالْأَرْضِ أُعِدَّتْ لِلَّذِينَ آمَنُوا بِاللَّهِ وَرُسُلِهِ',
      ruleMnemonic:
          'قاعدة الزيادة في الموضع الأطول: في آل عمران (وَسَارِعُوا) بالواو وبدون كاف التشبيه (عَرْضُهَا السَّمَاوَاتُ)، وفي الحديد بدون واو ومع كاف التشبيه (سَابِقُوا .. كَعَرْضِ السَّمَاءِ).',
      differenceHighlight:
          'آل عمران: (وَسَارِعُوا .. عَرْضُهَا السَّمَاوَاتُ) ⟷ الحديد: (سَابِقُوا .. كَعَرْضِ السَّمَاءِ)',
      category: 'زيادة حرف وتشبيه',
    ),
  ];

  // Pre-seeded Quarter Data for Juz 1 & 2 as high-fidelity foundation,
  // supplemented by an algorithmic generator for all 240 quarters.
  static List<SeedQuarterData> generateAll240Quarters() {
    return List.generate(240, (index) {
      final quarter = index + 1;
      final part = QuranTextData.getQuarterSegments(quarter).first;
      return SeedQuarterData(
        quarterIndex: quarter,
        juzNumber: part.juzNumber,
        hizbNumber: part.hizbNumber,
        quarterOfHizb: index % 4 + 1,
        surahNumber: part.surahNumber,
        surahArabicName: part.surahArabicName,
        fromAyah: part.startAyah,
        toAyah: part.endAyah,
        pageNumber: part.pageNumber,
        firstWords: 'بداية الربع $quarter',
      );
    });
  }
}
