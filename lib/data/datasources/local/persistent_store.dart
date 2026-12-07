import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import '../../../core/utils/prayer_splitter.dart';

/// Relational projections retain a payload for lossless model round trips.
/// Legacy collection snapshots migrate atomically without losing user progress.
class PersistentStore {
  final Database _database;
  static const _tables = {
    'profiles': ('user_profiles', 'userId'),
    'plans': ('memorization_plans', 'planId'),
    'tasks': ('daily_tasks', 'taskId'),
    'rewards': ('parental_rewards', 'rewardId'),
    'mutashabihat': ('mutashabihat', 'id'),
    'games': ('child_game_progress', 'userId'),
  };
  PersistentStore(String path) : _database = sqlite3.open(path) {
    _database.execute('PRAGMA journal_mode=WAL');
    _database.execute('PRAGMA synchronous=FULL');
    _database.execute('PRAGMA foreign_keys=ON');
    _database.execute('PRAGMA secure_delete=ON');
    _database.execute(
      'CREATE TABLE IF NOT EXISTS collections (name TEXT PRIMARY KEY, payload TEXT NOT NULL)',
    );
    _database.execute(
      'CREATE TABLE IF NOT EXISTS user_profiles (id TEXT PRIMARY KEY, name TEXT NOT NULL, age INTEGER NOT NULL, gender TEXT NOT NULL, avatar_id TEXT NOT NULL, is_active INTEGER NOT NULL, payload TEXT NOT NULL)',
    );
    _database.execute(
      'CREATE TABLE IF NOT EXISTS memorization_plans (id TEXT PRIMARY KEY, user_id TEXT NOT NULL, start_date TEXT NOT NULL, target_end_date TEXT NOT NULL, total_tasks INTEGER NOT NULL, payload TEXT NOT NULL)',
    );
    _database.execute(
      'CREATE TABLE IF NOT EXISTS daily_tasks (id TEXT PRIMARY KEY, user_id TEXT NOT NULL, plan_id TEXT NOT NULL, day_number INTEGER NOT NULL, scheduled_date TEXT NOT NULL, surah_number INTEGER NOT NULL, from_ayah INTEGER NOT NULL, to_ayah INTEGER NOT NULL, page_number INTEGER, quarter_index INTEGER, is_completed INTEGER NOT NULL, payload TEXT NOT NULL)',
    );
    _database.execute(
      'CREATE INDEX IF NOT EXISTS tasks_user_plan ON daily_tasks(user_id, plan_id, scheduled_date)',
    );
    _database.execute(
      'CREATE TABLE IF NOT EXISTS prayer_portions (task_id TEXT NOT NULL, prayer_index INTEGER NOT NULL, from_ayah INTEGER NOT NULL, to_ayah INTEGER NOT NULL, is_completed INTEGER NOT NULL, PRIMARY KEY(task_id, prayer_index), FOREIGN KEY(task_id) REFERENCES daily_tasks(id) ON DELETE CASCADE)',
    );
    _database.execute(
      'CREATE TABLE IF NOT EXISTS parental_rewards (id TEXT PRIMARY KEY, user_id TEXT NOT NULL, title TEXT NOT NULL, target_quarters INTEGER NOT NULL, target_streak INTEGER NOT NULL, is_claimed INTEGER NOT NULL, payload TEXT NOT NULL)',
    );
    _database.execute(
      'CREATE TABLE IF NOT EXISTS mutashabihat (id TEXT PRIMARY KEY, surah1 INTEGER NOT NULL, ayah1 INTEGER NOT NULL, surah2 INTEGER NOT NULL, ayah2 INTEGER NOT NULL, payload TEXT NOT NULL)',
    );
    _database.execute(
      'CREATE TABLE IF NOT EXISTS child_game_progress (id TEXT PRIMARY KEY, stars INTEGER NOT NULL, water_drops INTEGER NOT NULL, stage INTEGER NOT NULL, payload TEXT NOT NULL)',
    );
    if ((_database.select('PRAGMA user_version').single['user_version']
            as int) <
        2) {
      transaction(() {
        final legacy = _database.select('SELECT name,payload FROM collections');
        for (final row in legacy) {
          final name = row['name'] as String;
          if (_tables.containsKey(name)) {
            write(name, _decode(row['payload'] as String));
          }
        }
        _database.execute('PRAGMA user_version=2');
      });
    }
  }
  static List<Map<String, dynamic>> _decode(String value) =>
      (jsonDecode(value) as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
  List<Map<String, dynamic>>? read(String name) {
    final table = _tables[name];
    if (table == null) throw ArgumentError('Unknown collection');
    final marker = _database.select('SELECT 1 FROM collections WHERE name=?', [
      name,
    ]);
    final rows = _database.select(
      'SELECT payload FROM ${table.$1} ORDER BY rowid',
    );
    if (rows.isEmpty && marker.isEmpty) return null;
    return rows
        .map(
          (r) => Map<String, dynamic>.from(
            jsonDecode(r['payload'] as String) as Map,
          ),
        )
        .toList();
  }

  void write(String name, List<Map<String, dynamic>> rows) {
    final table = _tables[name];
    if (table == null) throw ArgumentError('Unknown collection');
    // This savepoint also works inside a larger account-creation transaction.
    _database.execute('SAVEPOINT collection_write');
    try {
      _database.execute('DELETE FROM ${table.$1}');
      for (final row in rows) {
        final id = '${row[table.$2]}';
        final payload = jsonEncode(row);
        final List<Object?> values;
        switch (name) {
          case 'profiles':
            values = [
              id,
              row['name'],
              row['age'],
              row['gender'],
              row['avatarId'],
              row['isActive'] == true ? 1 : 0,
              payload,
            ];
          case 'plans':
            values = [
              id,
              row['userId'],
              row['startDate'],
              row['targetEndDate'],
              row['totalTasks'],
              payload,
            ];
          case 'tasks':
            values = [
              id,
              row['userId'],
              row['planId'],
              row['dayNumber'],
              row['scheduledDate'],
              row['surahNumber'],
              row['fromAyah'],
              row['toAyah'],
              row['pageNumber'],
              row['quarterIndex'],
              row['isCompleted'] == true ? 1 : 0,
              payload,
            ];
          case 'rewards':
            values = [
              id,
              row['userId'],
              row['title'],
              row['targetQuarterMilestone'],
              row['targetStreakMilestone'],
              row['isClaimed'] == true ? 1 : 0,
              payload,
            ];
          case 'mutashabihat':
            values = [
              id,
              row['surah1'],
              row['ayah1'],
              row['surah2'],
              row['ayah2'],
              payload,
            ];
          case 'games':
            values = [
              id,
              row['starsCollected'] ?? 0,
              row['waterDropsEarned'] ?? 0,
              row['gardenStage'] ?? 1,
              payload,
            ];
          default:
            throw ArgumentError('Unknown collection');
        }
        _database.execute(
          'INSERT INTO ${table.$1} VALUES (${List.filled(values.length, '?').join(',')})',
          values,
        );
        if (name == 'tasks') {
          const keys = [
            'prayer1FajrDone',
            'prayer2DhuhrDone',
            'prayer3AsrDone',
            'prayer4MaghribDone',
            'prayer5IshaDone',
          ];
          final from = row['fromAyah'] as int, to = row['toAyah'] as int;
          final chunks = PrayerSplitterEngine.splitPortionIntoFivePrayers(
            surahNumber: row['surahNumber'] as int,
            surahArabicName: row['surahArabicName'] as String,
            fromAyah: from,
            toAyah: to,
          );
          for (var i = 0; i < 5; i++) {
            final start = chunks[i].startAyah;
            final end = chunks[i].endAyah;
            _database.execute('INSERT INTO prayer_portions VALUES(?,?,?,?,?)', [
              id,
              i + 1,
              start.clamp(from, to),
              end,
              row[keys[i]] == true ? 1 : 0,
            ]);
          }
        }
      }
      _database.execute(
        'INSERT INTO collections VALUES(?,?) ON CONFLICT(name) DO UPDATE SET payload=excluded.payload',
        [name, '[]'],
      );
      _database.execute('RELEASE collection_write');
    } catch (_) {
      _database.execute('ROLLBACK TO collection_write');
      _database.execute('RELEASE collection_write');
      rethrow;
    }
  }

  void transaction(void Function() action) {
    _database.execute('BEGIN IMMEDIATE');
    try {
      action();
      _database.execute('COMMIT');
    } catch (_) {
      _database.execute('ROLLBACK');
      rethrow;
    }
  }

  void close() => _database.close();
}
