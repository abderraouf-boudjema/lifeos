import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/academic/data/academic_notes_repository.dart';
import 'package:lifeos/features/academic/domain/academic_note_models.dart';
import 'package:lifeos/features/academic/domain/zettel_parser.dart';
import 'package:lifeos/features/study_center/domain/focus_forest_port.dart';
import 'package:lifeos/features/study_center/domain/focus_tree_3d.dart';
import 'package:lifeos/features/study_center/domain/forest_style_tree.dart';

void main() {
  const ids = UuidV4Generator();
  final now = DateTime.utc(2026, 12, 31, 7, 0);

  group('Tree3DGenerator', () {
    test('grows deterministically from seedling sprout to branching 3D tree', () {
      final sprout = Tree3DGenerator.build(
        seedKey: 'session-abc',
        growth: 0.08,
        accentColor: const Color(0xFF4CC2E0),
      );
      final mature = Tree3DGenerator.build(
        seedKey: 'session-abc',
        growth: 0.92,
        accentColor: const Color(0xFF4CC2E0),
      );

      expect(sprout.species, mature.species);
      expect(sprout.showGlowSeed, isTrue);
      expect(mature.showGlowSeed, isFalse);
      expect(mature.height, greaterThan(sprout.height * 3));
      expect(mature.branches.length, greaterThan(sprout.branches.length));
      expect(mature.clusters.length, greaterThan(sprout.clusters.length));
    });

    test('places completed sessions across a non-overlapping 3D spiral island', () {
      final snaps = [
        for (int i = 0; i < 6; i++)
          ForestTreeSnapshot(
            sessionId: 'sess-$i',
            subjectName: 'Physics',
            colorHex: '#6E72EE',
            plantedAt: now,
            studySeconds: (i + 1) * 900,
            stage: ForestGrowthStage.forDurationSeconds((i + 1) * 900),
          ),
      ];
      final placed = Tree3DGenerator.layoutForest(snaps);
      expect(placed, hasLength(6));
      for (int i = 0; i < placed.length; i++) {
        for (int j = i + 1; j < placed.length; j++) {
          final dist = (placed[i].position - placed[j].position).length;
          expect(dist, greaterThan(35));
        }
      }
    });

    test('provides deterministic Study Forest-style species mapping', () {
      for (final sp in ForestStyleSpecies.values) {
        expect(sp.label, isNotEmpty);
      }
      final a = ForestStyleSpecies.forSessionId('session-42');
      final b = ForestStyleSpecies.forSessionId('session-42');
      expect(a, b);
    });
  });

  group('ZettelParser & AcademicNotesRepository', () {
    test('extracts wikilinks, aliases, and inline tags accurately', () {
      const md = '''
# Main Heading
This explores [[Classical Mechanics]] and [[Noether Theorem|symmetry laws]].
Related: #physics #symmetry/continuous
''';
      final links = ZettelParser.extractWikiLinks(md);
      expect(links, hasLength(2));
      expect(links[0].target, 'Classical Mechanics');
      expect(links[1].target, 'Noether Theorem');
      expect(links[1].display, 'symmetry laws');

      final tags = ZettelParser.extractInlineTags(md);
      expect(tags, containsAll(<String>['physics', 'symmetry/continuous']));
      expect(tags, isNot(contains('main')));
    });

    test('syncs bidirectional wikilink edges and cleans them on delete', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftAcademicNotesRepository(db, ids);

      final mech = await repo.createNote(
        title: 'Lagrangian Mechanics',
        content: 'Core formulation using action integrals. #physics',
        noteType: AcademicNoteType.permanent,
        nowUtc: now,
      );
      final noether = await repo.createNote(
        title: 'Noether Theorem',
        content: 'Every symmetry implies a conservation law in [[Lagrangian Mechanics]].',
        noteType: AcademicNoteType.permanent,
        nowUtc: now,
      );

      final links = await repo.watchLinks().first;
      expect(links, hasLength(1));
      expect(links.single.sourceNoteId, noether.id);
      expect(links.single.targetNoteId, mech.id);

      // Update removing wikilink -> edge must be soft-deleted.
      await repo.updateNote(
        id: noether.id,
        title: noether.title,
        content: 'Removed link for now.',
        noteType: noether.noteType,
        nowUtc: now.add(const Duration(minutes: 1)),
      );
      expect(await repo.watchLinks().first, isEmpty);

      // Re-add link, then delete target -> incident edge must vanish cleanly.
      await repo.updateNote(
        id: noether.id,
        title: noether.title,
        content: 'Back to [[Lagrangian Mechanics]]',
        noteType: noether.noteType,
        nowUtc: now.add(const Duration(minutes: 2)),
      );
      expect(await repo.watchLinks().first, hasLength(1));

      await repo.softDeleteNote(
        id: mech.id,
        nowUtc: now.add(const Duration(minutes: 3)),
      );
      expect(await repo.watchLinks().first, isEmpty);
    });
  });
}
