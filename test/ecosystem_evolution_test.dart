import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/services/backup_service.dart';
import 'package:lifeos/core/services/encrypted_backup_service.dart';
import 'package:lifeos/features/learning_engine/data/learning_engine.dart';
import 'package:lifeos/features/learning_engine/domain/learning_models.dart';
import 'package:lifeos/features/quick_capture/data/quick_capture_repository.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('Encrypted backup round-trip, wrong passphrase guard, and restore', () async {
    final now = DateTime.utc(2027, 1, 1, 12, 0);
    final qc = QuickCaptureRepository(db);
    await qc.capture(
      title: 'Riemann hypothesis study note',
      type: CaptureType.research,
      nowUtc: now,
    );

    final backupSvc = BackupService(db);
    final encSvc = EncryptedBackupService(db, backupSvc);

    final pkg = await encSvc.createEncryptedBackup(
      passphrase: 'strong-passphrase-123',
      nowUtc: now,
    );
    expect(pkg.sizeBytes, greaterThan(100));
    expect(pkg.summary.totalRows, greaterThanOrEqualTo(1));

    await expectLater(
      () => encSvc.decryptAndVerify(
        encryptedJson: pkg.encryptedJson,
        passphrase: 'wrong-passphrase',
      ),
      throwsA(isA<EncryptedBackupException>()),
    );

    // Restore into a fresh database instance.
    final freshDb = AppDatabase(NativeDatabase.memory());
    addTearDown(freshDb.close);
    final freshEnc = EncryptedBackupService(freshDb, BackupService(freshDb));
    final res = await freshEnc.restoreEncryptedSafely(
      encryptedJson: pkg.encryptedJson,
      passphrase: 'strong-passphrase-123',
      nowUtc: now,
    );
    expect(res.restored.totalRows, equals(pkg.summary.totalRows));

    final restoredInbox = await freshDb.select(freshDb.quickCaptureItems).get();
    expect(restoredInbox.length, equals(1));
    expect(restoredInbox.first.title, equals('Riemann hypothesis study note'));
  });

  test('LearningEngine idempotency, anti-farming, and mastery evidence', () async {
    final now = DateTime.utc(2027, 1, 1, 14, 0);
    final engine = LearningEngine(db);

    // Seed a subject, session, tree, and topic.
    await db.into(db.studySubjects).insert(
          StudySubjectsCompanion.insert(
            id: 'sub-1',
            name: 'Mathematics',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db.into(db.studyTopics).insert(
          StudyTopicsCompanion.insert(
            id: 'top-1',
            subjectId: const Value('sub-1'),
            title: 'Real Analysis',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db.into(db.studySessions).insert(
          StudySessionsCompanion.insert(
            id: 'sess-1',
            subjectId: const Value('sub-1'),
            subject: 'Mathematics',
            startedAt: now.subtract(const Duration(minutes: 45)),
            status: const Value('completed'),
            actualStudySeconds: const Value(2700),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db.into(db.studyForestTrees).insert(
          StudyForestTreesCompanion.insert(
            id: 'tree-1',
            treeAssetId: 'oak_blossom',
            studySessionId: 'sess-1',
            creationDate: now,
            createdAt: now,
            updatedAt: now,
          ),
        );

    // Zero-duration unverified session should grant 0 XP.
    final zeroRes = await engine.processStudySessionCompleted(
      sessionId: 'sess-zero',
      actualStudySeconds: 10,
      subjectId: 'sub-1',
      topicId: 'top-1',
      sessionType: 'deep_work',
      exercisesSolved: 0,
      pagesRead: 0,
      selectedTreeSpecies: 'sakura',
      nowUtc: now,
    );
    expect(zeroRes.xpAwarded, equals(0));

    // Real session grants XP + tree growth + First Steps achievement.
    final first = await engine.processStudySessionCompleted(
      sessionId: 'sess-1',
      actualStudySeconds: 2700,
      subjectId: 'sub-1',
      topicId: 'top-1',
      sessionType: 'deep_work',
      exercisesSolved: 6,
      pagesRead: 0,
      selectedTreeSpecies: 'sakura',
      nowUtc: now,
    );
    expect(first.alreadyProcessed, isFalse);
    expect(first.xpAwarded, greaterThan(0));
    expect(first.treeGrowthDelta, greaterThan(0));
    expect(first.unlockedAchievements, contains('First Steps'));

    // Duplicate processing of same sessionId must be idempotent.
    final dup = await engine.processStudySessionCompleted(
      sessionId: 'sess-1',
      actualStudySeconds: 2700,
      subjectId: 'sub-1',
      topicId: 'top-1',
      sessionType: 'deep_work',
      exercisesSolved: 6,
      pagesRead: 0,
      selectedTreeSpecies: 'sakura',
      nowUtc: now,
    );
    expect(dup.alreadyProcessed, isTrue);
    expect(dup.treeGrowthDelta, equals(0.0));

    // Mastery evidence updates topic state deterministically.
    await engine.recordMasteryEvidence(
      topicId: 'top-1',
      evidenceType: 'exam',
      exercisesAttempted: 10,
      exercisesCorrect: 10,
      score: 1.0,
      nowUtc: now,
    );
    final topic = await (db.select(db.studyTopics)
          ..where((t) => t.id.equals('top-1')))
        .getSingle();
    expect(topic.exercisesSolved, equals(16));
    expect(topic.masteryState, isNot('not_started'));

    // Growth stage mapping check.
    expect(TreeGrowthStage.fromProgress(0.10), equals(TreeGrowthStage.seed));
    expect(
      TreeGrowthStage.fromProgress(0.95),
      equals(TreeGrowthStage.ancientTree),
    );
  });

  test('QuickCapture promotes inbox items to Tasks and Knowledge Notes', () async {
    final now = DateTime.utc(2027, 1, 1, 16, 0);
    final qc = QuickCaptureRepository(db);

    final id1 = await qc.capture(
      title: 'Solve 20 ODE problems',
      type: CaptureType.task,
      nowUtc: now,
    );
    final id2 = await qc.capture(
      title: 'Noether theorem symmetry note',
      type: CaptureType.note,
      nowUtc: now,
    );

    final inbox = await qc.watchInbox().first;
    expect(inbox.length, equals(2));

    await qc.promoteToTask(
      item: inbox.firstWhere((e) => e.id == id1),
      nowUtc: now,
    );
    await qc.promoteToNote(
      item: inbox.firstWhere((e) => e.id == id2),
      nowUtc: now,
    );

    final remaining = await qc.watchInbox().first;
    expect(remaining, isEmpty);
    expect((await db.select(db.tasks).get()).length, equals(1));
    expect((await db.select(db.academicNotes).get()).length, equals(1));
  });
}
