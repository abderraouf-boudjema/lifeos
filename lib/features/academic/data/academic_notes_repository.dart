import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/utils/id_generator.dart';
import '../domain/academic_note_models.dart';
import '../domain/zettel_parser.dart';

/// Persistent Drift repository for the Obsidian-style Academic Vault & Zettelkasten.
///
/// Automatically resolves `[[wikilinks]]` into `academic_note_links` rows on
/// every note write so backlinks and the knowledge graph stay exact and fast.
class DriftAcademicNotesRepository {
  DriftAcademicNotesRepository(this._db, this._ids);

  final AppDatabase _db;
  final IdGenerator _ids;

  Stream<List<AcademicNote>> watchNotes() {
    final query = _db.select(_db.academicNotes)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.isPinned),
        (t) => OrderingTerm.desc(t.updatedAt),
      ]);
    return query.watch().map((rows) => rows.map(_mapNote).toList());
  }

  Stream<List<AcademicNote>> watchTrashedNotes() {
    final query = _db.select(_db.academicNotes)
      ..where((t) => t.deletedAt.isNotNull())
      ..orderBy([(t) => OrderingTerm.desc(t.deletedAt)]);
    return query.watch().map((rows) => rows.map(_mapNote).toList());
  }

  Stream<List<AcademicNoteLink>> watchLinks() {
    final query = _db.select(_db.academicNoteLinks)
      ..where((t) => t.deletedAt.isNull());
    return query.watch().map(
      (rows) => rows
          .map(
            (r) => AcademicNoteLink(
              id: r.id,
              sourceNoteId: r.sourceNoteId,
              targetNoteId: r.targetNoteId,
            ),
          )
          .toList(),
    );
  }

  Future<AcademicNote> createNote({
    required String title,
    String content = '',
    AcademicNoteType noteType = AcademicNoteType.permanent,
    String? zettelId,
    String? subjectId,
    String? sourceRef,
    List<String> tags = const [],
    bool isPinned = false,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    final id = _ids.nextId();
    final cleanTitle = title.trim().isEmpty ? 'Untitled note' : title.trim();
    final cleanZettel = (zettelId != null && zettelId.trim().isNotEmpty)
        ? zettelId.trim()
        : ZettelParser.generateZettelId(utcNow);
    final mergedTags = _normalizeTags(tags, content);

    await _db.transaction(() async {
      await _db.into(_db.academicNotes).insert(
            AcademicNotesCompanion.insert(
              id: id,
              subjectId: Value(
                (subjectId?.trim().isEmpty ?? true) ? null : subjectId!.trim(),
              ),
              title: cleanTitle,
              content: Value(content),
              noteType: Value(noteType.dbValue),
              zettelId: Value(cleanZettel),
              sourceRef: Value(
                (sourceRef?.trim().isEmpty ?? true) ? null : sourceRef!.trim(),
              ),
              tags: Value(jsonEncode(mergedTags)),
              isPinned: Value(isPinned),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
      await _syncOutgoingLinks(
        sourceNoteId: id,
        content: content,
        nowUtc: utcNow,
      );
      await _resyncBacklinksTargeting(
        title: cleanTitle,
        zettelId: cleanZettel,
        nowUtc: utcNow,
      );
    });

    final row = await (_db.select(_db.academicNotes)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    return _mapNote(row);
  }

  Future<void> updateNote({
    required String id,
    required String title,
    required String content,
    required AcademicNoteType noteType,
    String? subjectId,
    bool clearSubject = false,
    String? sourceRef,
    List<String>? tags,
    bool? isPinned,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    final cleanTitle = title.trim().isEmpty ? 'Untitled note' : title.trim();

    await _db.transaction(() async {
      final existing = await (_db.select(_db.academicNotes)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (existing == null) return;

      final baseTags = tags ?? _decodeTags(existing.tags);
      final mergedTags = _normalizeTags(baseTags, content);

      await (_db.update(_db.academicNotes)..where((t) => t.id.equals(id)))
          .write(
        AcademicNotesCompanion(
          title: Value(cleanTitle),
          content: Value(content),
          noteType: Value(noteType.dbValue),
          subjectId: clearSubject
              ? const Value(null)
              : (subjectId != null ? Value(subjectId) : const Value.absent()),
          sourceRef: sourceRef != null
              ? Value(sourceRef.trim().isEmpty ? null : sourceRef.trim())
              : const Value.absent(),
          tags: Value(jsonEncode(mergedTags)),
          isPinned:
              isPinned != null ? Value(isPinned) : const Value.absent(),
          updatedAt: Value(utcNow),
        ),
      );

      await _syncOutgoingLinks(
        sourceNoteId: id,
        content: content,
        nowUtc: utcNow,
      );

      if (existing.title.toLowerCase() != cleanTitle.toLowerCase()) {
        await _resyncBacklinksTargeting(
          title: cleanTitle,
          zettelId: existing.zettelId,
          nowUtc: utcNow,
        );
      }
    });
  }

  Future<void> togglePin({
    required String id,
    required bool isPinned,
    required DateTime nowUtc,
  }) async {
    await (_db.update(_db.academicNotes)..where((t) => t.id.equals(id))).write(
      AcademicNotesCompanion(
        isPinned: Value(isPinned),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  Future<void> softDeleteNote({
    required String id,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.academicNotes)..where((t) => t.id.equals(id)))
          .write(
        AcademicNotesCompanion(
          deletedAt: Value(utcNow),
          updatedAt: Value(utcNow),
        ),
      );
      await (_db.update(_db.academicNoteLinks)
            ..where(
              (l) =>
                  l.deletedAt.isNull() &
                  (l.sourceNoteId.equals(id) | l.targetNoteId.equals(id)),
            ))
          .write(
        AcademicNoteLinksCompanion(
          deletedAt: Value(utcNow),
          updatedAt: Value(utcNow),
        ),
      );
    });
  }

  /// Restores a soft-deleted note and reconnects its valid `[[wikilinks]]`.
  Future<void> restoreNote({
    required String id,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    await _db.transaction(() async {
      final existing = await (_db.select(_db.academicNotes)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (existing == null) return;

      await (_db.update(_db.academicNotes)..where((t) => t.id.equals(id)))
          .write(
        AcademicNotesCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(utcNow),
        ),
      );

      await _syncOutgoingLinks(
        sourceNoteId: id,
        content: existing.content,
        nowUtc: utcNow,
      );
      await _resyncBacklinksTargeting(
        title: existing.title,
        zettelId: existing.zettelId,
        nowUtc: utcNow,
      );
    });
  }

  /// Permanently removes a trashed note and its incident link rows.
  Future<void> permanentlyDeleteNote({required String id}) async {
    await _db.transaction(() async {
      await (_db.delete(_db.academicNoteLinks)
            ..where(
              (l) => l.sourceNoteId.equals(id) | l.targetNoteId.equals(id),
            ))
          .go();
      await (_db.delete(_db.academicNotes)..where((t) => t.id.equals(id))).go();
    });
  }

  /// Creates a duplicate copy of [source] preserving content, type, tags, and subject.
  Future<AcademicNote> duplicateNote({
    required AcademicNote source,
    required DateTime nowUtc,
  }) {
    return createNote(
      title: '${source.title} (copy)',
      content: source.content,
      noteType: source.noteType,
      subjectId: source.subjectId,
      sourceRef: source.sourceRef,
      tags: source.tags,
      isPinned: false,
      nowUtc: nowUtc,
    );
  }

  Future<void> _syncOutgoingLinks({
    required String sourceNoteId,
    required String content,
    required DateTime nowUtc,
  }) async {
    final matches = ZettelParser.extractWikiLinks(content);
    final allNotes = await (_db.select(_db.academicNotes)
          ..where((t) => t.deletedAt.isNull()))
        .get();

    final byTitle = <String, String>{};
    final byZettel = <String, String>{};
    for (final n in allNotes) {
      byTitle[n.title.toLowerCase()] = n.id;
      if (n.zettelId != null && n.zettelId!.isNotEmpty) {
        byZettel[n.zettelId!.toLowerCase()] = n.id;
      }
    }

    final resolvedTargets = <String>{};
    for (final m in matches) {
      final key = m.target.toLowerCase();
      final targetId = byTitle[key] ?? byZettel[key];
      if (targetId != null && targetId != sourceNoteId) {
        resolvedTargets.add(targetId);
      }
    }

    // Soft-delete previous edges from this source not in the new set.
    final existing = await (_db.select(_db.academicNoteLinks)
          ..where(
            (l) =>
                l.sourceNoteId.equals(sourceNoteId) & l.deletedAt.isNull(),
          ))
        .get();

    final existingTargetIds = <String>{};
    for (final link in existing) {
      if (!resolvedTargets.contains(link.targetNoteId)) {
        await (_db.update(_db.academicNoteLinks)
              ..where((l) => l.id.equals(link.id)))
            .write(
          AcademicNoteLinksCompanion(
            deletedAt: Value(nowUtc),
            updatedAt: Value(nowUtc),
          ),
        );
      } else {
        existingTargetIds.add(link.targetNoteId);
      }
    }

    for (final targetId in resolvedTargets) {
      if (existingTargetIds.contains(targetId)) continue;
      await _db.into(_db.academicNoteLinks).insert(
            AcademicNoteLinksCompanion.insert(
              id: _ids.nextId(),
              sourceNoteId: sourceNoteId,
              targetNoteId: targetId,
              createdAt: nowUtc,
              updatedAt: nowUtc,
            ),
          );
    }
  }

  Future<void> _resyncBacklinksTargeting({
    required String title,
    String? zettelId,
    required DateTime nowUtc,
  }) async {
    final tLower = title.toLowerCase();
    final zLower = zettelId?.toLowerCase();
    final candidates = await (_db.select(_db.academicNotes)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    for (final n in candidates) {
      final cLower = n.content.toLowerCase();
      if (cLower.contains('[[$tLower') ||
          (zLower != null && zLower.isNotEmpty && cLower.contains('[[$zLower'))) {
        await _syncOutgoingLinks(
          sourceNoteId: n.id,
          content: n.content,
          nowUtc: nowUtc,
        );
      }
    }
  }

  List<String> _normalizeTags(List<String> explicit, String content) {
    final out = <String>{
      for (final t in explicit)
        if (t.trim().isNotEmpty) t.trim().toLowerCase().replaceFirst('#', ''),
      ...ZettelParser.extractInlineTags(content),
    };
    final list = out.toList()..sort();
    return list;
  }

  List<String> _decodeTags(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toList();
      }
    } catch (_) {}
    return const [];
  }

  AcademicNote _mapNote(AcademicNoteRow r) => AcademicNote(
        id: r.id,
        subjectId: r.subjectId,
        title: r.title,
        content: r.content,
        noteType: AcademicNoteType.fromDbValue(r.noteType),
        zettelId: r.zettelId,
        sourceRef: r.sourceRef,
        tags: _decodeTags(r.tags),
        isPinned: r.isPinned,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
        deletedAt: r.deletedAt,
      );
}

final academicNotesRepositoryProvider =
    Provider<DriftAcademicNotesRepository>((ref) {
  return DriftAcademicNotesRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(idGeneratorProvider),
  );
});

final academicNotesStreamProvider = StreamProvider<List<AcademicNote>>((ref) {
  return ref.watch(academicNotesRepositoryProvider).watchNotes();
});

final academicTrashedNotesStreamProvider =
    StreamProvider<List<AcademicNote>>((ref) {
  return ref.watch(academicNotesRepositoryProvider).watchTrashedNotes();
});

final academicNoteLinksStreamProvider =
    StreamProvider<List<AcademicNoteLink>>((ref) {
  return ref.watch(academicNotesRepositoryProvider).watchLinks();
});
