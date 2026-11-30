import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:quran_memorization_engine/data/datasources/local/database.dart';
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
}
