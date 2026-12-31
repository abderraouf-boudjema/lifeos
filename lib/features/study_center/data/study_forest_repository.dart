import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../domain/glb_tree_model.dart';

/// Persistence status of a study session's `.glb` tree record.
enum TreeCompletionStatus {
  active('active'),
  interrupted('interrupted'),
  completed('completed');

  const TreeCompletionStatus(this.dbValue);
  final String dbValue;

  static TreeCompletionStatus fromDb(String raw) => switch (raw) {
        'completed' => TreeCompletionStatus.completed,
        'active' => TreeCompletionStatus.active,
        _ => TreeCompletionStatus.interrupted,
      };
}

/// Immutable domain model representing one row in `study_forest_trees`.
@immutable
class PersistedForestTree {
  const PersistedForestTree({
    required this.id,
    required this.treeAssetId,
    required this.studySessionId,
    required this.growthProgress,
    required this.completionStatus,
    required this.subject,
    required this.sessionDuration,
    required this.creationDate,
  });

  final String id;
  final String treeAssetId;
  final String studySessionId;
  final double growthProgress;
  final TreeCompletionStatus completionStatus;
  final String subject;
  final int sessionDuration;
  final DateTime creationDate;

  TreeAssetDescriptor get asset => TreeAssetCatalog.byId(treeAssetId);

  factory PersistedForestTree.fromRow(StudyForestTreeRow row) =>
      PersistedForestTree(
        id: row.id,
        treeAssetId: row.treeAssetId,
        studySessionId: row.studySessionId,
        growthProgress: row.growthProgress.clamp(0.0, 1.0),
        completionStatus: TreeCompletionStatus.fromDb(row.completionStatus),
        subject: row.subject,
        sessionDuration: row.sessionDuration,
        creationDate: row.creationDate.toUtc(),
      );
}

/// Drift-backed repository storing every tree's exact `.glb` asset identifier,
/// session link, growth progress, completion status, subject, duration, and
/// creation date so trees survive app restarts and interrupted sessions.
class StudyForestRepository {
  StudyForestRepository(this._db);

  final AppDatabase _db;

  Stream<List<PersistedForestTree>> watchAllTrees() {
    final query = (_db.select(_db.studyForestTrees)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.creationDate)]));
    return query.watch().map(
          (rows) => [for (final r in rows) PersistedForestTree.fromRow(r)],
        );
  }

  Stream<List<PersistedForestTree>> watchCompletedTrees() {
    final query = (_db.select(_db.studyForestTrees)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.completionStatus.equals(TreeCompletionStatus.completed.dbValue),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.creationDate)]));
    return query.watch().map(
          (rows) => [for (final r in rows) PersistedForestTree.fromRow(r)],
        );
  }

  Stream<List<PersistedForestTree>> watchInterruptedTrees() {
    final query = (_db.select(_db.studyForestTrees)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.completionStatus.equals(TreeCompletionStatus.interrupted.dbValue),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]));
    return query.watch().map(
          (rows) => [for (final r in rows) PersistedForestTree.fromRow(r)],
        );
  }

  Future<PersistedForestTree?> getBySessionId(String studySessionId) async {
    final row = await (_db.select(_db.studyForestTrees)
          ..where(
            (t) =>
                t.studySessionId.equals(studySessionId) & t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    return row == null ? null : PersistedForestTree.fromRow(row);
  }

  /// Creates or updates the tree row tied to [studySessionId], keeping its
  /// original `tree_asset_id` stable across pauses, interruptions, and restarts.
  Future<PersistedForestTree> upsertSessionTree({
    required String studySessionId,
    required String subject,
    required int sessionDurationSeconds,
    required double growthProgress,
    required TreeCompletionStatus status,
    required DateTime nowUtc,
    String? preferredTreeAssetId,
  }) async {
    final existing = await getBySessionId(studySessionId);
    final clampedGrowth = growthProgress.clamp(0.04, 1.0);
    final cleanSubject = subject.trim().isEmpty ? 'General' : subject.trim();

    if (existing != null) {
      await (_db.update(_db.studyForestTrees)
            ..where((t) => t.id.equals(existing.id)))
          .write(
        StudyForestTreesCompanion(
          growthProgress: Value(clampedGrowth),
          completionStatus: Value(status.dbValue),
          subject: Value(cleanSubject),
          sessionDuration: Value(sessionDurationSeconds),
          updatedAt: Value(nowUtc),
          syncStatus: const Value('pending'),
        ),
      );
      return PersistedForestTree(
        id: existing.id,
        treeAssetId: existing.treeAssetId,
        studySessionId: existing.studySessionId,
        growthProgress: clampedGrowth,
        completionStatus: status,
        subject: cleanSubject,
        sessionDuration: sessionDurationSeconds,
        creationDate: existing.creationDate,
      );
    }

    final assetId =
        preferredTreeAssetId ?? TreeAssetCatalog.pickForSession(studySessionId);
    final rowId = 'tree-$studySessionId';
    await _db.into(_db.studyForestTrees).insert(
          StudyForestTreesCompanion.insert(
            id: rowId,
            treeAssetId: assetId,
            studySessionId: studySessionId,
            growthProgress: Value(clampedGrowth),
            completionStatus: Value(status.dbValue),
            subject: Value(cleanSubject),
            sessionDuration: Value(sessionDurationSeconds),
            creationDate: nowUtc,
            createdAt: nowUtc,
            updatedAt: nowUtc,
          ),
          mode: InsertMode.insertOrReplace,
        );
    return PersistedForestTree(
      id: rowId,
      treeAssetId: assetId,
      studySessionId: studySessionId,
      growthProgress: clampedGrowth,
      completionStatus: status,
      subject: cleanSubject,
      sessionDuration: sessionDurationSeconds,
      creationDate: nowUtc,
    );
  }

  /// Marks any previously `active` tree rows as `interrupted` on restart if
  /// they are no longer attached to a running session.
  Future<void> markStaleActiveAsInterrupted({
    String? keepSessionId,
    required DateTime nowUtc,
  }) async {
    final query = _db.update(_db.studyForestTrees)
      ..where((t) {
        final base = t.deletedAt.isNull() &
            t.completionStatus.equals(TreeCompletionStatus.active.dbValue);
        if (keepSessionId == null) return base;
        return base & t.studySessionId.equals(keepSessionId).not();
      });
    await query.write(
      StudyForestTreesCompanion(
        completionStatus: Value(TreeCompletionStatus.interrupted.dbValue),
        updatedAt: Value(nowUtc),
        syncStatus: const Value('pending'),
      ),
    );
  }

  /// Syncs a single growth tick without changing asset identity or creation date.
  Future<void> saveGrowthTick({
    required String studySessionId,
    required int durationSeconds,
    required double growthProgress,
    required TreeCompletionStatus status,
    required String subject,
  }) {
    final now = DateTime.now().toUtc();
    return upsertSessionTree(
      studySessionId: studySessionId,
      subject: subject,
      sessionDurationSeconds: durationSeconds,
      growthProgress: growthProgress,
      status: status,
      nowUtc: now,
    );
  }
}

final studyForestRepositoryProvider = Provider<StudyForestRepository>(
  (ref) => StudyForestRepository(ref.watch(appDatabaseProvider)),
);

final completedForestTreesProvider = StreamProvider<List<PersistedForestTree>>(
  (ref) => ref.watch(studyForestRepositoryProvider).watchCompletedTrees(),
);

final interruptedForestTreesProvider =
    StreamProvider<List<PersistedForestTree>>(
  (ref) => ref.watch(studyForestRepositoryProvider).watchInterruptedTrees(),
);

final allForestTreesProvider = StreamProvider<List<PersistedForestTree>>(
  (ref) => ref.watch(studyForestRepositoryProvider).watchAllTrees(),
);

/// Helper to create a new persistent tree immediately when a study session starts.
final forestClockProvider = Provider((ref) => ref.watch(clockProvider));
