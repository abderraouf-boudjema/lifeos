import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../domain/task_item.dart';
import '../domain/tasks_repository.dart';
import 'drift_tasks_repository.dart';

final tasksRepositoryProvider = Provider<TasksRepository>((ref) {
  return DriftTasksRepository(ref.watch(appDatabaseProvider));
});

final tasksStreamProvider = StreamProvider<List<TaskItem>>((ref) {
  return ref.watch(tasksRepositoryProvider).watchTasks();
});
