import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/academic/data/academic_repository.dart';
import 'package:lifeos/features/academic/domain/academic_models.dart';
import 'package:lifeos/features/health/data/health_repository.dart';
import 'package:lifeos/features/projects/data/projects_repository.dart';
import 'package:lifeos/features/projects/domain/project_item.dart';
import 'package:lifeos/features/quran/data/quran_repository.dart';
import 'package:lifeos/features/quran/domain/quran_models.dart';

void main() {
  late AppDatabase db;
  const ids = UuidV4Generator();
  final now = DateTime.utc(2026, 12, 31, 10, 0);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('projects support lifecycle updates and soft delete', () async {
    final repo = DriftProjectsRepository(db);
    final project = await repo.createProject(
      id: ids.nextId(),
      name: 'FieldKit CLI',
      description: 'Offline toolkit',
      status: ProjectStatus.active,
      now: now,
    );

    await repo.updateProject(
      id: project.id,
      name: 'FieldKit v1',
      status: ProjectStatus.completed,
      now: now,
    );
    expect((await repo.watchProjects().first).single.name, 'FieldKit v1');

    await repo.softDeleteProject(id: project.id, now: now);
    expect(await repo.watchProjects().first, isEmpty);
  });

  test('academic tracks subjects, sessions, plans, and resources', () async {
    final repo = DriftAcademicRepository(db);
    final subjectId = ids.nextId();
    await repo.createSubject(
      id: subjectId,
      name: 'Physics',
      code: 'PHY101',
      targetHours: 120,
      now: now,
    );
    await repo.logStudySession(
      id: ids.nextId(),
      subject: 'Physics',
      topic: 'Classical Mechanics',
      startedAt: now,
      durationMinutes: 90,
      now: now,
    );
    await repo.addPlan(
      id: ids.nextId(),
      subjectId: subjectId,
      title: 'A-Level Summer 2027 Plan',
      startDate: '2026-12-31',
      weeklyTargetMinutes: 600,
      now: now,
    );
    await repo.addResource(
      id: ids.nextId(),
      subjectId: subjectId,
      title: 'Kleppner & Kolenkow',
      resourceType: ResourceType.book,
      now: now,
    );

    expect(await repo.watchSubjects().first, hasLength(1));
    expect((await repo.watchStudySessions().first).single.durationMinutes, 90);
    expect(await repo.watchPlans().first, hasLength(1));
    expect(await repo.watchResources().first, hasLength(1));
  });

  test('quran tracks memorization, revisions, targets, and reading', () async {
    final repo = DriftQuranRepository(db);
    final progressId = ids.nextId();
    await repo.addProgress(
      id: progressId,
      surahNumber: 67,
      surahName: 'Al-Mulk',
      ayahFrom: 1,
      ayahTo: 30,
      totalAyahs: 30,
      status: MemorizationStatus.inProgress,
      now: now,
    );
    await repo.updateProgressStatus(
      id: progressId,
      status: MemorizationStatus.memorized,
      now: now,
    );
    await repo.logRevision(
      id: ids.nextId(),
      logDate: '2026-12-31',
      surahRange: 'Al-Mulk 1–30',
      revisionType: RevisionType.recentRevision,
      durationMinutes: 20,
      now: now,
    );
    await repo.addTarget(
      id: ids.nextId(),
      targetType: 'revision',
      description: 'Revise one page daily',
      dailyAmount: 1,
      unit: 'pages',
      now: now,
    );
    await repo.logReading(
      id: ids.nextId(),
      logDate: '2026-12-31',
      startReference: 'Al-Baqarah 1',
      endReference: 'Al-Baqarah 25',
      pagesRead: 4,
      now: now,
    );

    expect(
      (await repo.watchProgress().first).single.status,
      MemorizationStatus.memorized,
    );
    expect(await repo.watchRevisions().first, hasLength(1));
    expect(await repo.watchTargets().first, hasLength(1));
    expect(await repo.watchReadingLogs().first, hasLength(1));
  });

  test(
    'health keeps appointments, medications, tasks, and records local',
    () async {
      final repo = DriftHealthRepository(db);
      final apptId = ids.nextId();
      final taskId = ids.nextId();

      await repo.addAppointment(
        id: apptId,
        title: 'Routine checkup',
        provider: 'Dr. Karim',
        scheduledAt: now.add(const Duration(days: 7)),
        now: now,
      );
      await repo.markAppointmentStatus(
        id: apptId,
        status: 'completed',
        now: now,
      );
      await repo.addMedication(
        id: ids.nextId(),
        name: 'Vitamin D',
        dosage: '1000 IU',
        schedule: '08:00',
        reminderEnabled: true,
        now: now,
      );
      await repo.addTask(id: taskId, title: 'Book lab test', now: now);
      await repo.toggleTask(id: taskId, isCompleted: true, now: now);
      await repo.addRecord(
        id: ids.nextId(),
        recordDate: '2026-12-31',
        category: 'note',
        title: 'Annual baseline',
        details: 'Stored locally only.',
        now: now,
      );

      expect((await repo.watchAppointments().first).single.status, 'completed');
      expect(await repo.watchMedications().first, hasLength(1));
      expect((await repo.watchTasks().first).single.isCompleted, isTrue);
      expect(await repo.watchRecords().first, hasLength(1));
    },
  );
}
