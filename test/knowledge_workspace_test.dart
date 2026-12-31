import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/academic/data/academic_notes_repository.dart';
import 'package:lifeos/features/academic/domain/academic_note_models.dart';
import 'package:lifeos/features/academic/domain/study_note_templates.dart';
import 'package:lifeos/features/academic/domain/zettel_parser.dart';

void main() {
  const ids = UuidV4Generator();
  final now = DateTime.utc(2026, 12, 31, 8, 0);

  group('ZettelParser study helpers', () {
    test('extracts document outline ignoring code and math blocks', () {
      const md = '''
# Title
Intro text #physics
```python
# not a heading
def f(): pass
```
\$\$
# also ignored
x^2 + y^2 = 1
\$\$
## Section Two
### Subsection
''';
      final headings = ZettelParser.extractHeadings(md);
      expect(headings, hasLength(3));
      expect(headings[0].level, 1);
      expect(headings[0].text, 'Title');
      expect(headings[1].level, 2);
      expect(headings[1].text, 'Section Two');
      expect(headings[2].level, 3);
      expect(headings[2].text, 'Subsection');

      // Inline tag extraction should also ignore fenced code blocks.
      final tags = ZettelParser.extractInlineTags(md);
      expect(tags, contains('physics'));
      expect(tags, isNot(contains('not')));
    });

    test('formats common LaTeX symbols for readable preview without mutation', () {
      const raw = r'\int_0^\infty \frac{\partial f}{\partial x} dx = \sqrt{\pi} \approx 1.77';
      final preview = ZettelParser.formatLatexPreview(raw);
      expect(preview, contains('∫'));
      expect(preview, contains('∞'));
      expect(preview, contains('∂'));
      expect(preview, contains('√(π)'));
      expect(preview, contains('≈'));
      // Original raw string remains untouched.
      expect(raw, contains(r'\frac'));
    });

    test('scores related notes from shared tags and mutual links', () {
      final a = AcademicNote(
        id: 'a',
        title: 'Euler Lagrange',
        content: 'Links to [[Action Principle]]',
        noteType: AcademicNoteType.permanent,
        tags: const ['physics', 'mechanics'],
        isPinned: false,
        createdAt: now,
        updatedAt: now,
      );
      final hub = AcademicNote(
        id: 'hub',
        title: 'Action Principle',
        content: 'Stationary action',
        noteType: AcademicNoteType.moc,
        tags: const ['physics'],
        isPinned: false,
        createdAt: now,
        updatedAt: now,
      );
      final b = AcademicNote(
        id: 'b',
        title: 'Hamilton Equations',
        content: 'Uses [[Action Principle]] too',
        noteType: AcademicNoteType.permanent,
        tags: const ['physics', 'mechanics'],
        isPinned: false,
        createdAt: now,
        updatedAt: now,
      );
      final unrelated = AcademicNote(
        id: 'c',
        title: 'Arabic Prosody',
        content: 'Bahr al-Tawil',
        noteType: AcademicNoteType.permanent,
        tags: const ['poetry'],
        isPinned: false,
        createdAt: now,
        updatedAt: now,
      );
      final links = [
        const AcademicNoteLink(id: 'l1', sourceNoteId: 'a', targetNoteId: 'hub'),
        const AcademicNoteLink(id: 'l2', sourceNoteId: 'b', targetNoteId: 'hub'),
      ];

      final related = ZettelParser.computeRelatedNotes(
        target: a,
        allNotes: [a, hub, b, unrelated],
        links: links,
      );
      expect(related, hasLength(1));
      expect(related.single.note.id, 'b');
      expect(related.single.reasons, contains('1 mutual link'));
    });

    test('study templates resolve date tokens cleanly', () {
      final lecture =
          kStudyNoteTemplates.firstWhere((t) => t.id == 'lecture_note');
      expect(lecture.resolveTitle(now), contains('2026-12-31'));
      expect(lecture.resolveContent(now), contains(r'$$'));
      expect(kStudyNoteTemplates.length, greaterThanOrEqualTo(6));
    });
  });

  group('Trash, Restore & Duplicate workflows', () {
    test('soft deletes to trash, restores with links intact, and permanently deletes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftAcademicNotesRepository(db, ids);

      final target = await repo.createNote(
        title: 'Entropy',
        content: 'Measure of disorder #thermo',
        noteType: AcademicNoteType.permanent,
        nowUtc: now,
      );
      final source = await repo.createNote(
        title: 'Second Law',
        content: 'Total [[Entropy]] never decreases.',
        noteType: AcademicNoteType.permanent,
        nowUtc: now,
      );
      expect(await repo.watchLinks().first, hasLength(1));

      // Move target to Trash
      await repo.softDeleteNote(
        id: target.id,
        nowUtc: now.add(const Duration(minutes: 1)),
      );
      final trashed = await repo.watchTrashedNotes().first;
      expect(trashed.map((n) => n.id), [target.id]);
      expect(trashed.single.deletedAt, isNotNull);
      expect(await repo.watchLinks().first, isEmpty);

      // Restore target -> backlink from source must reconnect automatically!
      await repo.restoreNote(
        id: target.id,
        nowUtc: now.add(const Duration(minutes: 2)),
      );
      expect(await repo.watchTrashedNotes().first, isEmpty);
      final restoredLinks = await repo.watchLinks().first;
      expect(restoredLinks, hasLength(1));
      expect(restoredLinks.single.sourceNoteId, source.id);
      expect(restoredLinks.single.targetNoteId, target.id);

      // Duplicate note
      final copy = await repo.duplicateNote(
        source: target,
        nowUtc: now.add(const Duration(minutes: 3)),
      );
      expect(copy.title, 'Entropy (copy)');
      expect(copy.tags, target.tags);
      expect(copy.id, isNot(target.id));

      // Permanent delete removes row cleanly
      await repo.softDeleteNote(
        id: copy.id,
        nowUtc: now.add(const Duration(minutes: 4)),
      );
      await repo.permanentlyDeleteNote(id: copy.id);
      expect(await repo.watchTrashedNotes().first, isEmpty);
      final active = await repo.watchNotes().first;
      expect(active.map((n) => n.id).toSet(), {target.id, source.id});
    });
  });
}
