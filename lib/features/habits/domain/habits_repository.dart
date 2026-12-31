import 'habit_item.dart';

abstract interface class HabitsRepository {
  Stream<List<HabitItem>> watchHabits();
  Stream<List<HabitLogEntry>> watchHabitLogsSince(DateTime sinceLocal);
  Future<HabitItem> createHabit({
    required String id,
    required String name,
    String description = '',
    String? goalId,
    String? lifeAreaId,
    HabitCadence cadence = HabitCadence.daily,
    int targetPerPeriod = 1,
    required DateTime now,
  });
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
  });
  Future<void> setHabitCompletion({
    required String logId,
    required String habitId,
    required DateTime dateLocal,
    required bool completed,
    String? note,
    required DateTime now,
  });
  Future<void> softDeleteHabit({required String id, required DateTime now});
}
