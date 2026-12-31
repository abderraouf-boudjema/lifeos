import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/academic_models.dart';

class DriftAcademicRepository {
  DriftAcademicRepository(this._db);

  final AppDatabase _db;

  Stream<List<AcademicSubject>> watchSubjects() {
    final q = _db.select(_db.academicSubjects)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => AcademicSubject(
              id: r.id,
              goalId: r.goalId,
              name: r.name,
              code: r.code,
              description: r.description,
              targetHours: r.targetHours,
            ),
          )
          .toList(),
    );
  }

  Future<void> createSubject({
    required String id,
    required String name,
    String? code,
    String description = '',
    double targetHours = 0,
    String? goalId,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.academicSubjects)
        .insert(
          AcademicSubjectsCompanion.insert(
            id: id,
            goalId: Value(goalId),
            name: name.trim(),
            code: Value(code?.trim().isEmpty == true ? null : code?.trim()),
            description: Value(description.trim()),
            targetHours: Value(targetHours),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> deleteSubject({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(
      _db.academicSubjects,
    )..where((t) => t.id.equals(id))).write(
      AcademicSubjectsCompanion(
        deletedAt: Value(utcNow),
        updatedAt: Value(utcNow),
      ),
    );
  }

  Stream<List<StudySessionItem>> watchStudySessions() {
    final q = _db.select(_db.studySessions)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => StudySessionItem(
              id: r.id,
              goalId: r.goalId,
              projectId: r.projectId,
              subject: r.subject,
              topic: r.topic,
              startedAt: r.startedAt,
              endedAt: r.endedAt,
              durationMinutes: r.durationMinutes,
              notes: r.notes,
            ),
          )
          .toList(),
    );
  }

  Future<void> logStudySession({
    required String id,
    required String subject,
    String topic = '',
    required DateTime startedAt,
    required int durationMinutes,
    String notes = '',
    String? goalId,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final utcStart = startedAt.toUtc();
    await _db
        .into(_db.studySessions)
        .insert(
          StudySessionsCompanion.insert(
            id: id,
            goalId: Value(goalId),
            subject: subject.trim(),
            topic: Value(topic.trim()),
            startedAt: utcStart,
            endedAt: Value(utcStart.add(Duration(minutes: durationMinutes))),
            durationMinutes: Value(durationMinutes),
            actualStudySeconds: Value(durationMinutes * 60),
            notes: Value(notes.trim()),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> deleteStudySession({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.studySessions)..where((t) => t.id.equals(id))).write(
      StudySessionsCompanion(
        deletedAt: Value(utcNow),
        updatedAt: Value(utcNow),
      ),
    );
  }

  Stream<List<AcademicResource>> watchResources() {
    final q = _db.select(_db.academicResources)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => AcademicResource(
              id: r.id,
              subjectId: r.subjectId,
              title: r.title,
              resourceType: ResourceType.fromDbValue(r.resourceType),
              reference: r.reference,
              status: ProgressStatus.fromDbValue(r.status),
            ),
          )
          .toList(),
    );
  }

  Future<void> addResource({
    required String id,
    String? subjectId,
    required String title,
    required ResourceType resourceType,
    String reference = '',
    ProgressStatus status = ProgressStatus.planned,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.academicResources)
        .insert(
          AcademicResourcesCompanion.insert(
            id: id,
            subjectId: Value(subjectId),
            title: title.trim(),
            resourceType: Value(resourceType.dbValue),
            reference: Value(reference.trim()),
            status: Value(status.dbValue),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> updateResourceStatus({
    required String id,
    required ProgressStatus status,
    required DateTime now,
  }) async {
    await (_db.update(
      _db.academicResources,
    )..where((t) => t.id.equals(id))).write(
      AcademicResourcesCompanion(
        status: Value(status.dbValue),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  Stream<List<StudyPlan>> watchPlans() {
    final q = _db.select(_db.studyPlans)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.startDate)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => StudyPlan(
              id: r.id,
              subjectId: r.subjectId,
              title: r.title,
              description: r.description,
              startDate: r.startDate,
              endDate: r.endDate,
              weeklyTargetMinutes: r.weeklyTargetMinutes,
              status: r.status,
            ),
          )
          .toList(),
    );
  }

  Future<void> addPlan({
    required String id,
    String? subjectId,
    required String title,
    String description = '',
    required String startDate,
    String? endDate,
    int weeklyTargetMinutes = 180,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.studyPlans)
        .insert(
          StudyPlansCompanion.insert(
            id: id,
            subjectId: Value(subjectId),
            title: title.trim(),
            description: Value(description.trim()),
            startDate: startDate,
            endDate: Value(endDate),
            weeklyTargetMinutes: Value(weeklyTargetMinutes),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }
}

final academicRepositoryProvider = Provider<DriftAcademicRepository>((ref) {
  return DriftAcademicRepository(ref.watch(appDatabaseProvider));
});

final academicSubjectsProvider = StreamProvider<List<AcademicSubject>>((ref) {
  return ref.watch(academicRepositoryProvider).watchSubjects();
});

final studySessionsProvider = StreamProvider<List<StudySessionItem>>((ref) {
  return ref.watch(academicRepositoryProvider).watchStudySessions();
});

final academicResourcesProvider = StreamProvider<List<AcademicResource>>((ref) {
  return ref.watch(academicRepositoryProvider).watchResources();
});

final studyPlansProvider = StreamProvider<List<StudyPlan>>((ref) {
  return ref.watch(academicRepositoryProvider).watchPlans();
});
