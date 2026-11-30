import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_memorization_engine/core/constants/app_constants.dart';
import 'package:quran_memorization_engine/core/utils/compensation_calculator.dart';
import 'package:quran_memorization_engine/data/datasources/local/database.dart';
import 'package:quran_memorization_engine/data/datasources/local/quran_text_data.dart';
import 'package:quran_memorization_engine/data/repositories/task_repository_impl.dart';
import 'package:quran_memorization_engine/domain/models/user_profile.dart';

void main() {
  test('Every page and quarter covers all 6236 verses exactly once', () {
    for (final count in [604, 240]) {
      final seen = <String>{};
      for (var i = 1; i <= count; i++) {
        final parts = count == 604
            ? QuranTextData.getPageSegments(i)
            : QuranTextData.getQuarterSegments(i);
        expect(parts, isNotEmpty);
        for (final part in parts) {
          expect(part.startAyah, greaterThanOrEqualTo(1));
          expect(
            part.endAyah,
            lessThanOrEqualTo(
              AppConstants.getSurah(part.surahNumber).totalAyahs,
            ),
          );
          for (var ayah = part.startAyah; ayah <= part.endAyah; ayah++) {
            expect(
              seen.add('${part.surahNumber}:$ayah'),
              isTrue,
              reason: 'Duplicate verse in division $i',
            );
          }
        }
      }
      expect(seen.length, 6236);
    }
    expect(QuranTextData.getPageSegments(604).map((p) => p.surahNumber), [
      112,
      113,
      114,
    ]);
    expect(QuranTextData.getQuarterSegments(1).last.endAyah, 25);
    expect(QuranTextData.getQuarterSegments(2).first.startAyah, 26);
  });

  test('Invalid division numbers are rejected', () {
    expect(() => QuranTextData.getPageInfo(0), throwsRangeError);
    expect(() => QuranTextData.getQuarterSegments(241), throwsRangeError);
  });

  test('Every surah starts on the page advertised by the selector', () {
    for (final surah in AppConstants.quranSurahs) {
      final actual = QuranTextData.getAyahInfo(surah.number, 1);
      expect(surah.startPage, actual.pageNumber, reason: surah.nameArabic);
      expect(surah.juzNumber, actual.juzNumber, reason: surah.nameArabic);
    }
  });

  test('Adult plan covers Quran without omissions and reviews on Friday', () {
    final tasks = AppDatabase.buildQuarterTasks(
      'u',
      'p',
      DateTime(2026, 11, 29),
    );
    final seen = <String>{};
    final quarters = <int>{};
    for (final task in tasks) {
      if (task.isFridayReview) {
        expect(task.scheduledDate.weekday, DateTime.friday);
        continue;
      }
      expect(task.scheduledDate.weekday, isNot(DateTime.friday));
      if (task.quarterIndex != null) quarters.add(task.quarterIndex!);
      for (var a = task.fromAyah; a <= task.toAyah; a++) {
        expect(seen.add('${task.surahNumber}:$a'), isTrue);
      }
    }
    expect(quarters.length, 240);
    expect(seen.length, 6236);
    expect(tasks.every((t) => !t.isCompleted), isTrue);
  });

  test(
    'Active profile, plan and task progress survive database reopen',
    () async {
      final directory = Directory.systemTemp.createTempSync(
        'quran-regression-',
      );
      final path = '${directory.path}/state.sqlite';
      var db = AppDatabase.open(path);
      try {
        final user = UserProfile(
          userId: 'new-child',
          name: 'طفل',
          age: 10,
          gender: 'male',
          avatarId: 'kid',
          isActive: true,
          createdAt: DateTime.now(),
        );
        await db.upsertProfile(user);
        final plan = (await db.watchPlansForUser(user.userId).first).single;
        final task = (await db.watchTasksForPlan(plan.planId).first).first;
        await db.updateTask(
          task.copyWith(isCompleted: true, completedAt: DateTime.now()),
        );
        await db.close();
        db = AppDatabase.open(path);
        expect((await db.watchActiveProfile().first)?.userId, user.userId);
        expect(db.profiles.where((p) => p.isActive).length, 1);
        expect((await db.watchPlansForUser(user.userId).first).single, plan);
        final restored = db.tasks.singleWhere((t) => t.taskId == task.taskId);
        expect(restored.isCompleted, isTrue);
        expect(restored.completedAt, isNotNull);
        expect((await db.watchTasksForPlan(plan.planId).first).length, 37);
      } finally {
        await db.close();
        directory.deleteSync(recursive: true);
      }
    },
  );

  test('Unchecking prayer reopens task and clears timestamp', () async {
    final db = AppDatabase.inMemory();
    try {
      final repository = TaskRepositoryImpl(db: db);
      final task = db.tasks.first;
      for (var prayer = 1; prayer <= 5; prayer++) {
        await repository.togglePrayerCheckoff(task.taskId, prayer, true);
      }
      expect(db.tasks.first.isCompleted, isTrue);
      await repository.togglePrayerCheckoff(task.taskId, 3, false);
      expect(db.tasks.first.isCompleted, isFalse);
      expect(db.tasks.first.completedAt, isNull);
      await expectLater(
        repository.togglePrayerCheckoff(task.taskId, 0, true),
        throwsRangeError,
      );
    } finally {
      await db.close();
    }
  });

  test('Unknown profile and locked reward are rejected', () async {
    final db = AppDatabase.inMemory();
    try {
      final before = db.profiles;
      await expectLater(db.switchActiveProfile('missing'), throwsArgumentError);
      expect(db.profiles, before);
      final reward =
          (await db.watchRewardsForUser(db.profiles[1].userId).first).first;
      await expectLater(db.claimReward(reward.rewardId), throwsStateError);
    } finally {
      await db.close();
    }
  });

  test('Gradual compensation moves overdue portions and preserves ranges', () {
    final today = DateTime.now();
    final tasks = AppDatabase.buildChildTasks(
      'u',
      'p',
      DateTime(today.year, today.month, today.day - 2),
    );
    final result = SmartCompensationEngine.applyGradualSplit(
      tasks: tasks,
      isCompleted: (t) => t.isCompleted,
      getScheduledDate: (t) => t.scheduledDate,
      copyWithNewSchedule: (t, date, note) =>
          t.copyWith(scheduledDate: date, compensationNote: note),
    );
    expect(result.affectedTasksCount, 2);
    expect(result.updatedTasks.where((t) => t.isDelayed()).length, 0);
    expect(result.updatedTasks[0].fromAyah, tasks[0].fromAyah);
    expect(result.updatedTasks[0].toAyah, tasks[0].toAyah);
  });
}
