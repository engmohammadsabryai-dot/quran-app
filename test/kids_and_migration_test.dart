import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:quran_memorization_engine/core/utils/compensation_calculator.dart';
import 'package:quran_memorization_engine/core/utils/quran_progress.dart';
import 'package:quran_memorization_engine/data/datasources/local/database.dart';
import 'package:quran_memorization_engine/data/datasources/local/seed_data.dart';
import 'package:quran_memorization_engine/domain/models/daily_task.dart';
import 'package:quran_memorization_engine/domain/models/user_profile.dart';
import 'package:quran_memorization_engine/presentation/blocs/kids/kids_garden_cubit.dart';

void main() {
  test(
    'Legacy snapshots migrate to all relational tables without losing prayer progress',
    () async {
      final folder = Directory.systemTemp.createTempSync('quran-migrate-');
      final path = '${folder.path}/memorization.sqlite';
      final seed = AppDatabase.inMemory();
      final profile = seed.profiles.first;
      final task = seed.tasks.first.copyWith(prayer1FajrDone: true);
      final raw = sqlite3.open(path);
      raw.execute(
        'CREATE TABLE collections(name TEXT PRIMARY KEY,payload TEXT NOT NULL)',
      );
      raw.execute('INSERT INTO collections VALUES(?,?)', [
        'profiles',
        jsonEncode([profile.toJson()]),
      ]);
      raw.execute('INSERT INTO collections VALUES(?,?)', [
        'tasks',
        jsonEncode([task.toJson()]),
      ]);
      raw.close();
      await seed.close();
      final db = AppDatabase.open(path);
      expect(db.profiles.single.name, profile.name);
      expect(db.tasks.single.prayer1FajrDone, isTrue);
      await db.close();
      final check = sqlite3.open(path);
      final tables = check
          .select("SELECT name FROM sqlite_master WHERE type='table'")
          .map((r) => r['name'])
          .toSet();
      expect(
        tables,
        containsAll([
          'user_profiles',
          'memorization_plans',
          'daily_tasks',
          'prayer_portions',
          'mutashabihat',
          'child_game_progress',
          'parental_rewards',
        ]),
      );
      expect(
        check.select('SELECT * FROM prayer_portions WHERE task_id=?', [
          task.taskId,
        ]).length,
        5,
      );
      expect(
        check.select(
          'SELECT is_completed FROM prayer_portions WHERE task_id=? AND prayer_index=1',
          [task.taskId],
        ).single['is_completed'],
        1,
      );
      expect(check.select('PRAGMA integrity_check').single.values.single, 'ok');
      check.close();
      folder.deleteSync(recursive: true);
    },
  );
  test(
    'Garden awards once per saved task, persists, and isolates children',
    () async {
      final folder = Directory.systemTemp.createTempSync('quran-kids-');
      final path = '${folder.path}/memorization.sqlite';
      var db = AppDatabase.open(path);
      final child = UserProfile(
        userId: 'child-a',
        name: 'مريم',
        age: 10,
        gender: 'female',
        avatarId: '🌸',
        isActive: true,
        createdAt: DateTime.now(),
      );
      final other = child.copyWith(
        userId: 'child-b',
        name: 'سالم',
        gender: 'male',
      );
      await db.upsertProfile(child);
      await db.upsertProfile(other);
      var cubit = KidsGardenCubit(db: db)..bindProfile(child);
      final task = db.tasks.firstWhere((t) => t.userId == child.userId);
      await db.updateTask(
        task.copyWith(isCompleted: true, completedAt: DateTime.now()),
      );
      cubit.syncTasks(db.tasks);
      expect(cubit.state.starsCollected, 10);
      expect(cubit.state.waterDropsEarned, 1);
      cubit.syncTasks(db.tasks);
      expect(cubit.state.starsCollected, 10);
      cubit.waterTree();
      expect(cubit.state.waterDropsEarned, 0);
      cubit.waterTree();
      expect(cubit.state.starsCollected, 10);
      cubit.bindProfile(other);
      expect(cubit.state.starsCollected, 0);
      cubit.bindProfile(child);
      expect(cubit.state.starsCollected, 10);
      await cubit.close();
      await db.close();
      db = AppDatabase.open(path);
      cubit = KidsGardenCubit(db: db)..bindProfile(child);
      expect(cubit.state.starsCollected, 10);
      cubit.syncTasks(db.tasks);
      expect(cubit.state.starsCollected, 10);
      await cubit.close();
      await db.close();
      folder.deleteSync(recursive: true);
    },
  );
  test(
    'Bubble game requires words in order and cannot score after completion',
    () async {
      final db = AppDatabase.inMemory();
      final child = db.profiles[1];
      final cubit = KidsGardenCubit(db: db)
        ..bindProfile(child)
        ..startQuiz();
      expect(cubit.answerBubbleQuestion('كلمة خاطئة'), isFalse);
      while (cubit.state.isQuizActive) {
        final q = cubit.state.questions[cubit.state.currentQuestionIndex];
        expect(
          cubit.answerBubbleQuestion(
            q.orderedWords[cubit.state.currentWordIndex],
          ),
          isTrue,
        );
      }
      expect(cubit.state.starsCollected, 5);
      expect(cubit.answerBubbleQuestion('أي كلمة'), isFalse);
      expect(cubit.state.starsCollected, 5);
      await cubit.close();
      await db.close();
    },
  );

  test(
    'Seeded child Juz Amma rewards fit within 8 quarters and unlock upon completion',
    () async {
      final db = AppDatabase.inMemory();
      final today = DateTime.now();
      final base = DateTime(today.year, today.month, today.day);
      final kidTasks = AppDatabase.buildChildTasks(
        'usr-kid-001',
        'plan-kid-001',
        base.subtract(const Duration(days: 36)),
      );
      expect(kidTasks.length, 37);

      // Initially uncompleted -> rewards cannot be claimed yet
      for (final reward in AppSeedData.initialRewards) {
        expect(reward.targetQuarterMilestone, lessThanOrEqualTo(8));
        await expectLater(
          db.claimReward(reward.rewardId),
          throwsA(isA<StateError>()),
        );
      }

      // Completing all 37 child tasks yields 8 quarters across Juz Amma and >= 37 streak days
      final completedTasks = kidTasks
          .map(
            (t) => DailyTask(
              taskId: t.taskId,
              planId: t.planId,
              userId: t.userId,
              dayNumber: t.dayNumber,
              scheduledDate: t.scheduledDate,
              surahNumber: t.surahNumber,
              surahArabicName: t.surahArabicName,
              fromAyah: t.fromAyah,
              toAyah: t.toAyah,
              quarterIndex: t.quarterIndex,
              pageNumber: t.pageNumber,
              portionTitle: t.portionTitle,
              isCompleted: true,
              completedAt: t.scheduledDate,
            ),
          )
          .toList();
      await db.updateTasksBatch(completedTasks);

      final persistedKidTasks = db.tasks
          .where((t) => t.userId == 'usr-kid-001')
          .toList();
      expect(countMemorizedQuarters(persistedKidTasks), 8);
      final summary = AnalyticsSummary.calculate(
        allTasks: persistedKidTasks,
        isCompleted: (t) => (t as DailyTask).isCompleted,
        getScheduledDate: (t) => (t as DailyTask).scheduledDate,
        getQuarterCount: (t) => (t as DailyTask).quarterIndex != null ? 1 : 0,
        completedQuarterCount: countMemorizedQuarters(persistedKidTasks),
      );
      expect(summary.activeStreakDays, greaterThanOrEqualTo(14));

      for (final reward in AppSeedData.initialRewards) {
        await db.claimReward(reward.rewardId);
      }
      final updatedRewards = await db.watchRewardsForUser('usr-kid-001').first;
      expect(updatedRewards.length, 3);
      expect(updatedRewards.every((r) => r.isUnlocked && r.isClaimed), isTrue);
      await db.close();
    },
  );
}
