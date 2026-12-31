import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/quran/data/quran_repository.dart';
import 'package:lifeos/features/quran/domain/quran_intelligence.dart';
import 'package:lifeos/features/quran/domain/quran_models.dart';
import 'package:lifeos/features/quran/domain/quran_reference.dart';

void main() {
  late MadinahMushafReference mushaf;

  setUpAll(() {
    final raw = File('assets/data/madinah_mushaf_metadata.json')
        .readAsStringSync();
    mushaf = MadinahMushafReference.parseJson(raw);
  });

  group('MadinahMushafReference verified invariants', () {
    test('covers all 114 Surahs, 6236 verses, 30 Juz, 60 Hizb, 604 pages', () {
      expect(mushaf.surahs.length, 114);
      expect(MadinahMushafReference.totalVerses, 6236);
      expect(mushaf.surahs.fold<int>(0, (a, s) => a + s.verseCount), 6236);
      expect(mushaf.pageSpans.length, 604);
      expect(mushaf.juzSpans.length, 30);
      expect(mushaf.hizbSpans.length, 60);

      // Page 385 starts end of An-Naml (27:89-93) and begins Al-Qasas (28:1-5).
      final p385 = mushaf.spansForPage(385);
      expect(p385.length, 2);
      expect(p385[0].surahNumber, 27);
      expect(p385[0].ayahFrom, 89);
      expect(p385[0].ayahTo, 93);
      expect(p385[1].surahNumber, 28);
      expect(p385[1].ayahFrom, 1);
      expect(p385[1].ayahTo, 5);

      // Page 604 contains Al-Ikhlas (112), Al-Falaq (113), and An-Nas (114).
      final p604 = mushaf.spansForPage(604);
      expect(p604.length, 3);
      expect(p604.map((s) => s.surahNumber).toList(), [112, 113, 114]);

      // Al-Qasas 1–5 maps accurately to page 385, Juz 20, Hizb 39.
      final qasasLoc = mushaf.locateRange(28, 1, 5);
      expect(qasasLoc.startPage, 385);
      expect(qasasLoc.endPage, 385);
      expect(qasasLoc.startJuz, 20);
      expect(qasasLoc.startHizb, 39);
    });
  });

  group('QuranCoverageSnapshot & overlap handling', () {
    test('does not double count overlapping passages and prioritizes reinforcement', () {
      final now = DateTime(2026, 12, 31, 10, 0);
      final passages = [
        const QuranProgressItem(
          id: 'p1',
          surahNumber: 28,
          surahName: 'Al-Qasas',
          ayahFrom: 1,
          ayahTo: 5,
          totalAyahs: 88,
          status: MemorizationStatus.memorized,
          masteryLevel: MasteryLevel.memorized,
          notes: '',
        ),
        const QuranProgressItem(
          id: 'p2',
          surahNumber: 28,
          surahName: 'Al-Qasas',
          ayahFrom: 3,
          ayahTo: 7,
          totalAyahs: 88,
          status: MemorizationStatus.needsRevision,
          masteryLevel: MasteryLevel.needsReinforcement,
          notes: '',
        ),
      ];

      final snap = QuranCoverageSnapshot.build(
        reference: mushaf,
        passages: passages,
        nowLocal: now,
      );

      // Verses 1–2 memorized (2), 3–7 needs reinforcement (5) => 7 unique started verses, NOT 10.
      expect(snap.totalCoverage.memorizedVerses, 2);
      expect(snap.totalCoverage.needsReinforcementVerses, 5);
      expect(snap.totalCoverage.startedVerses, 7);
      expect(snap.stateOfVerse(28, 1), MasteryLevel.memorized);
      expect(snap.stateOfVerse(28, 3), MasteryLevel.needsReinforcement);
      expect(snap.stateOfVerse(28, 8), isNull);
      expect(snap.surahsWithRecords, 1);
      expect(snap.pagesWithMemorized, 1); // p.385
      expect(snap.juzWithMemorized, 1); // Juz 20
      expect(snap.passagesNeedingReinforcement.length, 1);

      final overlaps = QuranScheduler.findOverlaps(
        existing: passages,
        surahNumber: 28,
        ayahFrom: 5,
        ayahTo: 10,
      );
      expect(overlaps.length, 2);
    });
  });

  group('QuranScheduler transparent adaptive intervals', () {
    test('adjusts intervals cleanly per outcome and respects max cap', () {
      const prefs = QuranPreferencesData(
        excellentFactor: 2.0,
        goodFactor: 1.3,
        difficultFactor: 0.7,
        failedIntervalDays: 1,
        maxIntervalDays: 30,
      );
      final reviewed = DateTime.utc(2026, 12, 31, 8, 0);

      final exc = QuranScheduler.computeNext(
        previousIntervalDays: 4,
        outcome: RevisionOutcome.excellent,
        currentMastery: MasteryLevel.memorized,
        prefs: prefs,
        reviewedAtUtc: reviewed,
      );
      expect(exc.newIntervalDays, 8);
      expect(exc.suggestedMastery, MasteryLevel.memorized);

      // Never auto-promotes learning -> memorized purely from an excellent revision.
      final excLearning = QuranScheduler.computeNext(
        previousIntervalDays: 20,
        outcome: RevisionOutcome.excellent,
        currentMastery: MasteryLevel.learning,
        prefs: prefs,
        reviewedAtUtc: reviewed,
      );
      expect(excLearning.newIntervalDays, 30); // capped at maxIntervalDays
      expect(excLearning.suggestedMastery, MasteryLevel.learning);

      final good = QuranScheduler.computeNext(
        previousIntervalDays: 10,
        outcome: RevisionOutcome.good,
        currentMastery: MasteryLevel.memorized,
        prefs: prefs,
        reviewedAtUtc: reviewed,
      );
      expect(good.newIntervalDays, 13);

      final diff = QuranScheduler.computeNext(
        previousIntervalDays: 10,
        outcome: RevisionOutcome.difficult,
        currentMastery: MasteryLevel.memorized,
        prefs: prefs,
        reviewedAtUtc: reviewed,
      );
      expect(diff.newIntervalDays, 7);
      expect(diff.suggestedMastery, MasteryLevel.needsReinforcement);

      final fail = QuranScheduler.computeNext(
        previousIntervalDays: 12,
        outcome: RevisionOutcome.failed,
        currentMastery: MasteryLevel.memorized,
        prefs: prefs,
        reviewedAtUtc: reviewed,
      );
      expect(fail.newIntervalDays, 1);
      expect(fail.suggestedMastery, MasteryLevel.needsReinforcement);
    });
  });

  group('DriftQuranRepository persistence & history safety', () {
    late AppDatabase db;
    late DriftQuranRepository repo;
    const ids = UuidV4Generator();
    final now = DateTime.utc(2026, 12, 31, 9, 0);

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftQuranRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('split, merge, adaptive revision, and soft delete preserve history', () async {
      final p1Id = ids.nextId();
      await repo.addProgress(
        id: p1Id,
        surahNumber: 28,
        surahName: 'Al-Qasas',
        ayahFrom: 1,
        ayahTo: 10,
        totalAyahs: 88,
        status: MemorizationStatus.memorized,
        masteryLevel: MasteryLevel.memorized,
        intervalDays: 2,
        now: now,
      );

      final p1 = (await repo.watchProgress().first).single;
      await repo.splitPassage(
        passage: p1,
        splitAfterAyah: 5,
        newPartId: ids.nextId(),
        now: now,
      );
      var list = await repo.watchProgress().first;
      expect(list.length, 2);
      expect(list[0].ayahFrom, 1);
      expect(list[0].ayahTo, 5);
      expect(list[1].ayahFrom, 6);
      expect(list[1].ayahTo, 10);

      // Record an adaptive revision on the first half.
      await repo.recordAdaptiveRevision(
        historyId: ids.nextId(),
        sessionId: ids.nextId(),
        passage: list[0],
        outcome: RevisionOutcome.excellent,
        durationSeconds: 600,
        mistakesCount: 1,
        notes: 'Solid flow',
        prefs: const QuranPreferencesData(),
        now: now,
      );

      final history = await repo.watchRevisionHistory().first;
      final sessions = await repo.watchSessions().first;
      expect(history.length, 1);
      expect(history.single.newIntervalDays, 4);
      expect(sessions.length, 1);
      expect(sessions.single.sessionType, QuranSessionType.revision);

      // Merge back together — combined range 1..10.
      list = await repo.watchProgress().first;
      await repo.mergePassages(first: list[0], second: list[1], now: now);
      list = await repo.watchProgress().first;
      expect(list.length, 1);
      expect(list.single.ayahFrom, 1);
      expect(list.single.ayahTo, 10);

      // Soft delete the merged passage — historical logs MUST remain intact.
      await repo.softDeletePassage(id: list.single.id, now: now);
      expect(await repo.watchProgress().first, isEmpty);
      expect((await repo.watchRevisionHistory().first).length, 1);
      expect((await repo.watchSessions().first).length, 1);
    });

    test('live timestamp session can be interrupted and finished safely', () async {
      final sid = ids.nextId();
      await repo.logSession(
        id: sid,
        sessionType: QuranSessionType.memorization,
        surahNumber: 23,
        ayahFrom: 1,
        ayahTo: 11,
        startedAt: now,
        endedAt: null,
        durationSeconds: 0,
        status: QuranSessionStatus.active,
        now: now,
      );

      var sessions = await repo.watchSessions().first;
      expect(sessions.single.status, QuranSessionStatus.active);

      await repo.finishActiveSession(
        id: sid,
        endedAt: now.add(const Duration(minutes: 15)),
        durationSeconds: 900,
        status: QuranSessionStatus.interrupted,
        notes: 'Paused for call',
        now: now.add(const Duration(minutes: 15)),
      );

      sessions = await repo.watchSessions().first;
      expect(sessions.single.status, QuranSessionStatus.interrupted);
      expect(sessions.single.durationSeconds, 900);
    });

    test('passage start/completion dates and next revision are editable', () async {
      final pid = ids.nextId();
      await repo.addProgress(
        id: pid,
        surahNumber: 28,
        surahName: 'Al-Qasas',
        ayahFrom: 1,
        ayahTo: 5,
        totalAyahs: 88,
        status: MemorizationStatus.inProgress,
        masteryLevel: MasteryLevel.learning,
        startedAt: DateTime.utc(2026, 12, 20),
        now: now,
      );
      var p = (await repo.watchProgress().first).single;
      expect(p.startedAt!.toUtc(), DateTime.utc(2026, 12, 20));
      expect(p.completedAt, isNull);
      expect(p.nextRevisionAt, isNull);

      await repo.updatePassage(
        id: pid,
        ayahFrom: 1,
        ayahTo: 5,
        masteryLevel: MasteryLevel.memorized,
        startedAt: DateTime.utc(2026, 12, 18),
        completedAt: DateTime.utc(2026, 12, 29),
        notes: 'Completed',
        now: now,
      );
      p = (await repo.watchProgress().first).single;
      expect(p.startedAt!.toUtc(), DateTime.utc(2026, 12, 18));
      expect(p.completedAt!.toUtc(), DateTime.utc(2026, 12, 29));
      expect(p.nextRevisionAt, isNotNull);
      expect(p.masteryLevel, MasteryLevel.memorized);

      await repo.updatePassage(
        id: pid,
        ayahFrom: 1,
        ayahTo: 5,
        masteryLevel: MasteryLevel.learning,
        notes: 'Reopened',
        clearCompletedAt: true,
        clearNextRevision: true,
        now: now,
      );
      p = (await repo.watchProgress().first).single;
      expect(p.completedAt, isNull);
      expect(p.nextRevisionAt, isNull);
      expect(p.masteryLevel, MasteryLevel.learning);
    });

    test('listening sessions link to passages and difficult ranges persist', () async {
      final pid = ids.nextId();
      await repo.addProgress(
        id: pid,
        surahNumber: 28,
        surahName: 'Al-Qasas',
        ayahFrom: 1,
        ayahTo: 5,
        totalAyahs: 88,
        status: MemorizationStatus.memorized,
        masteryLevel: MasteryLevel.memorized,
        now: now,
      );
      final listeningId = ids.nextId();
      await repo.logSession(
        id: listeningId,
        sessionType: QuranSessionType.listening,
        passageId: pid,
        surahNumber: 28,
        ayahFrom: 1,
        ayahTo: 5,
        startedAt: now.subtract(const Duration(minutes: 12)),
        endedAt: now,
        durationSeconds: 720,
        notes: 'Linked listening',
        now: now,
      );
      var sessions = await repo.watchSessions().first;
      expect(sessions.single.passageId, pid);
      expect(sessions.single.sessionType, QuranSessionType.listening);

      await repo.finishActiveSession(
        id: listeningId,
        endedAt: now,
        durationSeconds: 720,
        difficultRange: '28:3–4',
        notes: 'Linked listening',
        now: now,
      );
      sessions = await repo.watchSessions().first;
      expect(sessions.single.difficultRange, '28:3–4');
    });
  });
}
