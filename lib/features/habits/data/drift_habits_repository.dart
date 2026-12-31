import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_key.dart';
import '../domain/habit_item.dart';
import '../domain/habits_repository.dart';

class DriftHabitsRepository implements HabitsRepository {
  DriftHabitsRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<HabitItem>> watchHabits() {
    final query = _db.select(_db.habits)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return query.watch().map((rows) => rows.map(_mapHabit).toList());
  }

  @override
  Stream<List<HabitLogEntry>> watchHabitLogsSince(DateTime sinceLocal) {
    final threshold = dateOnly(sinceLocal);
    final query = _db.select(_db.habitLogs)
      ..where(
        (t) => t.deletedAt.isNull() & t.logDate.isBiggerOrEqualValue(threshold),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.logDate)]);
    return query.watch().map((rows) => rows.map(_mapLog).toList());
  }

  @override
  Future<HabitItem> createHabit({
    required String id,
    required String name,
    String description = '',
    String? goalId,
    String? lifeAreaId,
    HabitCadence cadence = HabitCadence.daily,
    int targetPerPeriod = 1,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final trimmedName = name.trim();
    final trimmedDesc = description.trim();
    await _db
        .into(_db.habits)
        .insert(
          HabitsCompanion.insert(
            id: id,
            goalId: Value(goalId),
            lifeAreaId: Value(lifeAreaId),
            name: trimmedName,
            description: Value(trimmedDesc),
            cadence: Value(cadence.dbValue),
            targetPerPeriod: Value(targetPerPeriod),
            isActive: const Value(true),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
    return HabitItem(
      id: id,
      goalId: goalId,
      lifeAreaId: lifeAreaId,
      name: trimmedName,
      description: trimmedDesc,
      cadence: cadence,
      targetPerPeriod: targetPerPeriod,
      isActive: true,
      createdAt: utcNow,
      updatedAt: utcNow,
    );
  }

  @override
  Future<void> updateHabit({
    required String id,
    required String name,
    String description = '',
    String? goalId,
    String? lifeAreaId,
    required HabitCadence cadence,
    required int targetPerPeriod,
    required bool isActive,
    required DateTime now,
  }) async {
    await (_db.update(_db.habits)..where((t) => t.id.equals(id))).write(
      HabitsCompanion(
        name: Value(name.trim()),
        description: Value(description.trim()),
        goalId: Value(goalId),
        lifeAreaId: Value(lifeAreaId),
        cadence: Value(cadence.dbValue),
        targetPerPeriod: Value(targetPerPeriod),
        isActive: Value(isActive),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  @override
  Future<void> setHabitCompletion({
    required String logId,
    required String habitId,
    required DateTime dateLocal,
    required bool completed,
    String? note,
    required DateTime now,
  }) async {
    final day = dateOnly(dateLocal);
    final utcNow = now.toUtc();
    final existing =
        await (_db.select(_db.habitLogs)..where(
              (t) =>
                  t.habitId.equals(habitId) &
                  t.logDate.equals(day) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();

    if (existing == null) {
      await _db
          .into(_db.habitLogs)
          .insert(
            HabitLogsCompanion.insert(
              id: logId,
              habitId: habitId,
              logDate: day,
              completed: Value(completed),
              note: Value(note),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    } else {
      await (_db.update(
        _db.habitLogs,
      )..where((t) => t.id.equals(existing.id))).write(
        HabitLogsCompanion(
          completed: Value(completed),
          note: note == null ? const Value.absent() : Value(note),
          updatedAt: Value(utcNow),
        ),
      );
    }
  }

  @override
  Future<void> softDeleteHabit({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.habits)..where((t) => t.id.equals(id))).write(
      HabitsCompanion(deletedAt: Value(utcNow), updatedAt: Value(utcNow)),
    );
  }

  HabitItem _mapHabit(HabitRow row) => HabitItem(
    id: row.id,
    goalId: row.goalId,
    lifeAreaId: row.lifeAreaId,
    name: row.name,
    description: row.description,
    cadence: HabitCadence.fromDbValue(row.cadence),
    targetPerPeriod: row.targetPerPeriod,
    isActive: row.isActive,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  HabitLogEntry _mapLog(HabitLogRow row) => HabitLogEntry(
    id: row.id,
    habitId: row.habitId,
    logDate: row.logDate,
    completed: row.completed,
    note: row.note,
  );
}
