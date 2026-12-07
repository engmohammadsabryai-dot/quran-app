import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_memorization_engine/data/datasources/local/database.dart';
import 'package:quran_memorization_engine/domain/models/user_profile.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test(
    'Deleting a local profile leaves other profiles and removes persisted data',
    () async {
      final dir = Directory.systemTemp.createTempSync('quran-delete-profile-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/profiles.sqlite';
      final db = AppDatabase.open(path);
      final adult = UserProfile(
        userId: 'adult-keep',
        name: 'Adult',
        age: 30,
        gender: 'male',
        avatarId: '📖',
        isActive: true,
        createdAt: DateTime(2026),
      );
      final child = UserProfile(
        userId: 'child-delete',
        name: 'Child',
        age: 8,
        gender: 'female',
        avatarId: '🌿',
        isActive: true,
        createdAt: DateTime(2026),
      );
      await db.upsertProfile(adult);
      await db.upsertProfile(child);
      db.saveGameProgress(child.userId, {'starsCollected': 7});
      expect(await db.watchTasksForUser(child.userId).first, isNotEmpty);
      expect(await db.watchRewardsForUser(child.userId).first, isNotEmpty);
      await db.deleteProfile(child.userId);
      expect((await db.watchActiveProfile().first)?.userId, adult.userId);
      expect(db.gameProgressFor(child.userId), isNull);
      await db.close();

      final reopened = AppDatabase.open(path);
      expect(reopened.profiles.map((profile) => profile.userId), [
        adult.userId,
      ]);
      expect(await reopened.watchPlansForUser(child.userId).first, isEmpty);
      expect(await reopened.watchTasksForUser(child.userId).first, isEmpty);
      expect(await reopened.watchRewardsForUser(child.userId).first, isEmpty);
      expect(reopened.gameProgressFor(child.userId), isNull);
      expect(await reopened.watchTasksForUser(adult.userId).first, isNotEmpty);
      await reopened.deleteProfile(adult.userId);
      expect(await reopened.watchActiveProfile().first, isNull);
      await reopened.close();

      final sqlite = sqlite3.open(path);
      try {
        expect(sqlite.select('SELECT * FROM prayer_portions'), isEmpty);
        expect(sqlite.select('PRAGMA foreign_key_check'), isEmpty);
      } finally {
        sqlite.close();
      }
    },
  );
}
