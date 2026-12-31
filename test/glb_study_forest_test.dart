import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/study_center/data/drift_study_center_repository.dart';
import 'package:lifeos/features/study_center/data/study_forest_repository.dart';
import 'package:lifeos/features/study_center/domain/glb_tree_model.dart';
import 'package:lifeos/features/study_center/domain/study_models.dart';
import 'package:lifeos/features/study_center/presentation/widgets/glb_tree_3d_renderer.dart';

void main() {
  group('Exported GLB tree assets', () {
    test('all 6 exported .glb models parse cleanly with real geometry and textures', () {
      expect(TreeAssetCatalog.all, hasLength(6));
      for (final descriptor in TreeAssetCatalog.all) {
        final file = File(descriptor.assetPath);
        expect(file.existsSync(), isTrue, reason: 'Missing ${descriptor.assetPath}');
        final bytes = file.readAsBytesSync();
        final parsed = GlbBinaryParser.parse(descriptor: descriptor, bytes: bytes);

        expect(parsed.totalVertices, greaterThan(500), reason: descriptor.id);
        expect(parsed.totalTriangles, greaterThan(300), reason: descriptor.id);
        expect(parsed.rawPngBytes, isNotNull, reason: 'Missing PNG atlas in ${descriptor.id}');
        expect(parsed.rawPngBytes!.take(4).toList(), [0x89, 0x50, 0x4E, 0x47]);

        final hasBark = parsed.primitives.any((p) => p.material.isBark);
        final hasLeaves = parsed.primitives.any((p) => p.isLeaf);
        expect(hasBark, isTrue, reason: 'Missing bark mesh in ${descriptor.id}');
        expect(hasLeaves, isTrue, reason: 'Missing leaf mesh in ${descriptor.id}');
        expect(
          parsed.primitives.any((p) => p.growBirth != null),
          isTrue,
          reason: 'Missing _GROWBIRTH growth attribute in ${descriptor.id}',
        );
        expect(
          parsed.primitives.any((p) => p.growStart != null),
          isTrue,
          reason: 'Missing _GROWSTART growth attribute in ${descriptor.id}',
        );
      }
    });
  });

  group('StudyForestRepository persistence & restart recovery', () {
    late AppDatabase db;
    late DriftStudyCenterRepository studyRepo;
    late StudyForestRepository forestRepo;
    final start = DateTime.utc(2026, 12, 31, 9, 0);

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      studyRepo = DriftStudyCenterRepository(db, const UuidV4Generator());
      forestRepo = StudyForestRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('saves active growth, preserves interrupted tree across restart, and completes into permanent forest', () async {
      final prefs = await studyRepo.loadPreferences();
      final session = await studyRepo.startSession(
        mode: StudyTimerMode.free,
        subjectName: 'Physics',
        preferences: prefs,
        nowUtc: start,
      );

      // Active tree created with deterministic real GLB asset ID.
      final created = await forestRepo.upsertSessionTree(
        studySessionId: session.id,
        subject: 'Physics',
        sessionDurationSeconds: 120,
        growthProgress: 0.15,
        status: TreeCompletionStatus.active,
        nowUtc: start,
      );
      final originalAssetId = created.treeAssetId;
      expect(TreeAssetCatalog.all.any((a) => a.id == originalAssetId), isTrue);

      // Grow partway through session.
      await forestRepo.upsertSessionTree(
        studySessionId: session.id,
        subject: 'Physics',
        sessionDurationSeconds: 900,
        growthProgress: 0.42,
        status: TreeCompletionStatus.active,
        nowUtc: start.add(const Duration(minutes: 15)),
      );

      // Simulated app restart with no active session -> marks interrupted, keeps growth.
      await forestRepo.markStaleActiveAsInterrupted(
        nowUtc: start.add(const Duration(minutes: 20)),
      );
      final interrupted = await forestRepo.watchInterruptedTrees().first;
      expect(interrupted, hasLength(1));
      expect(interrupted.single.treeAssetId, originalAssetId);
      expect(interrupted.single.growthProgress, closeTo(0.42, 0.001));
      expect(interrupted.single.completionStatus, TreeCompletionStatus.interrupted);
      expect(await forestRepo.watchCompletedTrees().first, isEmpty);

      // Resume and complete -> same GLB asset moves permanently into Study Forest.
      await forestRepo.upsertSessionTree(
        studySessionId: session.id,
        subject: 'Physics',
        sessionDurationSeconds: 2700,
        growthProgress: 0.85,
        status: TreeCompletionStatus.completed,
        nowUtc: start.add(const Duration(minutes: 50)),
      );
      final completed = await forestRepo.watchCompletedTrees().first;
      expect(completed, hasLength(1));
      expect(completed.single.treeAssetId, originalAssetId);
      expect(completed.single.subject, 'Physics');
      expect(completed.single.sessionDuration, 2700);
      expect(completed.single.growthProgress, closeTo(0.85, 0.001));
      expect(completed.single.creationDate, start);
      expect(await forestRepo.watchInterruptedTrees().first, isEmpty);
    });

    test('layoutGlbForest places multiple trees without overlap', () {
      final trees = [
        for (int i = 0; i < 8; i++)
          PersistedForestTree(
            id: 'tree-s$i',
            treeAssetId: TreeAssetCatalog.all[i % TreeAssetCatalog.all.length].id,
            studySessionId: 's$i',
            growthProgress: 0.3 + i * 0.08,
            completionStatus: TreeCompletionStatus.completed,
            subject: 'Maths',
            sessionDuration: (i + 1) * 600,
            creationDate: start,
          ),
      ];
      final placed = layoutGlbForest(trees);
      expect(placed, hasLength(8));
      for (int i = 0; i < placed.length; i++) {
        for (int j = i + 1; j < placed.length; j++) {
          final dx = placed[i].x - placed[j].x;
          final dz = placed[i].z - placed[j].z;
          expect(dx * dx + dz * dz, greaterThan(9.0));
        }
      }
    });
  });
}
