import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'database.dart';

/// One unlockable element of the child's garden.
class GardenItem {
  final String id;
  final String name;
  final int starCost;

  /// Gifts are handed out when a surah is finished; the rest are bought with
  /// stars from the garden screen.
  final bool isGift;
  const GardenItem(
    this.id,
    this.name,
    this.starCost, {
    this.isGift = false,
  });
}

/// The garden catalogue: twelve elements, four of them surah gifts.
class KidsGardenCatalog {
  static const List<GardenItem> items = <GardenItem>[
    GardenItem('swing', 'المرجيحة', 0, isGift: true),
    GardenItem('bench', 'مقعد الراحة', 0, isGift: true),
    GardenItem('pot', 'حوض الورد', 0, isGift: true),
    GardenItem('cat', 'قطة كيوت', 0, isGift: true),
    GardenItem('bird', 'عصفور ذكي', 15),
    GardenItem('butterfly', 'فراشة ملوّنة', 20),
    GardenItem('star', 'نجمة التفوق', 25),
    GardenItem('dragon', 'تنين شجاع', 30),
    GardenItem('crown', 'تاج الملك', 40),
    GardenItem('medal', 'ميدالية ذهبية', 50),
    GardenItem('slide', 'زحليقة قوس قزح', 60),
    GardenItem('light', 'طوق النور', 75),
  ];

  static GardenItem? byId(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  static GardenItem giftForSurah(int surah) {
    final gifts = items.where((i) => i.isGift).toList();
    return gifts[surah % gifts.length];
  }
}

/// The three journeys shipped in this version, in order.
class JourneyGate {
  final String id;
  final String name;
  final int juz;
  final int fromSurah;
  final int toSurah;
  const JourneyGate(this.id, this.name, this.juz, this.fromSurah, this.toSurah);
}

class KidsJourney {
  static const List<JourneyGate> gates = <JourneyGate>[
    JourneyGate('juz30', 'جزء عمّ', 30, 78, 114),
    JourneyGate('juz29', 'جزء تبارك', 29, 67, 77),
    JourneyGate('juz28', 'جزء قد سمع', 28, 58, 66),
  ];
}

/// One child of the family. Photos and recordings stay on the device.
class ChildProfile {
  final String id;
  final String name;
  final String avatar;
  final String? photoPath;
  const ChildProfile({
    required this.id,
    required this.name,
    this.avatar = 'boy',
    this.photoPath,
  });

  ChildProfile copyWith({String? name, String? avatar, String? photoPath}) =>
      ChildProfile(
        id: id,
        name: name ?? this.name,
        avatar: avatar ?? this.avatar,
        photoPath: photoPath ?? this.photoPath,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'avatar': avatar,
    if (photoPath != null) 'photoPath': photoPath,
  };

  static ChildProfile fromJson(Map<String, dynamic> json) => ChildProfile(
    id: json['id'] as String,
    name: (json['name'] as String?) ?? 'بطل',
    avatar: (json['avatar'] as String?) ?? 'boy',
    photoPath: json['photoPath'] as String?,
  );
}

/// What the child has done in one surah.
class SurahProgress {
  final Set<int> listened;
  final Set<int> memorized;
  final int stars;
  final int points;
  final int updatedAt;
  const SurahProgress({
    this.listened = const <int>{},
    this.memorized = const <int>{},
    this.stars = 0,
    this.points = 0,
    this.updatedAt = 0,
  });

  bool get isComplete =>
      listened.isNotEmpty && memorized.isNotEmpty && stars > 0;

  SurahProgress copyWith({
    Set<int>? listened,
    Set<int>? memorized,
    int? stars,
    int? points,
    int? updatedAt,
  }) => SurahProgress(
    listened: listened ?? this.listened,
    memorized: memorized ?? this.memorized,
    stars: stars ?? this.stars,
    points: points ?? this.points,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'listened': listened.toList()..sort(),
    'memorized': memorized.toList()..sort(),
    'stars': stars,
    'points': points,
    'updatedAt': updatedAt,
  };

  static SurahProgress fromJson(Map<String, dynamic> json) => SurahProgress(
    listened: ((json['listened'] as List?) ?? const <dynamic>[])
        .map((e) => (e as num).toInt())
        .toSet(),
    memorized: ((json['memorized'] as List?) ?? const <dynamic>[])
        .map((e) => (e as num).toInt())
        .toSet(),
    stars: ((json['stars'] as num?) ?? 0).toInt(),
    points: ((json['points'] as num?) ?? 0).toInt(),
    updatedAt: ((json['updatedAt'] as num?) ?? 0).toInt(),
  );
}

/// A word the child saved from a surah.
class SavedWord {
  final int surah;
  final int ayah;
  final String word;
  final String meaning;
  final int addedAt;
  const SavedWord({
    required this.surah,
    required this.ayah,
    required this.word,
    required this.meaning,
    required this.addedAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'surah': surah,
    'ayah': ayah,
    'word': word,
    'meaning': meaning,
    'addedAt': addedAt,
  };

  static SavedWord fromJson(Map<String, dynamic> json) => SavedWord(
    surah: ((json['surah'] as num?) ?? 0).toInt(),
    ayah: ((json['ayah'] as num?) ?? 0).toInt(),
    word: (json['word'] as String?) ?? '',
    meaning: (json['meaning'] as String?) ?? '',
    addedAt: ((json['addedAt'] as num?) ?? 0).toInt(),
  );
}

/// The whole kids garden, exactly what gets exported and imported.
class KidsGardenData {
  final List<ChildProfile> children;
  final String? activeChildId;
  final Map<int, SurahProgress> progress;
  final Map<String, int> unlockedItems;
  final List<SavedWord> words;

  /// Points earned per day, keyed `yyyy-mm-dd`, for the streak and the week.
  final Map<String, int> activity;
  const KidsGardenData({
    this.children = const <ChildProfile>[],
    this.activeChildId,
    this.progress = const <int, SurahProgress>{},
    this.unlockedItems = const <String, int>{},
    this.words = const <SavedWord>[],
    this.activity = const <String, int>{},
  });

  bool get isEmpty => children.isEmpty;

  ChildProfile? get activeChild {
    for (final child in children) {
      if (child.id == activeChildId) return child;
    }
    return children.isEmpty ? null : children.first;
  }

  int get totalStars {
    var total = 0;
    for (final entry in progress.values) {
      total += entry.stars;
    }
    return total;
  }

  int get totalPoints {
    var total = 0;
    for (final entry in progress.values) {
      total += entry.points;
    }
    return total;
  }

  /// Stars not spent on garden items yet.
  int get availableStars {
    var spent = 0;
    for (final id in unlockedItems.keys) {
      final item = KidsGardenCatalog.byId(id);
      if (item != null) spent += item.starCost;
    }
    return totalStars - spent;
  }

  int get streakDays {
    if (activity.isEmpty) return 0;
    final days = activity.keys.toList()..sort();
    var streak = 0;
    var cursor = _today();
    while (activity.containsKey(cursor)) {
      streak += 1;
      cursor = _shift(cursor, -1);
    }
    if (streak == 0) {
      // Yesterday still counts: today's session may not have started yet.
      cursor = _shift(_today(), -1);
      while (activity.containsKey(cursor)) {
        streak += 1;
        cursor = _shift(cursor, -1);
      }
    }
    if (streak == 0 && days.isNotEmpty) return 1;
    return streak;
  }

  int get weekStars {
    var total = 0;
    var cursor = _today();
    for (var i = 0; i < 7; i++) {
      total += activity[cursor] ?? 0;
      cursor = _shift(cursor, -1);
    }
    return total;
  }

  KidsGardenData copyWith({
    List<ChildProfile>? children,
    String? activeChildId,
    Map<int, SurahProgress>? progress,
    Map<String, int>? unlockedItems,
    List<SavedWord>? words,
    Map<String, int>? activity,
  }) => KidsGardenData(
    children: children ?? this.children,
    activeChildId: activeChildId ?? this.activeChildId,
    progress: progress ?? this.progress,
    unlockedItems: unlockedItems ?? this.unlockedItems,
    words: words ?? this.words,
    activity: activity ?? this.activity,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': 1,
    'children': children.map((c) => c.toJson()).toList(),
    'activeChildId': activeChildId,
    'progress': progress.map(
      (key, value) => MapEntry<String, dynamic>('$key', value.toJson()),
    ),
    'unlockedItems': unlockedItems,
    'words': words.map((w) => w.toJson()).toList(),
    'activity': activity,
  };

  static KidsGardenData fromJson(Map<String, dynamic> json) {
    final rawProgress =
        (json['progress'] as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};
    return KidsGardenData(
      children: ((json['children'] as List?) ?? const <dynamic>[])
          .map((e) => ChildProfile.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      activeChildId: json['activeChildId'] as String?,
      progress: rawProgress.map(
        (key, value) => MapEntry<int, SurahProgress>(
          int.tryParse(key) ?? 0,
          SurahProgress.fromJson(Map<String, dynamic>.from(value as Map)),
        ),
      ),
      unlockedItems:
          ((json['unlockedItems'] as Map?)?.cast<String, dynamic>() ??
                  <String, dynamic>{})
              .map((key, value) => MapEntry<String, int>(key, (value as num).toInt())),
      words: ((json['words'] as List?) ?? const <dynamic>[])
          .map((e) => SavedWord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      activity:
          ((json['activity'] as Map?)?.cast<String, dynamic>() ??
                  <String, dynamic>{})
              .map((key, value) => MapEntry<String, int>(key, (value as num).toInt())),
    );
  }
}

String _today() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}

String _shift(String day, int delta) {
  final parsed = DateTime.tryParse(day);
  if (parsed == null) return day;
  final moved = parsed.add(Duration(days: delta));
  return '${moved.year.toString().padLeft(4, '0')}-'
      '${moved.month.toString().padLeft(2, '0')}-'
      '${moved.day.toString().padLeft(2, '0')}';
}

/// Reads and writes the kids garden: the app database for everyday use, plus
/// a plain JSON file in the app folder for backup and transfer between phones.
class KidsGardenRepository {
  final AppDatabase database;
  KidsGardenRepository({AppDatabase? database})
    : database = database ?? AppDatabase.instance;

  static const String backupFileName = 'waha-kids-backup.json';

  KidsGardenData load(String profileId) {
    final stored = database.gameProgressFor(profileId);
    if (stored == null || stored.isEmpty) return const KidsGardenData();
    final raw = Map<String, dynamic>.from(stored);
    raw.remove('userId');
    if (raw.isEmpty) return const KidsGardenData();
    try {
      return KidsGardenData.fromJson(raw);
    } catch (_) {
      return const KidsGardenData();
    }
  }

  void save(String profileId, KidsGardenData data) {
    database.saveGameProgress(profileId, data.toJson());
  }

  /// Writes the garden to `Documents/waha-kids-backup.json`.
  Future<File> exportBackup(KidsGardenData data) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$backupFileName');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(data.toJson()),
    );
    return file;
  }

  /// Reads a backup file the parent picked. Throws [FormatException] when the
  /// file is not a garden backup.
  Future<KidsGardenData> importBackup(File file) async {
    final text = await file.readAsString();
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw const FormatException('ليس ملف نسخة احتياطية');
    }
    final map = Map<String, dynamic>.from(decoded);
    if (!map.containsKey('children')) {
      throw const FormatException('ليس ملف نسخة احتياطية');
    }
    return KidsGardenData.fromJson(map);
  }
}
