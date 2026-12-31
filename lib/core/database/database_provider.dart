import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Singleton local Drift database provider.
///
/// Overridable in tests with an in-memory `NativeDatabase.memory()`.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Live summary of schema version and table row counts.
final databaseSummaryProvider = FutureProvider<DatabaseSummary>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  return db.loadSummary();
});
