import 'dart:typed_data';

import 'quran_models.dart';
import 'quran_reference.dart';

/// Coverage summary for any Quran unit (Surah, Juz, Hizb, Page, or entire Mushaf).
class QuranCoverage {
  const QuranCoverage({
    required this.totalVerses,
    required this.memorizedVerses,
    required this.learningVerses,
    required this.needsReinforcementVerses,
    required this.newVerses,
    required this.revisedVerses,
    required this.dueCount,
    required this.overdueCount,
  });

  final int totalVerses;
  final int memorizedVerses;
  final int learningVerses;
  final int needsReinforcementVerses;
  final int newVerses;
  final int revisedVerses;
  final int dueCount;
  final int overdueCount;

  int get startedVerses =>
      memorizedVerses + learningVerses + needsReinforcementVerses + newVerses;

  double get memorizedFraction =>
      totalVerses <= 0 ? 0.0 : (memorizedVerses / totalVerses).clamp(0.0, 1.0);

  double get startedFraction =>
      totalVerses <= 0 ? 0.0 : (startedVerses / totalVerses).clamp(0.0, 1.0);

  MasteryLevel? get dominantState {
    if (needsReinforcementVerses > 0) return MasteryLevel.needsReinforcement;
    if (memorizedVerses >= totalVerses && totalVerses > 0) {
      return MasteryLevel.memorized;
    }
    if (startedVerses > 0) return MasteryLevel.learning;
    return null;
  }

  RevisionState get revisionBadge {
    if (needsReinforcementVerses > 0) return RevisionState.needsReinforcement;
    if (overdueCount > 0) return RevisionState.overdue;
    if (dueCount > 0) return RevisionState.due;
    if (revisedVerses > 0) return RevisionState.upcoming;
    return RevisionState.notScheduled;
  }
}

/// Whole-Quran live coverage projection computed strictly from stored passages.
///
/// Uses a compact 6,236-byte per-verse state array so overlapping passages are
/// never double-counted when calculating Surah, Juz, Hizb, or Page coverage!
class QuranCoverageSnapshot {
  QuranCoverageSnapshot._({
    required this.reference,
    required this.surahCoverage,
    required this.juzCoverage,
    required this.hizbCoverage,
    required this.pageCoverage,
    required this.totalCoverage,
    required this.pagesWithMemorized,
    required this.juzWithMemorized,
    required this.surahsWithRecords,
    required this.passagesNeedingReinforcement,
    required this.duePassages,
    required this.overduePassages,
    required this._verseState,
    required this._verseRevised,
  });

  /// Encoded priority for overlapping passages:
  /// `0 = none`, `1 = new`, `2 = learning`, `3 = memorized`, `4 = needs_reinforcement`.
  final Uint8List _verseState;
  final Uint8List _verseRevised;

  final MadinahMushafReference reference;
  final List<QuranCoverage> surahCoverage;
  final List<QuranCoverage> juzCoverage;
  final List<QuranCoverage> hizbCoverage;
  final List<QuranCoverage> pageCoverage;
  final QuranCoverage totalCoverage;
  final int pagesWithMemorized;
  final int juzWithMemorized;
  final int surahsWithRecords;
  final List<QuranProgressItem> passagesNeedingReinforcement;
  final List<QuranProgressItem> duePassages;
  final List<QuranProgressItem> overduePassages;

  MasteryLevel? stateOfVerse(int surah, int ayah) {
    final code = _verseState[reference.globalIndex(surah, ayah)];
    return switch (code) {
      1 => MasteryLevel.newPassage,
      2 => MasteryLevel.learning,
      3 => MasteryLevel.memorized,
      4 => MasteryLevel.needsReinforcement,
      _ => null,
    };
  }

  bool isVerseRevised(int surah, int ayah) =>
      _verseRevised[reference.globalIndex(surah, ayah)] == 1;

  static QuranCoverageSnapshot build({
    required MadinahMushafReference reference,
    required List<QuranProgressItem> passages,
    required DateTime nowLocal,
  }) {
    final states = Uint8List(MadinahMushafReference.totalVerses);
    final revised = Uint8List(MadinahMushafReference.totalVerses);
    final surahsWithRec = <int>{};
    final needingReinf = <QuranProgressItem>[];
    final due = <QuranProgressItem>[];
    final overdue = <QuranProgressItem>[];

    // Priority keeps reinforcement warnings visible & prevents double counting.
    int priorityOf(MasteryLevel m) => switch (m) {
          MasteryLevel.newPassage => 1,
          MasteryLevel.learning => 2,
          MasteryLevel.memorized => 3,
          MasteryLevel.needsReinforcement => 4,
        };

    for (final p in passages) {
      final sMeta = reference.surahByNumber(p.surahNumber);
      final lo = p.ayahFrom.clamp(1, sMeta.verseCount);
      final hi = p.ayahTo.clamp(lo, sMeta.verseCount);
      final code = priorityOf(p.masteryLevel);
      surahsWithRec.add(p.surahNumber);

      final revState = p.revisionStateAt(nowLocal);
      if (p.masteryLevel == MasteryLevel.needsReinforcement) {
        needingReinf.add(p);
      } else if (revState == RevisionState.overdue) {
        overdue.add(p);
      } else if (revState == RevisionState.due) {
        due.add(p);
      }

      for (int a = lo; a <= hi; a++) {
        final idx = reference.globalIndex(p.surahNumber, a);
        if (code > states[idx]) states[idx] = code;
        if (p.revisionCount > 0) revised[idx] = 1;
      }
    }

    // Track per-surah/juz/hizb/page due & overdue counts from passages.
    final surahDue = List<int>.filled(115, 0);
    final surahOverdue = List<int>.filled(115, 0);
    final juzDue = List<int>.filled(31, 0);
    final juzOverdue = List<int>.filled(31, 0);
    final hizbDue = List<int>.filled(61, 0);
    final hizbOverdue = List<int>.filled(61, 0);
    final pageDue = List<int>.filled(605, 0);
    final pageOverdue = List<int>.filled(605, 0);

    void markSchedule(List<QuranProgressItem> list, {required bool isOverdue}) {
      for (final p in list) {
        final loc = reference.locateRange(p.surahNumber, p.ayahFrom, p.ayahTo);
        if (isOverdue) {
          surahOverdue[p.surahNumber]++;
        } else {
          surahDue[p.surahNumber]++;
        }
        for (int j = loc.startJuz; j <= loc.endJuz; j++) {
          if (isOverdue) {
            juzOverdue[j]++;
          } else {
            juzDue[j]++;
          }
        }
        for (int h = loc.startHizb; h <= loc.endHizb; h++) {
          if (isOverdue) {
            hizbOverdue[h]++;
          } else {
            hizbDue[h]++;
          }
        }
        for (int pg = loc.startPage; pg <= loc.endPage; pg++) {
          if (isOverdue) {
            pageOverdue[pg]++;
          } else {
            pageDue[pg]++;
          }
        }
      }
    }

    markSchedule(due, isOverdue: false);
    markSchedule(overdue, isOverdue: true);

    QuranCoverage calcSpans(List<VerseSpan> spans, int d, int o) {
      var tot = 0, mem = 0, lrn = 0, rnf = 0, nw = 0, rev = 0;
      for (final sp in spans) {
        for (int a = sp.ayahFrom; a <= sp.ayahTo; a++) {
          final idx = reference.globalIndex(sp.surahNumber, a);
          tot++;
          switch (states[idx]) {
            case 1:
              nw++;
            case 2:
              lrn++;
            case 3:
              mem++;
            case 4:
              rnf++;
          }
          if (revised[idx] == 1) rev++;
        }
      }
      return QuranCoverage(
        totalVerses: tot,
        memorizedVerses: mem,
        learningVerses: lrn,
        needsReinforcementVerses: rnf,
        newVerses: nw,
        revisedVerses: rev,
        dueCount: d,
        overdueCount: o,
      );
    }

    final surahCov = [
      for (final s in reference.surahs)
        calcSpans(
          [VerseSpan(surahNumber: s.number, ayahFrom: 1, ayahTo: s.verseCount)],
          surahDue[s.number],
          surahOverdue[s.number],
        ),
    ];
    final juzCov = [
      for (int j = 1; j <= 30; j++)
        calcSpans(reference.spansForJuz(j), juzDue[j], juzOverdue[j]),
    ];
    final hizbCov = [
      for (int h = 1; h <= 60; h++)
        calcSpans(reference.spansForHizb(h), hizbDue[h], hizbOverdue[h]),
    ];
    final pageCov = [
      for (int p = 1; p <= 604; p++)
        calcSpans(reference.spansForPage(p), pageDue[p], pageOverdue[p]),
    ];

    var tMem = 0, tLrn = 0, tRnf = 0, tNew = 0, tRev = 0;
    for (int i = 0; i < states.length; i++) {
      switch (states[i]) {
        case 1:
          tNew++;
        case 2:
          tLrn++;
        case 3:
          tMem++;
        case 4:
          tRnf++;
      }
      if (revised[i] == 1) tRev++;
    }

    return QuranCoverageSnapshot._(
      reference: reference,
      verseState: states,
      verseRevised: revised,
      surahCoverage: surahCov,
      juzCoverage: juzCov,
      hizbCoverage: hizbCov,
      pageCoverage: pageCov,
      totalCoverage: QuranCoverage(
        totalVerses: MadinahMushafReference.totalVerses,
        memorizedVerses: tMem,
        learningVerses: tLrn,
        needsReinforcementVerses: tRnf,
        newVerses: tNew,
        revisedVerses: tRev,
        dueCount: due.length,
        overdueCount: overdue.length,
      ),
      pagesWithMemorized:
          pageCov.where((c) => c.memorizedVerses > 0).length,
      juzWithMemorized:
          juzCov.where((c) => c.memorizedVerses > 0).length,
      surahsWithRecords: surahsWithRec.length,
      passagesNeedingReinforcement: needingReinf,
      duePassages: due,
      overduePassages: overdue,
    );
  }
}

/// Pure-Dart helper for overlap detection & transparent adaptive revision scheduling.
final class QuranScheduler {
  QuranScheduler._();

  /// Returns existing passages within the same Surah that overlap `[ayahFrom, ayahTo]`.
  static List<QuranProgressItem> findOverlaps({
    required List<QuranProgressItem> existing,
    required int surahNumber,
    required int ayahFrom,
    required int ayahTo,
    String? excludeId,
  }) {
    return existing
        .where(
          (p) =>
              p.id != excludeId &&
              p.surahNumber == surahNumber &&
              p.ayahFrom <= ayahTo &&
              p.ayahTo >= ayahFrom,
        )
        .toList(growable: false);
  }

  /// Computes the next revision interval & date transparently from [outcome].
  ///
  /// Never automatically upgrades mastery level to "mastered" solely because
  /// time has passed; `failed` and `difficult` mark passages as needing
  /// reinforcement when appropriate.
  static ({int newIntervalDays, DateTime nextRevisionAt, MasteryLevel suggestedMastery})
      computeNext({
    required int previousIntervalDays,
    required RevisionOutcome outcome,
    required MasteryLevel currentMastery,
    required QuranPreferencesData prefs,
    required DateTime reviewedAtUtc,
  }) {
    final prev = previousIntervalDays.clamp(1, prefs.maxIntervalDays);
    int nextDays;
    MasteryLevel suggested = currentMastery;

    switch (outcome) {
      case RevisionOutcome.excellent:
        nextDays = (prev * prefs.excellentFactor).round().clamp(
              prev + 1,
              prefs.maxIntervalDays,
            );
        if (currentMastery == MasteryLevel.needsReinforcement) {
          suggested = MasteryLevel.memorized;
        }
      case RevisionOutcome.good:
        nextDays = (prev * prefs.goodFactor).round().clamp(
              prev,
              prefs.maxIntervalDays,
            );
      case RevisionOutcome.difficult:
        nextDays = (prev * prefs.difficultFactor).round().clamp(
              1,
              prefs.maxIntervalDays,
            );
        suggested = MasteryLevel.needsReinforcement;
      case RevisionOutcome.failed:
        nextDays = prefs.failedIntervalDays.clamp(1, prefs.maxIntervalDays);
        suggested = MasteryLevel.needsReinforcement;
    }

    final baseLocal = reviewedAtUtc.toLocal();
    final nextLocal = DateTime(
      baseLocal.year,
      baseLocal.month,
      baseLocal.day + nextDays,
      baseLocal.hour,
      baseLocal.minute,
    );
    return (
      newIntervalDays: nextDays,
      nextRevisionAt: nextLocal.toUtc(),
      suggestedMastery: suggested,
    );
  }
}
