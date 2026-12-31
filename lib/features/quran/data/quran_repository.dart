import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../domain/quran_intelligence.dart';
import '../domain/quran_models.dart';
import '../domain/quran_reference.dart';

class DriftQuranRepository {
  DriftQuranRepository(this._db);

  final AppDatabase _db;

  // ── Memorization passages (quran_progress) ───────────────────────────────

  Stream<List<QuranProgressItem>> watchProgress() {
    final q = _db.select(_db.quranProgress)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.surahNumber),
        (t) => OrderingTerm.asc(t.ayahFrom),
      ]);
    return q.watch().map((rows) => rows.map(_mapProgress).toList());
  }

  Future<void> addProgress({
    required String id,
    required int surahNumber,
    required String surahName,
    required int ayahFrom,
    required int ayahTo,
    required int totalAyahs,
    required MemorizationStatus status,
    MasteryLevel? masteryLevel,
    String notes = '',
    DateTime? startedAt,
    DateTime? completedAt,
    DateTime? nextRevisionAt,
    int intervalDays = 1,
    String edition = 'madinah_hafs_asim',
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final mastery = masteryLevel ??
        switch (status) {
          MemorizationStatus.memorized => MasteryLevel.memorized,
          MemorizationStatus.needsRevision => MasteryLevel.needsReinforcement,
          MemorizationStatus.inProgress => MasteryLevel.learning,
        };
    final effectiveCompleted = completedAt ??
        (mastery == MasteryLevel.memorized ? utcNow : null);
    final effectiveNext = nextRevisionAt ??
        (mastery == MasteryLevel.memorized
            ? utcNow.add(Duration(days: intervalDays))
            : null);

    await _db.into(_db.quranProgress).insert(
          QuranProgressCompanion.insert(
            id: id,
            surahNumber: surahNumber,
            surahName: surahName.trim(),
            ayahFrom: Value(ayahFrom),
            ayahTo: ayahTo,
            totalAyahs: totalAyahs,
            status: Value(status.dbValue),
            masteryLevel: Value(mastery.dbValue),
            edition: Value(edition),
            startedAt: Value(startedAt?.toUtc() ?? utcNow),
            completedAt: Value(effectiveCompleted?.toUtc()),
            lastRevisedAt: Value(
              mastery == MasteryLevel.memorized ? utcNow : null,
            ),
            nextRevisionAt: Value(effectiveNext?.toUtc()),
            intervalDays: Value(intervalDays),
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
    final mastery = switch (status) {
      MemorizationStatus.memorized => MasteryLevel.memorized,
      MemorizationStatus.needsRevision => MasteryLevel.needsReinforcement,
      MemorizationStatus.inProgress => MasteryLevel.learning,
    };
    await (_db.update(_db.quranProgress)..where((t) => t.id.equals(id))).write(
      QuranProgressCompanion(
        status: Value(status.dbValue),
        masteryLevel: Value(mastery.dbValue),
        completedAt: mastery == MasteryLevel.memorized
            ? Value(utcNow)
            : const Value.absent(),
        lastRevisedAt: Value(utcNow),
        updatedAt: Value(utcNow),
      ),
    );
  }

  Future<void> updatePassage({
    required String id,
    required int ayahFrom,
    required int ayahTo,
    required MasteryLevel masteryLevel,
    required String notes,
    DateTime? startedAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? nextRevisionAt,
    bool clearNextRevision = false,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final existing = await (_db.select(_db.quranProgress)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    final effectiveCompleted = clearCompletedAt
        ? null
        : completedAt?.toUtc() ??
            (masteryLevel == MasteryLevel.memorized
                ? existing?.completedAt ?? utcNow
                : null);
    final effectiveNext = clearNextRevision
        ? null
        : nextRevisionAt?.toUtc() ??
            (masteryLevel == MasteryLevel.memorized
                ? existing?.nextRevisionAt ??
                    utcNow.add(Duration(days: existing?.intervalDays ?? 1))
                : (masteryLevel == MasteryLevel.needsReinforcement
                    ? existing?.nextRevisionAt
                    : null));

    await (_db.update(_db.quranProgress)..where((t) => t.id.equals(id))).write(
      QuranProgressCompanion(
        ayahFrom: Value(ayahFrom),
        ayahTo: Value(ayahTo),
        status: Value(masteryLevel.toLegacyStatus().dbValue),
        masteryLevel: Value(masteryLevel.dbValue),
        startedAt: startedAt != null ? Value(startedAt.toUtc()) : const Value.absent(),
        completedAt: Value(effectiveCompleted),
        nextRevisionAt: Value(effectiveNext),
        notes: Value(notes.trim()),
        updatedAt: Value(utcNow),
      ),
    );
  }

  Future<void> softDeletePassage({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    // Never delete historical revision or session records.
    await (_db.update(_db.quranProgress)..where((t) => t.id.equals(id))).write(
      QuranProgressCompanion(
        deletedAt: Value(utcNow),
        updatedAt: Value(utcNow),
      ),
    );
  }

  /// Splits [passage] into `[ayahFrom..splitAfterAyah]` and
  /// `[splitAfterAyah+1..ayahTo]` while preserving revision history on the first half.
  Future<void> splitPassage({
    required QuranProgressItem passage,
    required int splitAfterAyah,
    required String newPartId,
    required DateTime now,
  }) async {
    if (splitAfterAyah < passage.ayahFrom || splitAfterAyah >= passage.ayahTo) {
      return;
    }
    final utcNow = now.toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.quranProgress)
            ..where((t) => t.id.equals(passage.id)))
          .write(
        QuranProgressCompanion(
          ayahTo: Value(splitAfterAyah),
          updatedAt: Value(utcNow),
        ),
      );
      await addProgress(
        id: newPartId,
        surahNumber: passage.surahNumber,
        surahName: passage.surahName,
        ayahFrom: splitAfterAyah + 1,
        ayahTo: passage.ayahTo,
        totalAyahs: passage.totalAyahs,
        status: passage.status,
        masteryLevel: passage.masteryLevel,
        notes: passage.notes,
        startedAt: passage.startedAt,
        completedAt: passage.completedAt,
        nextRevisionAt: passage.nextRevisionAt,
        intervalDays: passage.intervalDays,
        edition: passage.edition,
        now: utcNow,
      );
    });
  }

  /// Merges [second] into [first] (same Surah), combining notes and soft-deleting [second]
  /// so no historical revision logs are ever lost.
  Future<void> mergePassages({
    required QuranProgressItem first,
    required QuranProgressItem second,
    required DateTime now,
  }) async {
    if (first.surahNumber != second.surahNumber || first.id == second.id) return;
    final utcNow = now.toUtc();
    final minFrom = first.ayahFrom < second.ayahFrom ? first.ayahFrom : second.ayahFrom;
    final maxTo = first.ayahTo > second.ayahTo ? first.ayahTo : second.ayahTo;
    final mergedNotes = [first.notes, second.notes]
        .where((s) => s.trim().isNotEmpty)
        .join(' | ');
    final needsReinforce =
        first.masteryLevel == MasteryLevel.needsReinforcement ||
        second.masteryLevel == MasteryLevel.needsReinforcement;
    final mergedMastery = needsReinforce
        ? MasteryLevel.needsReinforcement
        : (first.masteryLevel == MasteryLevel.memorized &&
                second.masteryLevel == MasteryLevel.memorized
              ? MasteryLevel.memorized
              : MasteryLevel.learning);

    await _db.transaction(() async {
      await (_db.update(_db.quranProgress)
            ..where((t) => t.id.equals(first.id)))
          .write(
        QuranProgressCompanion(
          ayahFrom: Value(minFrom),
          ayahTo: Value(maxTo),
          masteryLevel: Value(mergedMastery.dbValue),
          status: Value(mergedMastery.toLegacyStatus().dbValue),
          revisionCount: Value(first.revisionCount + second.revisionCount),
          notes: Value(mergedNotes),
          updatedAt: Value(utcNow),
        ),
      );
      await softDeletePassage(id: second.id, now: utcNow);
    });
  }

  // ── Adaptive Revision History ────────────────────────────────────────────

  Stream<List<QuranRevisionHistoryItem>> watchRevisionHistory({
    String? passageId,
  }) {
    final q = _db.select(_db.quranRevisionHistory)
      ..where((t) =>
          t.deletedAt.isNull() &
          (passageId != null
              ? t.passageId.equals(passageId)
              : const Constant(true)))
      ..orderBy([(t) => OrderingTerm.desc(t.reviewedAt)]);
    return q.watch().map((rows) => rows.map(_mapRevHistory).toList());
  }

  Future<void> recordAdaptiveRevision({
    required String historyId,
    required String sessionId,
    required QuranProgressItem passage,
    required RevisionOutcome outcome,
    required int durationSeconds,
    int mistakesCount = 0,
    String? difficultRange,
    String notes = '',
    DateTime? manualNextRevisionAt,
    required QuranPreferencesData prefs,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final sched = QuranScheduler.computeNext(
      previousIntervalDays: passage.intervalDays,
      outcome: outcome,
      currentMastery: passage.masteryLevel,
      prefs: prefs,
      reviewedAtUtc: utcNow,
    );
    final effectiveNext = manualNextRevisionAt?.toUtc() ?? sched.nextRevisionAt;
    final cleanDiff = difficultRange?.trim();

    await _db.transaction(() async {
      await _db.into(_db.quranSessions).insert(
            QuranSessionsCompanion.insert(
              id: sessionId,
              passageId: Value(passage.id),
              sessionType: QuranSessionType.revision.dbValue,
              surahNumber: Value(passage.surahNumber),
              ayahFrom: Value(passage.ayahFrom),
              ayahTo: Value(passage.ayahTo),
              startedAt: utcNow.subtract(Duration(seconds: durationSeconds)),
              endedAt: Value(utcNow),
              durationSeconds: Value(durationSeconds),
              status: Value(QuranSessionStatus.completed.dbValue),
              outcome: Value(outcome.dbValue),
              mistakesCount: Value(mistakesCount),
              difficultRange: Value(
                cleanDiff == null || cleanDiff.isEmpty ? null : cleanDiff,
              ),
              notes: Value(notes.trim()),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await _db.into(_db.quranRevisionHistory).insert(
            QuranRevisionHistoryCompanion.insert(
              id: historyId,
              passageId: passage.id,
              sessionId: Value(sessionId),
              reviewedAt: utcNow,
              outcome: outcome.dbValue,
              mistakesCount: Value(mistakesCount),
              difficultRange: Value(
                cleanDiff == null || cleanDiff.isEmpty ? null : cleanDiff,
              ),
              durationSeconds: Value(durationSeconds),
              previousIntervalDays: Value(passage.intervalDays),
              newIntervalDays: Value(sched.newIntervalDays),
              scheduledNextAt: effectiveNext,
              notes: Value(notes.trim()),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await (_db.update(_db.quranProgress)
            ..where((t) => t.id.equals(passage.id)))
          .write(
        QuranProgressCompanion(
          lastRevisedAt: Value(utcNow),
          nextRevisionAt: Value(effectiveNext),
          intervalDays: Value(sched.newIntervalDays),
          revisionCount: Value(passage.revisionCount + 1),
          masteryLevel: Value(sched.suggestedMastery.dbValue),
          status: Value(sched.suggestedMastery.toLegacyStatus().dbValue),
          updatedAt: Value(utcNow),
        ),
      );
    });
  }

  // ── Unified Quran Sessions ───────────────────────────────────────────────

  Stream<List<QuranSessionItem>> watchSessions({int limit = 250}) {
    final q = _db.select(_db.quranSessions)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
      ..limit(limit);
    return q.watch().map((rows) => rows.map(_mapSession).toList());
  }

  Future<void> logSession({
    required String id,
    required QuranSessionType sessionType,
    String? passageId,
    int? surahNumber,
    int? ayahFrom,
    int? ayahTo,
    required DateTime startedAt,
    DateTime? endedAt,
    required int durationSeconds,
    QuranSessionStatus status = QuranSessionStatus.completed,
    RevisionOutcome? outcome,
    int mistakesCount = 0,
    String? difficultRange,
    String notes = '',
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final cleanDiff = difficultRange?.trim();
    await _db.into(_db.quranSessions).insert(
          QuranSessionsCompanion.insert(
            id: id,
            passageId: Value(passageId),
            sessionType: sessionType.dbValue,
            surahNumber: Value(surahNumber),
            ayahFrom: Value(ayahFrom),
            ayahTo: Value(ayahTo),
            startedAt: startedAt.toUtc(),
            endedAt: Value(endedAt?.toUtc() ?? utcNow),
            durationSeconds: Value(durationSeconds),
            status: Value(status.dbValue),
            outcome: Value(outcome?.dbValue),
            mistakesCount: Value(mistakesCount),
            difficultRange: Value(
              cleanDiff == null || cleanDiff.isEmpty ? null : cleanDiff,
            ),
            notes: Value(notes.trim()),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> finishActiveSession({
    required String id,
    required DateTime endedAt,
    required int durationSeconds,
    RevisionOutcome? outcome,
    int mistakesCount = 0,
    String? difficultRange,
    String notes = '',
    QuranSessionStatus status = QuranSessionStatus.completed,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final cleanDiff = difficultRange?.trim();
    await (_db.update(_db.quranSessions)..where((t) => t.id.equals(id))).write(
      QuranSessionsCompanion(
        endedAt: Value(endedAt.toUtc()),
        durationSeconds: Value(durationSeconds),
        status: Value(status.dbValue),
        outcome: outcome != null ? Value(outcome.dbValue) : const Value.absent(),
        mistakesCount: Value(mistakesCount),
        difficultRange: cleanDiff == null || cleanDiff.isEmpty
            ? const Value.absent()
            : Value(cleanDiff),
        notes: Value(notes.trim()),
        updatedAt: Value(utcNow),
      ),
    );
  }

  // ── Preferences ──────────────────────────────────────────────────────────

  Stream<QuranPreferencesData> watchPreferences() {
    final q = _db.select(_db.quranPreferences)
      ..where((t) => t.deletedAt.isNull())
      ..limit(1);
    return q.watchSingleOrNull().map((row) {
      if (row == null) return const QuranPreferencesData();
      return QuranPreferencesData(
        mushafEdition: row.mushafEdition,
        excellentFactor: row.excellentFactor,
        goodFactor: row.goodFactor,
        difficultFactor: row.difficultFactor,
        failedIntervalDays: row.failedIntervalDays,
        initialIntervalDays: row.initialIntervalDays,
        maxIntervalDays: row.maxIntervalDays,
      );
    });
  }

  Future<void> savePreferences({
    required String id,
    required QuranPreferencesData prefs,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final existing = await (_db.select(_db.quranPreferences)
          ..where((t) => t.deletedAt.isNull())
          ..limit(1))
        .getSingleOrNull();
    if (existing == null) {
      await _db.into(_db.quranPreferences).insert(
            QuranPreferencesCompanion.insert(
              id: id,
              mushafEdition: Value(prefs.mushafEdition),
              excellentFactor: Value(prefs.excellentFactor),
              goodFactor: Value(prefs.goodFactor),
              difficultFactor: Value(prefs.difficultFactor),
              failedIntervalDays: Value(prefs.failedIntervalDays),
              initialIntervalDays: Value(prefs.initialIntervalDays),
              maxIntervalDays: Value(prefs.maxIntervalDays),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    } else {
      await (_db.update(_db.quranPreferences)
            ..where((t) => t.id.equals(existing.id)))
          .write(
        QuranPreferencesCompanion(
          mushafEdition: Value(prefs.mushafEdition),
          excellentFactor: Value(prefs.excellentFactor),
          goodFactor: Value(prefs.goodFactor),
          difficultFactor: Value(prefs.difficultFactor),
          failedIntervalDays: Value(prefs.failedIntervalDays),
          initialIntervalDays: Value(prefs.initialIntervalDays),
          maxIntervalDays: Value(prefs.maxIntervalDays),
          updatedAt: Value(utcNow),
        ),
      );
    }
  }

  // ── Legacy-compatible Revision Logs / Targets / Reading Logs ─────────────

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
    await _db.into(_db.quranRevisionLogs).insert(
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
    await _db.into(_db.quranTargets).insert(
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
    await _db.into(_db.quranReadingLogs).insert(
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

  QuranProgressItem _mapProgress(QuranProgressRow r) => QuranProgressItem(
        id: r.id,
        surahNumber: r.surahNumber,
        surahName: r.surahName,
        ayahFrom: r.ayahFrom,
        ayahTo: r.ayahTo,
        totalAyahs: r.totalAyahs,
        status: MemorizationStatus.fromDbValue(r.status),
        masteryLevel: MasteryLevel.fromDbValue(r.masteryLevel),
        edition: r.edition,
        startedAt: r.startedAt,
        completedAt: r.completedAt,
        lastRevisedAt: r.lastRevisedAt,
        nextRevisionAt: r.nextRevisionAt,
        intervalDays: r.intervalDays,
        revisionCount: r.revisionCount,
        notes: r.notes,
      );

  QuranSessionItem _mapSession(QuranSessionRow r) => QuranSessionItem(
        id: r.id,
        passageId: r.passageId,
        sessionType: QuranSessionType.fromDbValue(r.sessionType),
        surahNumber: r.surahNumber,
        ayahFrom: r.ayahFrom,
        ayahTo: r.ayahTo,
        startedAt: r.startedAt,
        endedAt: r.endedAt,
        durationSeconds: r.durationSeconds,
        status: QuranSessionStatus.fromDbValue(r.status),
        outcome:
            r.outcome == null ? null : RevisionOutcome.fromDbValue(r.outcome!),
        mistakesCount: r.mistakesCount,
        difficultRange: r.difficultRange,
        notes: r.notes,
      );

  QuranRevisionHistoryItem _mapRevHistory(QuranRevisionHistoryRow r) =>
      QuranRevisionHistoryItem(
        id: r.id,
        passageId: r.passageId,
        sessionId: r.sessionId,
        reviewedAt: r.reviewedAt,
        outcome: RevisionOutcome.fromDbValue(r.outcome),
        mistakesCount: r.mistakesCount,
        difficultRange: r.difficultRange,
        durationSeconds: r.durationSeconds,
        previousIntervalDays: r.previousIntervalDays,
        newIntervalDays: r.newIntervalDays,
        scheduledNextAt: r.scheduledNextAt,
        notes: r.notes,
      );
}

final quranRepositoryProvider = Provider<DriftQuranRepository>((ref) {
  return DriftQuranRepository(ref.watch(appDatabaseProvider));
});

final quranReferenceProvider = FutureProvider<MadinahMushafReference>((ref) {
  return MadinahMushafReference.loadFromAssets();
});

final quranProgressProvider = StreamProvider<List<QuranProgressItem>>((ref) {
  return ref.watch(quranRepositoryProvider).watchProgress();
});

final quranSessionsProvider = StreamProvider<List<QuranSessionItem>>((ref) {
  return ref.watch(quranRepositoryProvider).watchSessions();
});

final quranRevisionHistoryProvider =
    StreamProvider<List<QuranRevisionHistoryItem>>((ref) {
  return ref.watch(quranRepositoryProvider).watchRevisionHistory();
});

final quranPreferencesProvider = StreamProvider<QuranPreferencesData>((ref) {
  return ref.watch(quranRepositoryProvider).watchPreferences();
});

final quranCoverageSnapshotProvider = Provider<QuranCoverageSnapshot?>((ref) {
  final mushaf = ref.watch(quranReferenceProvider).value;
  if (mushaf == null) return null;
  final passages = ref.watch(quranProgressProvider).value ?? const [];
  final now = ref.watch(clockProvider).nowUtc().toLocal();
  return QuranCoverageSnapshot.build(
    reference: mushaf,
    passages: passages,
    nowLocal: now,
  );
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
