import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/domain/models/parental_settings.dart';
import 'package:youtube_parental_control/domain/models/sleep_schedule.dart';
import 'package:youtube_parental_control/domain/models/temporary_unlock.dart';
import 'package:youtube_parental_control/domain/models/usage_models.dart';

class AppDatabase {
  static const _dbName = 'youtube_parental_control.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = p.join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE daily_usage (
            dateIso TEXT PRIMARY KEY,
            usedSeconds INTEGER NOT NULL,
            limitSecondsSnapshot INTEGER NOT NULL,
            lastAccountedEpochMs INTEGER NOT NULL,
            updatedAtEpochMs INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE parental_settings (
            id INTEGER PRIMARY KEY,
            isDailyLimitEnabled INTEGER NOT NULL,
            defaultDailyLimitMinutes INTEGER NOT NULL,
            perDayLimitsSerialized TEXT NOT NULL,
            isSleepScheduleEnabled INTEGER NOT NULL,
            isPinEnabled INTEGER NOT NULL,
            updatedAtEpochMs INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE sleep_schedule (
            id INTEGER PRIMARY KEY,
            startHour INTEGER NOT NULL,
            startMinute INTEGER NOT NULL,
            endHour INTEGER NOT NULL,
            endMinute INTEGER NOT NULL,
            isEnabled INTEGER NOT NULL,
            updatedAtEpochMs INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE temporary_unlocks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            grantedAtEpochMs INTEGER NOT NULL,
            durationMinutes INTEGER NOT NULL,
            expiresAtEpochMs INTEGER NOT NULL,
            isRevoked INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE usage_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            dateIso TEXT NOT NULL,
            sessionStartEpochMs INTEGER NOT NULL,
            sessionEndEpochMs INTEGER NOT NULL,
            durationSeconds INTEGER NOT NULL,
            source TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_usage_history_date ON usage_history(dateIso)',
        );

        final now = DateTime.now().millisecondsSinceEpoch;
        await db.insert('parental_settings', {
          'id': 1,
          'isDailyLimitEnabled': 1,
          'defaultDailyLimitMinutes': ParentalSettings.defaultLimitMinutes,
          'perDayLimitsSerialized': '',
          'isSleepScheduleEnabled': 1,
          'isPinEnabled': 0,
          'updatedAtEpochMs': now,
        });

        await db.insert('sleep_schedule', {
          'id': 1,
          'startHour': 23,
          'startMinute': 0,
          'endHour': 7,
          'endMinute': 0,
          'isEnabled': 1,
          'updatedAtEpochMs': now,
        });
      },
    );
    return _db!;
  }

  Future<ParentalSettings> getParentalSettings() async {
    final db = await database;
    final rows = await db.query('parental_settings', where: 'id = 1', limit: 1);
    if (rows.isEmpty) return const ParentalSettings();
    final r = rows.first;
    return ParentalSettings(
      isDailyLimitEnabled: (r['isDailyLimitEnabled'] as int) == 1,
      defaultDailyLimitMinutes: r['defaultDailyLimitMinutes'] as int,
      perDayLimits: ParentalSettings.deserializePerDayLimits(
        r['perDayLimitsSerialized'] as String,
      ),
      isSleepScheduleEnabled: (r['isSleepScheduleEnabled'] as int) == 1,
      isPinEnabled: (r['isPinEnabled'] as int) == 1,
    );
  }

  Future<void> saveParentalSettings(ParentalSettings settings) async {
    final db = await database;
    await db.insert(
      'parental_settings',
      {
        'id': 1,
        'isDailyLimitEnabled': settings.isDailyLimitEnabled ? 1 : 0,
        'defaultDailyLimitMinutes': settings.defaultDailyLimitMinutes.clamp(
          ParentalSettings.minLimitMinutes,
          ParentalSettings.maxLimitMinutes,
        ),
        'perDayLimitsSerialized':
            ParentalSettings.serializePerDayLimits(settings.perDayLimits),
        'isSleepScheduleEnabled': settings.isSleepScheduleEnabled ? 1 : 0,
        'isPinEnabled': settings.isPinEnabled ? 1 : 0,
        'updatedAtEpochMs': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<SleepSchedule> getSleepSchedule() async {
    final db = await database;
    final rows = await db.query('sleep_schedule', where: 'id = 1', limit: 1);
    if (rows.isEmpty) return const SleepSchedule();
    final r = rows.first;
    return SleepSchedule(
      startHour: r['startHour'] as int,
      startMinute: r['startMinute'] as int,
      endHour: r['endHour'] as int,
      endMinute: r['endMinute'] as int,
      isEnabled: (r['isEnabled'] as int) == 1,
    );
  }

  Future<void> saveSleepSchedule(SleepSchedule schedule) async {
    final db = await database;
    await db.insert(
      'sleep_schedule',
      {
        'id': 1,
        'startHour': schedule.startHour.clamp(0, 23),
        'startMinute': schedule.startMinute.clamp(0, 59),
        'endHour': schedule.endHour.clamp(0, 23),
        'endMinute': schedule.endMinute.clamp(0, 59),
        'isEnabled': schedule.isEnabled ? 1 : 0,
        'updatedAtEpochMs': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertDailyUsage({
    required String dateIso,
    required int usedSeconds,
    required int limitSecondsSnapshot,
    required int lastAccountedEpochMs,
  }) async {
    final db = await database;
    await db.insert(
      'daily_usage',
      {
        'dateIso': dateIso,
        'usedSeconds': usedSeconds,
        'limitSecondsSnapshot': limitSecondsSnapshot,
        'lastAccountedEpochMs': lastAccountedEpochMs,
        'updatedAtEpochMs': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<DailyUsageSummary> getDailyUsage(
    String dateIso,
    ParentalSettings settings,
  ) async {
    final db = await database;
    final rows = await db.query(
      'daily_usage',
      where: 'dateIso = ?',
      whereArgs: [dateIso],
      limit: 1,
    );
    final parsed = DateTime.tryParse(dateIso) ?? DateTime.now();
    final fallbackLimit = settings.limitSecondsForWeekday(parsed.weekday);
    if (rows.isEmpty) {
      return DailyUsageSummary(
        dateIso: dateIso,
        usedSeconds: 0,
        limitSeconds: fallbackLimit,
        isLimitEnabled: settings.isDailyLimitEnabled,
      );
    }
    final r = rows.first;
    return DailyUsageSummary(
      dateIso: dateIso,
      usedSeconds: r['usedSeconds'] as int,
      limitSeconds: fallbackLimit,
      isLimitEnabled: settings.isDailyLimitEnabled,
    );
  }

  Future<List<DailyUsageSummary>> getUsageRange({
    required DateTime start,
    required DateTime end,
    required ParentalSettings settings,
  }) async {
    final db = await database;
    final startIso = TimeFormatter.formatDateIso(start);
    final endIso = TimeFormatter.formatDateIso(end);
    final rows = await db.query(
      'daily_usage',
      where: 'dateIso >= ? AND dateIso <= ?',
      whereArgs: [startIso, endIso],
      orderBy: 'dateIso ASC',
    );
    final byDate = <String, Map<String, Object?>>{
      for (final row in rows) row['dateIso'] as String: row,
    };

    final result = <DailyUsageSummary>[];
    var cursor = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(endDay)) {
      final iso = TimeFormatter.formatDateIso(cursor);
      final row = byDate[iso];
      final limitSnap = (row?['limitSecondsSnapshot'] as int?) ?? 0;
      result.add(
        DailyUsageSummary(
          dateIso: iso,
          usedSeconds: (row?['usedSeconds'] as int?) ?? 0,
          limitSeconds: limitSnap > 0
              ? limitSnap
              : settings.limitSecondsForWeekday(cursor.weekday),
          isLimitEnabled: settings.isDailyLimitEnabled,
        ),
      );
      cursor = cursor.add(const Duration(days: 1));
    }
    return result;
  }

  Future<List<DailyUsageSummary>> getTopUsedDays(
    int limit,
    ParentalSettings settings,
  ) async {
    final db = await database;
    final rows = await db.query(
      'daily_usage',
      where: 'usedSeconds > 0',
      orderBy: 'usedSeconds DESC',
      limit: limit,
    );
    return rows.map((r) {
      final iso = r['dateIso'] as String;
      final parsed = DateTime.tryParse(iso) ?? DateTime.now();
      final snap = r['limitSecondsSnapshot'] as int;
      return DailyUsageSummary(
        dateIso: iso,
        usedSeconds: r['usedSeconds'] as int,
        limitSeconds:
            snap > 0 ? snap : settings.limitSecondsForWeekday(parsed.weekday),
        isLimitEnabled: settings.isDailyLimitEnabled,
      );
    }).toList();
  }

  Future<List<UsageSession>> getSessionsForDate(String dateIso) async {
    final db = await database;
    final rows = await db.query(
      'usage_history',
      where: 'dateIso = ?',
      whereArgs: [dateIso],
      orderBy: 'sessionStartEpochMs DESC',
    );
    return rows
        .map(
          (r) => UsageSession(
            id: r['id'] as int,
            dateIso: r['dateIso'] as String,
            startEpochMs: r['sessionStartEpochMs'] as int,
            endEpochMs: r['sessionEndEpochMs'] as int,
            durationSeconds: r['durationSeconds'] as int,
            source: r['source'] as String,
          ),
        )
        .toList();
  }

  Future<void> replaceSessionsForDate(
    String dateIso,
    List<UsageSession> sessions,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('usage_history', where: 'dateIso = ?', whereArgs: [dateIso]);
      for (final s in sessions) {
        await txn.insert('usage_history', {
          'dateIso': s.dateIso,
          'sessionStartEpochMs': s.startEpochMs,
          'sessionEndEpochMs': s.endEpochMs,
          'durationSeconds': s.durationSeconds,
          'source': s.source,
        });
      }
    });
  }

  Future<TemporaryUnlock?> getActiveTemporaryUnlock() async {
    final db = await database;
    final rows = await db.query(
      'temporary_unlocks',
      where: 'isRevoked = 0',
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return TemporaryUnlock(
      id: r['id'] as int,
      grantedAtEpochMs: r['grantedAtEpochMs'] as int,
      durationMinutes: r['durationMinutes'] as int,
      expiresAtEpochMs: r['expiresAtEpochMs'] as int,
      isRevoked: (r['isRevoked'] as int) == 1,
    );
  }

  Future<TemporaryUnlock> insertTemporaryUnlock(TemporaryUnlock unlock) async {
    final db = await database;
    await db.update('temporary_unlocks', {'isRevoked': 1}, where: 'isRevoked = 0');
    final id = await db.insert('temporary_unlocks', {
      'grantedAtEpochMs': unlock.grantedAtEpochMs,
      'durationMinutes': unlock.durationMinutes,
      'expiresAtEpochMs': unlock.expiresAtEpochMs,
      'isRevoked': 0,
    });
    return TemporaryUnlock(
      id: id,
      grantedAtEpochMs: unlock.grantedAtEpochMs,
      durationMinutes: unlock.durationMinutes,
      expiresAtEpochMs: unlock.expiresAtEpochMs,
      isRevoked: false,
    );
  }

  Future<void> revokeAllTemporaryUnlocks() async {
    final db = await database;
    await db.update('temporary_unlocks', {'isRevoked': 1}, where: 'isRevoked = 0');
  }

  Future<void> resetTodayUsage(String dateIso) async {
    final db = await database;
    await db.delete('daily_usage', where: 'dateIso = ?', whereArgs: [dateIso]);
    await db.delete('usage_history', where: 'dateIso = ?', whereArgs: [dateIso]);
  }

  Future<void> resetAllUsage() async {
    final db = await database;
    await db.delete('daily_usage');
    await db.delete('usage_history');
  }
}
