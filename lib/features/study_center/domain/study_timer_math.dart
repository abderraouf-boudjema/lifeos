import '../../../core/utils/date_key.dart';
import 'study_models.dart';

/// Pure, deterministic timestamp-based timer calculation engine.
///
/// Guarantees:
/// - Never depends on an incrementing counter (immune to background throttling
///   or app restart/termination).
/// - Always separates active study seconds from break seconds.
/// - Prevents duplicate accumulation across pause/resume transitions.
final class StudyTimerMath {
  StudyTimerMath._();

  /// Computes live accumulated study seconds for [session] at [nowUtc].
  static int liveStudySeconds(StudyCenterSession session, DateTime nowUtc) {
    var total = session.actualStudySeconds;
    if (session.status == StudySessionStatus.active &&
        session.phaseStartedAt != null) {
      final delta =
          nowUtc.toUtc().difference(session.phaseStartedAt!.toUtc()).inSeconds;
      if (delta > 0) {
        total += delta;
      }
    }
    return total < 0 ? 0 : total;
  }

  /// Computes live accumulated break seconds for [session] at [nowUtc].
  static int liveBreakSeconds(StudyCenterSession session, DateTime nowUtc) {
    var total = session.breakSeconds;
    if (session.status.isBreak && session.phaseStartedAt != null) {
      final delta =
          nowUtc.toUtc().difference(session.phaseStartedAt!.toUtc()).inSeconds;
      if (delta > 0) {
        total += delta;
      }
    }
    return total < 0 ? 0 : total;
  }

  /// Elapsed seconds inside the currently active phase (`active` or break).
  static int currentPhaseElapsedSeconds(
    StudyCenterSession session,
    DateTime nowUtc,
  ) {
    if (session.phaseStartedAt == null) return 0;
    if (session.status == StudySessionStatus.paused ||
        session.status == StudySessionStatus.completed ||
        session.status == StudySessionStatus.cancelled) {
      return 0;
    }
    final delta =
        nowUtc.toUtc().difference(session.phaseStartedAt!.toUtc()).inSeconds;
    return delta < 0 ? 0 : delta;
  }

  /// Remaining seconds for Pomodoro countdown phases (`plannedPhaseSeconds > 0`).
  static int remainingPhaseSeconds(
    StudyCenterSession session,
    DateTime nowUtc,
  ) {
    if (session.plannedPhaseSeconds <= 0) return 0;
    final elapsed = currentPhaseElapsedSeconds(session, nowUtc);
    final rem = session.plannedPhaseSeconds - elapsed;
    return rem < 0 ? 0 : rem;
  }

  /// Converts exact active study seconds to legacy integer `durationMinutes`
  /// for backward compatibility with Academic & Dashboard summaries.
  static int toDisplayMinutes(int studySeconds) {
    if (studySeconds <= 0) return 0;
    if (studySeconds < 60) return 1;
    return (studySeconds / 60).round();
  }

  /// Safe elapsed seconds credited when finishing/advancing a phase.
  /// Caps Pomodoro phases to [StudyCenterSession.plannedPhaseSeconds] so
  /// closing the app overnight never fabricates study or break hours.
  static int phaseCreditSeconds(
    StudyCenterSession session,
    DateTime nowUtc, {
    bool capToPlanned = true,
  }) {
    final elapsed = currentPhaseElapsedSeconds(session, nowUtc);
    if (capToPlanned &&
        session.timerMode == StudyTimerMode.pomodoro &&
        session.plannedPhaseSeconds > 0 &&
        elapsed > session.plannedPhaseSeconds) {
      return session.plannedPhaseSeconds;
    }
    return elapsed;
  }

  /// True when a Pomodoro active/break phase has reached or passed its target.
  static bool isPomodoroPhaseDue(StudyCenterSession session, DateTime nowUtc) {
    if (session.timerMode != StudyTimerMode.pomodoro) return false;
    if (session.plannedPhaseSeconds <= 0) return false;
    if (session.status != StudySessionStatus.active &&
        !session.status.isBreak) {
      return false;
    }
    return currentPhaseElapsedSeconds(session, nowUtc) >=
        session.plannedPhaseSeconds;
  }

  /// Computes next Pomodoro phase when transitioning from the current phase.
  static ({
    StudySessionStatus nextStatus,
    int plannedSeconds,
    int nextCompletedRounds,
    int nextRound,
  }) nextPomodoroTransition({
    required StudyCenterSession session,
    required StudyPreferencesItem prefs,
    StudySessionStatus? effectiveStatus,
  }) {
    final roundsBeforeLong =
        prefs.pomodoroRoundsBeforeLongBreak < 1 ? 4 : prefs.pomodoroRoundsBeforeLongBreak;
    final currentStatus = effectiveStatus ?? session.status;

    if (currentStatus == StudySessionStatus.active) {
      final completed = session.completedRounds + 1;
      final isLong = completed % roundsBeforeLong == 0;
      return (
        nextStatus:
            isLong ? StudySessionStatus.breakLong : StudySessionStatus.breakShort,
        plannedSeconds:
            (isLong ? prefs.pomodoroLongBreakMinutes : prefs.pomodoroShortBreakMinutes) *
                60,
        nextCompletedRounds: completed,
        nextRound: session.pomodoroRound,
      );
    }

    // Returning from any break starts the next study round.
    return (
      nextStatus: StudySessionStatus.active,
      plannedSeconds: prefs.pomodoroStudyMinutes * 60,
      nextCompletedRounds: session.completedRounds,
      nextRound: session.pomodoroRound + 1,
    );
  }

  /// Human-readable `HH:MM:SS` or `MM:SS` duration formatter.
  static String formatDuration(int totalSeconds, {bool forceHours = false}) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final h = clamped ~/ 3600;
    final m = (clamped % 3600) ~/ 60;
    final s = clamped % 60;
    if (h > 0 || forceHours) {
      return '${h.toString().padLeft(2, '0')}:'
          '${m.toString().padLeft(2, '0')}:'
          '${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// Compact readable duration summary (`2h 15m`, `45m`, `<1m`, `0m`).
  static String formatCompact(int totalSeconds) {
    if (totalSeconds <= 0) return '0m';
    if (totalSeconds < 60) return '${totalSeconds}s';
    final totalMin = (totalSeconds / 60).round();
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  /// Computes exact production statistics directly from stored sessions.
  static StudyStatsSnapshot computeStats({
    required List<StudyCenterSession> sessions,
    required List<StudySubjectItem> subjects,
    required DateTime todayLocal,
  }) {
    final completed = sessions
        .where((s) => s.status == StudySessionStatus.completed)
        .toList(growable: false);

    final today = dateOnly(todayLocal);
    final todayKey = formatDateKey(today);
    final weekStart = today.subtract(const Duration(days: 6));
    final monthStart = DateTime(today.year, today.month, 1);

    final subjectColorById = <String, String>{
      for (final s in subjects) s.id: s.colorHex,
    };
    final subjectColorByName = <String, String>{
      for (final s in subjects) s.name.toLowerCase(): s.colorHex,
    };

    var todaySec = 0;
    var weekSec = 0;
    var monthSec = 0;
    var totalSec = 0;

    final bySubjectSec = <String, int>{};
    final bySubjectCount = <String, int>{};
    final bySubjectColor = <String, String>{};
    final byDateSec = <String, int>{};
    final byDateCount = <String, int>{};

    for (final s in completed) {
      final sec = s.effectiveStudySeconds;
      final localDay = dateOnly(s.startedAt.toLocal());
      final key = formatDateKey(localDay);

      totalSec += sec;
      if (key == todayKey) todaySec += sec;
      if (!localDay.isBefore(weekStart) && !localDay.isAfter(today)) {
        weekSec += sec;
      }
      if (!localDay.isBefore(monthStart) && !localDay.isAfter(today)) {
        monthSec += sec;
      }

      byDateSec[key] = (byDateSec[key] ?? 0) + sec;
      byDateCount[key] = (byDateCount[key] ?? 0) + 1;

      final label = s.subject.trim().isEmpty ? 'General' : s.subject.trim();
      bySubjectSec[label] = (bySubjectSec[label] ?? 0) + sec;
      bySubjectCount[label] = (bySubjectCount[label] ?? 0) + 1;
      bySubjectColor.putIfAbsent(
        label,
        () =>
            (s.subjectId != null ? subjectColorById[s.subjectId!] : null) ??
            subjectColorByName[label.toLowerCase()] ??
            '#6E72EE',
      );
    }

    final last14 = <StudyDailyBucket>[];
    for (int offset = 13; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final key = formatDateKey(day);
      last14.add(
        StudyDailyBucket(
          date: day,
          studySeconds: byDateSec[key] ?? 0,
          sessionCount: byDateCount[key] ?? 0,
        ),
      );
    }

    final distribution = bySubjectSec.entries
        .map(
          (e) => StudySubjectBreakdown(
            subjectName: e.key,
            colorHex: bySubjectColor[e.key] ?? '#6E72EE',
            studySeconds: e.value,
            sessionCount: bySubjectCount[e.key] ?? 0,
            share: totalSec <= 0 ? 0.0 : e.value / totalSec,
          ),
        )
        .toList()
      ..sort((a, b) => b.studySeconds.compareTo(a.studySeconds));

    return StudyStatsSnapshot(
      todaySeconds: todaySec,
      weekSeconds: weekSec,
      monthSeconds: monthSec,
      totalSeconds: totalSec,
      averageSessionSeconds:
          completed.isEmpty ? 0 : (totalSec / completed.length).round(),
      completedSessionsCount: completed.length,
      last14Days: last14,
      subjectDistribution: distribution,
    );
  }
}
