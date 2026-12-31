import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/quran_models.dart';

class DriftQuranRepository {
  DriftQuranRepository(this._db);

  final AppDatabase _db;

  Stream<List<QuranProgressItem>> watchProgress() {
    final q = _db.select(_db.quranProgress)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.surahNumber)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => QuranProgressItem(
              id: r.id,
              surahNumber: r.surahNumber,
              surahName: r.surahName,
              ayahFrom: r.ayahFrom,
              ayahTo: r.ayahTo,
              totalAyahs: r.totalAyahs,
              status: MemorizationStatus.fromDbValue(r.status),
              lastRevisedAt: r.lastRevisedAt,
              notes: r.notes,
            ),
          )
          .toList(),
    );
  }

  Future<void> addProgress({
    required String id,
    required int surahNumber,
    required String surahName,
    required int ayahFrom,
    required int ayahTo,
    required int totalAyahs,
    required MemorizationStatus status,
    String notes = '',
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.quranProgress)
        .insert(
          QuranProgressCompanion.insert(
            id: id,
            surahNumber: surahNumber,
            surahName: surahName.trim(),
            ayahFrom: Value(ayahFrom),
            ayahTo: ayahTo,
            totalAyahs: totalAyahs,
            status: Value(status.dbValue),
            lastRevisedAt: Value(utcNow),
            notes: Value(notes.trim()),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> updateProgressStatus({
    required String id,
    required MemorizationStatus status,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.quranProgress)..where((t) => t.id.equals(id))).write(
      QuranProgressCompanion(
        status: Value(status.dbValue),
        lastRevisedAt: Value(utcNow),
        updatedAt: Value(utcNow),
      ),
    );
  }

  Stream<List<QuranRevisionEntry>> watchRevisions() {
    final q = _db.select(_db.quranRevisionLogs)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.logDate)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => QuranRevisionEntry(
              id: r.id,
              logDate: r.logDate,
              surahRange: r.surahRange,
              revisionType: RevisionType.fromDbValue(r.revisionType),
              durationMinutes: r.durationMinutes,
              note: r.note,
            ),
          )
          .toList(),
    );
  }

  Future<void> logRevision({
    required String id,
    required String logDate,
    required String surahRange,
    required RevisionType revisionType,
    required int durationMinutes,
    String? note,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final trimmedNote = note?.trim();
    await _db
        .into(_db.quranRevisionLogs)
        .insert(
          QuranRevisionLogsCompanion.insert(
            id: id,
            logDate: logDate,
            surahRange: surahRange.trim(),
            revisionType: Value(revisionType.dbValue),
            durationMinutes: Value(durationMinutes),
            note: Value(
              trimmedNote == null || trimmedNote.isEmpty ? null : trimmedNote,
            ),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Stream<List<QuranTargetItem>> watchTargets() {
    final q = _db.select(_db.quranTargets)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.targetType)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => QuranTargetItem(
              id: r.id,
              targetType: r.targetType,
              description: r.description,
              dailyAmount: r.dailyAmount,
              unit: r.unit,
              isActive: r.isActive,
            ),
          )
          .toList(),
    );
  }

  Future<void> addTarget({
    required String id,
    required String targetType,
    required String description,
    required int dailyAmount,
    required String unit,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.quranTargets)
        .insert(
          QuranTargetsCompanion.insert(
            id: id,
            targetType: Value(targetType),
            description: description.trim(),
            dailyAmount: Value(dailyAmount),
            unit: Value(unit),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Stream<List<QuranReadingEntry>> watchReadingLogs() {
    final q = _db.select(_db.quranReadingLogs)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.logDate)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => QuranReadingEntry(
              id: r.id,
              logDate: r.logDate,
              startReference: r.startReference,
              endReference: r.endReference,
              pagesRead: r.pagesRead,
              note: r.note,
            ),
          )
          .toList(),
    );
  }

  Future<void> logReading({
    required String id,
    required String logDate,
    required String startReference,
    required String endReference,
    required double pagesRead,
    String? note,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final trimmedNote = note?.trim();
    await _db
        .into(_db.quranReadingLogs)
        .insert(
          QuranReadingLogsCompanion.insert(
            id: id,
            logDate: logDate,
            startReference: startReference.trim(),
            endReference: endReference.trim(),
            pagesRead: Value(pagesRead),
            note: Value(
              trimmedNote == null || trimmedNote.isEmpty ? null : trimmedNote,
            ),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }
}

final quranRepositoryProvider = Provider<DriftQuranRepository>((ref) {
  return DriftQuranRepository(ref.watch(appDatabaseProvider));
});

final quranProgressProvider = StreamProvider<List<QuranProgressItem>>((ref) {
  return ref.watch(quranRepositoryProvider).watchProgress();
});

final quranRevisionsProvider = StreamProvider<List<QuranRevisionEntry>>((ref) {
  return ref.watch(quranRepositoryProvider).watchRevisions();
});

final quranTargetsProvider = StreamProvider<List<QuranTargetItem>>((ref) {
  return ref.watch(quranRepositoryProvider).watchTargets();
});

final quranReadingLogsProvider = StreamProvider<List<QuranReadingEntry>>((ref) {
  return ref.watch(quranRepositoryProvider).watchReadingLogs();
});
