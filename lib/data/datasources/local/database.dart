import 'dart:async';

import 'package:drift/drift.dart';
import 'package:rxdart/rxdart.dart';

import '../../../domain/models/daily_task.dart';
import '../../../domain/models/memorization_plan.dart';
import '../../../domain/models/mutashabiha_item.dart';
import '../../../domain/models/parental_reward.dart';
import '../../../domain/models/user_profile.dart';
import 'seed_data.dart';
import 'persistent_store.dart';
import '../../../core/constants/app_constants.dart';
import 'quran_text_data.dart';
import '../../../core/utils/quran_progress.dart';
import '../../../core/utils/compensation_calculator.dart';

// DRIFT TABLE DEFINITIONS

@DataClassName('ProfileEntry')
class UserProfilesTable extends Table {
  TextColumn get userId => text()();
  TextColumn get name => text()();
  IntColumn get age => integer()();
  TextColumn get gender => text()();
  TextColumn get avatarId => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {userId};
}

@DataClassName('PlanEntry')
class MemorizationPlansTable extends Table {
  TextColumn get planId => text()();
  TextColumn get userId => text()();
  TextColumn get systemType => text()();
  TextColumn get name => text()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get targetEndDate => dateTime()();
  IntColumn get totalTasks => integer()();
  IntColumn get currentStreak => integer().withDefault(const Constant(0))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {planId};
}

@DataClassName('TaskEntry')
class DailyTasksTable extends Table {
  TextColumn get taskId => text()();
  TextColumn get planId => text()();
  TextColumn get userId => text()();
  IntColumn get dayNumber => integer()();
  DateTimeColumn get scheduledDate => dateTime()();
  IntColumn get surahNumber => integer()();
  TextColumn get surahArabicName => text()();
  IntColumn get fromAyah => integer()();
  IntColumn get toAyah => integer()();
  IntColumn get quarterIndex => integer().nullable()();
  IntColumn get pageNumber => integer().nullable()();
  TextColumn get portionTitle => text()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  BoolColumn get isFridayReview =>
      boolean().withDefault(const Constant(false))();
  TextColumn get compensationNote => text().nullable()();

  // 5 Prayers check-off flags
  BoolColumn get prayer1Done => boolean().withDefault(const Constant(false))();
  BoolColumn get prayer2Done => boolean().withDefault(const Constant(false))();
  BoolColumn get prayer3Done => boolean().withDefault(const Constant(false))();
  BoolColumn get prayer4Done => boolean().withDefault(const Constant(false))();
  BoolColumn get prayer5Done => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {taskId};
}

@DataClassName('MutashabihaEntry')
class MutashabihatTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get surah1 => integer()();
  TextColumn get surah1Name => text()();
  IntColumn get ayah1 => integer()();
  TextColumn get text1 => text()();
  IntColumn get surah2 => integer()();
  TextColumn get surah2Name => text()();
  IntColumn get ayah2 => integer()();
  TextColumn get text2 => text()();
  TextColumn get ruleMnemonic => text()();
  TextColumn get differenceHighlight => text()();
  TextColumn get category => text()();
}

@DataClassName('ParentalRewardEntry')
class ParentalRewardsTable extends Table {
  TextColumn get rewardId => text()();
  TextColumn get userId => text()();
  TextColumn get title => text()();
  TextColumn get description => text()();
  IntColumn get targetQuarterMilestone => integer()();
  IntColumn get targetStreakMilestone =>
      integer().withDefault(const Constant(0))();
  BoolColumn get isUnlocked => boolean().withDefault(const Constant(false))();
  BoolColumn get isClaimed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {rewardId};
}

@DataClassName('OfflineAudioCacheEntry')
class OfflineAudioCacheTable extends Table {
  TextColumn get cacheId => text()();
  TextColumn get reciterId => text()();
  IntColumn get surahNumber => integer()();
  IntColumn get ayahNumber => integer()();
  TextColumn get localFilePath => text()();
  IntColumn get fileSizeBytes => integer()();
  DateTimeColumn get downloadedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {cacheId};
}

/// Robust In-Memory and SQLite-backed Reactive Database Engine
/// Exposes reactive streams (BehaviorSubject), seed data population, and type-safe DAOs
class AppDatabase {
  static AppDatabase? _instance;
  static AppDatabase get instance => _instance ??= AppDatabase._internal();

  // In-Memory Reactive stores for fault-tolerant offline execution
  final BehaviorSubject<List<UserProfile>> _profilesSubject =
      BehaviorSubject<List<UserProfile>>();
  final BehaviorSubject<List<MemorizationPlan>> _plansSubject =
      BehaviorSubject<List<MemorizationPlan>>();
  final BehaviorSubject<List<DailyTask>> _tasksSubject =
      BehaviorSubject<List<DailyTask>>();
  final BehaviorSubject<List<MutashabihaItem>> _mutashabihatSubject =
      BehaviorSubject<List<MutashabihaItem>>();
  final BehaviorSubject<List<ParentalReward>> _rewardsSubject =
      BehaviorSubject<List<ParentalReward>>();

  PersistentStore? _store;
  final Map<String, Map<String, dynamic>> _gameProgress = {};
  Map<String, dynamic>? gameProgressFor(String userId) => _gameProgress[userId];
  void saveGameProgress(String userId, Map<String, dynamic> value) {
    final next = {
      ..._gameProgress,
      userId: {...value, 'userId': userId},
    };
    _store?.write('games', next.values.toList());
    _gameProgress
      ..clear()
      ..addAll(next);
  }

  /// In-memory construction is reserved for isolated tests.
  AppDatabase.inMemory() {
    _seedInitialData();
  }

  static AppDatabase open(String path) {
    final db = AppDatabase.inMemory();
    final store = PersistentStore(path);
    db._store = store;
    try {
      final profiles = store.read('profiles');
      final plans = store.read('plans');
      final tasks = store.read('tasks');
      final rewards = store.read('rewards');
      for (final game in store.read('games') ?? <Map<String, dynamic>>[]) {
        db._gameProgress[game['userId'] as String] = game;
      }
      if (profiles == null) {
        // A fresh installation starts with onboarding, not demonstration users.
        db._profilesSubject.add([]);
        db._plansSubject.add([]);
        db._tasksSubject.add([]);
        db._rewardsSubject.add([]);
      }
      if (profiles != null) {
        db._profilesSubject.add(profiles.map(UserProfile.fromJson).toList());
      }
      if (plans != null) {
        db._plansSubject.add(plans.map(MemorizationPlan.fromJson).toList());
      }
      if (tasks != null) {
        db._tasksSubject.add(tasks.map(DailyTask.fromJson).toList());
      }
      if (rewards != null) {
        db._rewardsSubject.add(rewards.map(ParentalReward.fromJson).toList());
      }
      store.transaction(() {
        store.write(
          'mutashabihat',
          db._mutashabihatSubject.value
              .map(
                (m) => <String, dynamic>{
                  'id': m.id,
                  'surah1': m.surah1,
                  'ayah1': m.ayah1,
                  'surah2': m.surah2,
                  'ayah2': m.ayah2,
                  'text1': m.text1,
                  'text2': m.text2,
                  'ruleMnemonic': m.ruleMnemonic,
                  'differenceHighlight': m.differenceHighlight,
                  'surah1Name': m.surah1Name,
                  'surah2Name': m.surah2Name,
                  'category': m.category,
                },
              )
              .toList(),
        );
        store.write('profiles', db.profiles.map((p) => p.toJson()).toList());
        store.write(
          'plans',
          db._plansSubject.value.map((p) => p.toJson()).toList(),
        );
        store.write('tasks', db.tasks.map((t) => t.toJson()).toList());
        store.write(
          'rewards',
          db._rewardsSubject.value.map((r) => r.toJson()).toList(),
        );
      });
      return db;
    } catch (_) {
      store.close();
      rethrow;
    }
  }

  static void usePersistentInstance(String path) {
    if (_instance != null) throw StateError('Database already initialized');
    _instance = AppDatabase.open(path);
  }

  void _publish<T>(
    String name,
    BehaviorSubject<List<T>> subject,
    List<T> values,
    Map<String, dynamic> Function(T) encode,
  ) {
    _store?.write(name, values.map(encode).toList());
    subject.add(List.unmodifiable(values));
  }

  Future<void> close() async {
    await Future.wait([
      _profilesSubject.close(),
      _plansSubject.close(),
      _tasksSubject.close(),
      _mutashabihatSubject.close(),
      _rewardsSubject.close(),
    ]);
    _store?.close();
  }

  AppDatabase._internal() {
    _seedInitialData();
  }

  void _seedInitialData() {
    // 1. Seed Initial Profiles (Adult and Kid)
    _profilesSubject.add(List.from(AppSeedData.initialProfiles));

    // 2. Seed Mutashabihat Catalog
    _mutashabihatSubject.add([
      ...AppSeedData.mutashabihatCatalog,
      ...QuranTextData.exactVerbalSimilarities(),
    ]);

    // 3. Seed Parental Rewards
    _rewardsSubject.add(List.from(AppSeedData.initialRewards));

    final now = DateTime.now();
    final startDate = DateTime(now.year, now.month, now.day);
    final adult = AppSeedData.initialProfiles.first;
    final kid = AppSeedData.initialProfiles[1];
    final adultTasks = buildQuarterTasks(
      adult.userId,
      'plan-adult-001',
      startDate,
    );
    final kidTasks = buildChildTasks(kid.userId, 'plan-kid-001', startDate);
    _plansSubject.add([
      MemorizationPlan(
        planId: 'plan-adult-001',
        userId: adult.userId,
        systemType: MemorizationSystemType.quarterSystem,
        name: 'ختمة الحفظ المتقن - نظام الأرباع',
        startDate: startDate,
        targetEndDate: adultTasks.last.scheduledDate,
        totalTasks: adultTasks.length,
      ),
      MemorizationPlan(
        planId: 'plan-kid-001',
        userId: kid.userId,
        systemType: MemorizationSystemType.ayahRangeSystem,
        name: 'رحلة حفظ السور القصيرة',
        startDate: startDate,
        targetEndDate: kidTasks.last.scheduledDate,
        totalTasks: kidTasks.length,
      ),
    ]);
    _tasksSubject.add([...adultTasks, ...kidTasks]);
  }

  /// Quarters spanning several surahs are separate checkable portions on the
  /// same day. Only the final segment earns a quarter to avoid double counting.
  static List<DailyTask> buildQuarterTasks(
    String userId,
    String planId,
    DateTime start,
  ) {
    final tasks = <DailyTask>[];
    var date = DateTime(start.year, start.month, start.day);
    var day = 1;
    for (var quarter = 1; quarter <= 240; quarter++) {
      if (date.weekday == DateTime.friday) {
        final previous = tasks.isEmpty ? null : tasks.last;
        tasks.add(
          DailyTask(
            taskId: '$planId-review-$day',
            planId: planId,
            userId: userId,
            dayNumber: day,
            scheduledDate: date,
            surahNumber: previous?.surahNumber ?? 1,
            surahArabicName: previous?.surahArabicName ?? 'الفاتحة',
            fromAyah: previous?.fromAyah ?? 1,
            toAyah: previous?.toAyah ?? 7,
            portionTitle: 'مراجعة آخر مقدار محفوظ',
            isFridayReview: true,
          ),
        );
        date = DateTime(date.year, date.month, date.day + 1);
        day++;
      }
      final segments = QuranTextData.getQuarterSegments(quarter);
      for (var i = 0; i < segments.length; i++) {
        final part = segments[i];
        tasks.add(
          DailyTask(
            taskId: '$planId-q$quarter-$i',
            planId: planId,
            userId: userId,
            dayNumber: day,
            scheduledDate: date,
            surahNumber: part.surahNumber,
            surahArabicName: part.surahArabicName,
            fromAyah: part.startAyah,
            toAyah: part.endAyah,
            quarterIndex: i == segments.length - 1 ? quarter : null,
            pageNumber: part.pageNumber,
            portionTitle:
                'الربع $quarter - ${part.surahArabicName} (${i + 1}/${segments.length})',
          ),
        );
      }
      date = DateTime(date.year, date.month, date.day + 1);
      day++;
    }
    return tasks;
  }

  static List<DailyTask> buildChildTasks(
    String userId,
    String planId,
    DateTime start,
  ) {
    return List.generate(37, (i) {
      final surah = AppConstants.getSurah(114 - i);
      return DailyTask(
        taskId: '$planId-$i',
        planId: planId,
        userId: userId,
        dayNumber: i + 1,
        scheduledDate: DateTime(start.year, start.month, start.day + i),
        surahNumber: surah.number,
        surahArabicName: surah.nameArabic,
        fromAyah: 1,
        toAyah: surah.totalAyahs,
        pageNumber: surah.startPage,
        portionTitle: 'حفظ سورة ${surah.nameArabic}',
      );
    });
  }

  // --- Profile DAO Stream & Operations ---
  Stream<List<UserProfile>> watchProfiles() => _profilesSubject.stream;
  List<UserProfile> get profiles => List.unmodifiable(_profilesSubject.value);

  Stream<UserProfile?> watchActiveProfile() {
    return _profilesSubject.stream.map((list) {
      return list.cast<UserProfile?>().firstWhere(
        (p) => p?.isActive == true,
        orElse: () => list.isNotEmpty ? list.first : null,
      );
    });
  }

  Future<void> switchActiveProfile(String userId) async {
    if (!profiles.any((p) => p.userId == userId)) {
      throw ArgumentError('Unknown profile');
    }
    final list = _profilesSubject.value.map((p) {
      return p.copyWith(isActive: p.userId == userId);
    }).toList();
    _publish('profiles', _profilesSubject, list, (value) => value.toJson());
  }

  Future<void> upsertProfile(UserProfile profile) async {
    if (profile.name.trim().isEmpty || profile.age < 1 || profile.age > 120) {
      throw ArgumentError('Invalid profile name or age');
    }
    final isNew = !profiles.any((p) => p.userId == profile.userId);
    final list = _profilesSubject.value
        .map((p) => profile.isActive ? p.copyWith(isActive: false) : p)
        .toList();
    final idx = list.indexWhere((p) => p.userId == profile.userId);
    if (idx >= 0) {
      list[idx] = profile;
    } else {
      list.add(profile);
    }
    if (isNew) {
      final planId = 'plan-${profile.userId}';
      final start = DateTime.now();
      final newTasks = profile.isChild
          ? buildChildTasks(profile.userId, planId, start)
          : buildQuarterTasks(profile.userId, planId, start);
      final plans = [
        ..._plansSubject.value,
        MemorizationPlan(
          planId: planId,
          userId: profile.userId,
          systemType: profile.isChild
              ? MemorizationSystemType.ayahRangeSystem
              : MemorizationSystemType.quarterSystem,
          name: profile.isChild
              ? 'رحلة حفظ السور القصيرة'
              : 'ختمة الحفظ المتقن',
          startDate: newTasks.first.scheduledDate,
          targetEndDate: newTasks.last.scheduledDate,
          totalTasks: newTasks.length,
        ),
      ];
      final tasks = [...this.tasks, ...newTasks];
      final rewards = [
        ..._rewardsSubject.value,
        if (profile.isChild)
          ...AppSeedData.initialRewards.map(
            (reward) => reward.copyWith(
              rewardId: '${profile.userId}-${reward.rewardId}',
              userId: profile.userId,
              isUnlocked: false,
              isClaimed: false,
              createdAt: start,
            ),
          ),
      ];
      _store?.transaction(() {
        _store!.write('profiles', list.map((p) => p.toJson()).toList());
        _store!.write('plans', plans.map((p) => p.toJson()).toList());
        _store!.write('tasks', tasks.map((t) => t.toJson()).toList());
        _store!.write('rewards', rewards.map((r) => r.toJson()).toList());
      });
      _plansSubject.add(List.unmodifiable(plans));
      _tasksSubject.add(List.unmodifiable(tasks));
      _rewardsSubject.add(List.unmodifiable(rewards));
      _profilesSubject.add(List.unmodifiable(list));
    } else {
      _publish('profiles', _profilesSubject, list, (value) => value.toJson());
    }
  }

  Future<void> deleteProfile(String userId) async {
    final previous = _profilesSubject.value;
    final deleting = previous.where((profile) => profile.userId == userId);
    if (deleting.isEmpty) return;
    var remaining = previous
        .where((profile) => profile.userId != userId)
        .toList();
    if (deleting.single.isActive && remaining.isNotEmpty) {
      final next =
          remaining.where((profile) => profile.isChild).firstOrNull ??
          remaining.first;
      remaining = [
        for (final profile in remaining)
          profile.copyWith(isActive: profile.userId == next.userId),
      ];
    }
    final plans = _plansSubject.value.where((p) => p.userId != userId).toList();
    final tasks = _tasksSubject.value.where((t) => t.userId != userId).toList();
    final rewards = _rewardsSubject.value
        .where((r) => r.userId != userId)
        .toList();
    final games = Map.of(_gameProgress)..remove(userId);
    _store?.transaction(() {
      _store!.write('profiles', remaining.map((p) => p.toJson()).toList());
      _store!.write('plans', plans.map((p) => p.toJson()).toList());
      _store!.write('tasks', tasks.map((t) => t.toJson()).toList());
      _store!.write('rewards', rewards.map((r) => r.toJson()).toList());
      _store!.write('games', games.values.toList());
    });
    _gameProgress.remove(userId);
    _plansSubject.add(List.unmodifiable(plans));
    _tasksSubject.add(List.unmodifiable(tasks));
    _rewardsSubject.add(List.unmodifiable(rewards));
    _profilesSubject.add(List.unmodifiable(remaining));
  }

  // --- Plan DAO Stream & Operations ---
  Stream<List<MemorizationPlan>> watchPlansForUser(String userId) {
    return _plansSubject.stream.map(
      (plans) => plans.where((p) => p.userId == userId).toList(),
    );
  }

  Future<void> savePlan(MemorizationPlan plan) async {
    final list = List<MemorizationPlan>.from(_plansSubject.value);
    final idx = list.indexWhere((p) => p.planId == plan.planId);
    if (idx >= 0) {
      list[idx] = plan;
    } else {
      list.add(plan);
    }
    _publish('plans', _plansSubject, list, (value) => value.toJson());
  }

  // --- Task DAO Stream & Operations ---
  Stream<List<DailyTask>> watchTasksForPlan(String planId) {
    return _tasksSubject.stream.map(
      (tasks) => tasks.where((t) => t.planId == planId).toList(),
    );
  }

  Stream<List<DailyTask>> watchTasksForUser(String userId) {
    return _tasksSubject.stream.map(
      (tasks) => tasks.where((t) => t.userId == userId).toList(),
    );
  }

  List<DailyTask> get tasks =>
      _tasksSubject.hasValue ? List.unmodifiable(_tasksSubject.value) : [];

  Future<void> updateTask(DailyTask task) async {
    final list = List<DailyTask>.from(_tasksSubject.value);
    final idx = list.indexWhere((t) => t.taskId == task.taskId);
    if (idx >= 0) {
      list[idx] = task;
      _publish('tasks', _tasksSubject, list, (value) => value.toJson());
    }
  }

  Future<void> updateTasksBatch(List<DailyTask> updated) async {
    final list = List<DailyTask>.from(_tasksSubject.value);
    for (final task in updated) {
      final idx = list.indexWhere((t) => t.taskId == task.taskId);
      if (idx >= 0) {
        list[idx] = task;
      } else {
        list.add(task);
      }
    }
    _publish('tasks', _tasksSubject, list, (value) => value.toJson());
  }

  // --- Mutashabihat DAO ---
  Stream<List<MutashabihaItem>> watchMutashabihat() =>
      _mutashabihatSubject.stream;

  List<MutashabihaItem> getMutashabihatForAyahRange(
    int surah,
    int fromAyah,
    int toAyah,
  ) {
    return _mutashabihatSubject.value
        .where((m) => m.isInRange(surah, fromAyah, toAyah))
        .toList();
  }

  // --- Parental Rewards DAO ---
  Stream<List<ParentalReward>> watchRewardsForUser(String userId) {
    return _rewardsSubject.stream.map(
      (rewards) => rewards.where((r) => r.userId == userId).toList(),
    );
  }

  Future<void> upsertReward(ParentalReward reward) async {
    final list = List<ParentalReward>.from(_rewardsSubject.value);
    final idx = list.indexWhere((r) => r.rewardId == reward.rewardId);
    if (idx >= 0) {
      list[idx] = reward;
    } else {
      list.add(reward);
    }
    _publish('rewards', _rewardsSubject, list, (value) => value.toJson());
  }

  Future<void> claimReward(String rewardId) async {
    final list = List<ParentalReward>.from(_rewardsSubject.value);
    final idx = list.indexWhere((r) => r.rewardId == rewardId);
    if (idx >= 0) {
      final reward = list[idx];
      final userTasks = tasks.where((t) => t.userId == reward.userId).toList();
      final progress = AnalyticsSummary.calculate(
        allTasks: userTasks,
        isCompleted: (t) => (t as DailyTask).isCompleted,
        getScheduledDate: (t) => (t as DailyTask).scheduledDate,
        getQuarterCount: (_) => 0,
      );
      if (countMemorizedQuarters(userTasks) < reward.targetQuarterMilestone ||
          progress.activeStreakDays < reward.targetStreakMilestone) {
        throw StateError('Reward milestone has not been reached');
      }
      if (reward.isClaimed) throw StateError('Reward already claimed');
      list[idx] = list[idx].copyWith(isUnlocked: true, isClaimed: true);
      _publish('rewards', _rewardsSubject, list, (value) => value.toJson());
    }
  }
}
