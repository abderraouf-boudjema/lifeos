import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/project_item.dart';

abstract interface class ProjectsRepository {
  Stream<List<ProjectItem>> watchProjects();
  Future<ProjectItem> createProject({
    required String id,
    required String name,
    String description = '',
    String? goalId,
    String? lifeAreaId,
    ProjectStatus status = ProjectStatus.active,
    DateTime? targetDate,
    required DateTime now,
  });
  Future<void> updateProject({
    required String id,
    required String name,
    String description = '',
    String? goalId,
    String? lifeAreaId,
    required ProjectStatus status,
    DateTime? targetDate,
    bool clearTargetDate = false,
    required DateTime now,
  });
  Future<void> softDeleteProject({required String id, required DateTime now});
}

class DriftProjectsRepository implements ProjectsRepository {
  DriftProjectsRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<ProjectItem>> watchProjects() {
    final query = _db.select(_db.projects)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  @override
  Future<ProjectItem> createProject({
    required String id,
    required String name,
    String description = '',
    String? goalId,
    String? lifeAreaId,
    ProjectStatus status = ProjectStatus.active,
    DateTime? targetDate,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final utcTarget = targetDate?.toUtc();
    final trimmedName = name.trim();
    final trimmedDesc = description.trim();
    await _db
        .into(_db.projects)
        .insert(
          ProjectsCompanion.insert(
            id: id,
            goalId: Value(goalId),
            lifeAreaId: Value(lifeAreaId),
            name: trimmedName,
            description: Value(trimmedDesc),
            status: Value(status.dbValue),
            targetDate: Value(utcTarget),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
    return ProjectItem(
      id: id,
      goalId: goalId,
      lifeAreaId: lifeAreaId,
      name: trimmedName,
      description: trimmedDesc,
      status: status,
      targetDate: utcTarget,
      createdAt: utcNow,
      updatedAt: utcNow,
    );
  }

  @override
  Future<void> updateProject({
    required String id,
    required String name,
    String description = '',
    String? goalId,
    String? lifeAreaId,
    required ProjectStatus status,
    DateTime? targetDate,
    bool clearTargetDate = false,
    required DateTime now,
  }) async {
    await (_db.update(_db.projects)..where((t) => t.id.equals(id))).write(
      ProjectsCompanion(
        name: Value(name.trim()),
        description: Value(description.trim()),
        goalId: Value(goalId),
        lifeAreaId: Value(lifeAreaId),
        status: Value(status.dbValue),
        targetDate: clearTargetDate
            ? const Value(null)
            : (targetDate != null
                  ? Value(targetDate.toUtc())
                  : const Value.absent()),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  @override
  Future<void> softDeleteProject({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.projects)..where((t) => t.id.equals(id))).write(
      ProjectsCompanion(deletedAt: Value(utcNow), updatedAt: Value(utcNow)),
    );
  }

  ProjectItem _map(ProjectRow row) => ProjectItem(
    id: row.id,
    goalId: row.goalId,
    lifeAreaId: row.lifeAreaId,
    name: row.name,
    description: row.description,
    status: ProjectStatus.fromDbValue(row.status),
    targetDate: row.targetDate,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}

final projectsRepositoryProvider = Provider<ProjectsRepository>((ref) {
  return DriftProjectsRepository(ref.watch(appDatabaseProvider));
});

final projectsStreamProvider = StreamProvider<List<ProjectItem>>((ref) {
  return ref.watch(projectsRepositoryProvider).watchProjects();
});
