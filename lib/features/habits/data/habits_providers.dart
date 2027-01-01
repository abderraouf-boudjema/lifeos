import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../domain/habit_item.dart';
import '../domain/habits_repository.dart';
import 'drift_habits_repository.dart';

final habitsRepositoryProvider = Provider<HabitsRepository>((ref) {
  return DriftHabitsRepository(ref.watch(appDatabaseProvider));
});

final habitsStreamProvider = StreamProvider<List<HabitItem>>((ref) {
  return ref.watch(habitsRepositoryProvider).watchHabits();
});

final recentHabitLogsProvider = StreamProvider<List<HabitLogEntry>>((ref) {
  final today = ref.watch(clockProvider).nowUtc().toLocal();
  final since = today.subtract(const Duration(days: 35));
  return ref.watch(habitsRepositoryProvider).watchHabitLogsSince(since);
});

/// 53-week (371-day) habit log stream for GitHub-style contribution grids.
final yearlyHabitLogsProvider = StreamProvider<List<HabitLogEntry>>((ref) {
  final today = ref.watch(clockProvider).nowUtc().toLocal();
  final since = today.subtract(const Duration(days: 371));
  return ref.watch(habitsRepositoryProvider).watchHabitLogsSince(since);
});
