import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/database/database_provider.dart';
import 'package:lifeos/core/services/core_providers.dart';
import 'package:lifeos/core/utils/clock.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/study_center/data/drift_study_center_repository.dart';
import 'package:lifeos/features/study_center/data/study_center_providers.dart';
import 'package:lifeos/features/study_center/domain/focus_forest_port.dart';
import 'package:lifeos/features/study_center/domain/study_export.dart';
import 'package:lifeos/features/study_center/domain/study_models.dart';
import 'package:lifeos/features/study_center/domain/study_timer_math.dart';

class _MutableClock implements Clock {
  _MutableClock(this._nowUtc);

  DateTime _nowUtc;

  void advance(Duration delta) {
    _nowUtc = _nowUtc.add(delta);
  }

  @override
  DateTime nowUtc() => _nowUtc;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const ids = UuidV4Generator();

  group('StudyTimerMath', () {
    test('separates active study seconds from break seconds accurately', () {
      final start = DateTime.utc(2026, 12, 31, 9, 0);
      final activeSession = StudyCenterSession(
        id: 's1',
        subject: 'Physics',
        topic: 'Mechanics',
        startedAt: start,
        durationMinutes: 10,
        notes: '',
        timerMode: StudyTimerMode.pomodoro,
        status: StudySessionStatus.active,
        actualStudySeconds: 600,
        breakSeconds: 300,
        pomodoroRound: 2,
        completedRounds: 1,
        phaseStartedAt: start.add(const Duration(minutes: 15)),
        plannedPhaseSeconds: 1500,
        createdAt: start,
        updatedAt: start,
      );

      final t = start.add(const Duration(minutes: 20));
      expect(StudyTimerMath.liveStudySeconds(activeSession, t), 900);
      expect(StudyTimerMath.liveBreakSeconds(activeSession, t), 300);
      expect(StudyTimerMath.remainingPhaseSeconds(activeSession, t), 1200);
    });

    test('caps overdue Pomodoro credit to plannedPhaseSeconds', () {
      final start = DateTime.utc(2026, 12, 31, 9, 0);
      final s = StudyCenterSession(
        id: 's2',
        subject: 'Maths',
        topic: '',
        startedAt: start,
        durationMinutes: 0,
        notes: '',
        timerMode: StudyTimerMode.pomodoro,
        status: StudySessionStatus.active,
        actualStudySeconds: 0,
        breakSeconds: 0,
        pomodoroRound: 1,
        completedRounds: 0,
        phaseStartedAt: start,
        plannedPhaseSeconds: 25 * 60,
        createdAt: start,
        updatedAt: start,
      );

      final overnight = start.add(const Duration(hours: 8));
      expect(StudyTimerMath.isPomodoroPhaseDue(s, overnight), isTrue);
      expect(
        StudyTimerMath.phaseCreditSeconds(s, overnight, capToPlanned: true),
        25 * 60,
      );
      expect(StudyTimerMath.remainingPhaseSeconds(s, overnight), 0);
    });

    test('triggers long break after configured Pomodoro rounds', () {
      const prefs = StudyPreferencesItem(
        id: 'p1',
        pomodoroStudyMinutes: 25,
        pomodoroShortBreakMinutes: 5,
        pomodoroLongBreakMinutes: 15,
        pomodoroRoundsBeforeLongBreak: 4,
      );
      final start = DateTime.utc(2026, 12, 31, 9, 0);
      final round3 = StudyCenterSession(
        id: 's3',
        subject: 'History',
        topic: '',
        startedAt: start,
        durationMinutes: 75,
        notes: '',
        timerMode: StudyTimerMode.pomodoro,
        status: StudySessionStatus.active,
        actualStudySeconds: 4500,
        breakSeconds: 600,
        pomodoroRound: 4,
        completedRounds: 3,
        phaseStartedAt: start,
        plannedPhaseSeconds: 1500,
        createdAt: start,
        updatedAt: start,
      );

      final next = StudyTimerMath.nextPomodoroTransition(
        session: round3,
        prefs: prefs,
      );
      expect(next.nextStatus, StudySessionStatus.breakLong);
      expect(next.plannedSeconds, 15 * 60);
      expect(next.nextCompletedRounds, 4);

      final shortRound = StudyCenterSession(
        id: 's4',
        subject: 'History',
        topic: '',
        startedAt: start,
        durationMinutes: 25,
        notes: '',
        timerMode: StudyTimerMode.pomodoro,
        status: StudySessionStatus.active,
        actualStudySeconds: 1500,
        breakSeconds: 0,
        pomodoroRound: 1,
        completedRounds: 0,
        phaseStartedAt: start,
        plannedPhaseSeconds: 1500,
        createdAt: start,
        updatedAt: start,
      );
      final nextShort = StudyTimerMath.nextPomodoroTransition(
        session: shortRound,
        prefs: prefs,
      );
      expect(nextShort.nextStatus, StudySessionStatus.breakShort);
      expect(nextShort.plannedSeconds, 5 * 60);
      expect(nextShort.nextCompletedRounds, 1);
    });
  });

  group('DriftStudyCenterRepository persistence & recovery', () {
    late AppDatabase db;
    late DriftStudyCenterRepository repo;
    late _MutableClock clock;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftStudyCenterRepository(db, ids);
      clock = _MutableClock(DateTime.utc(2026, 12, 31, 8, 0));
    });

    tearDown(() async {
      await db.close();
    });

    test('free mode pause/resume avoids double counting and logs intervals',
        () async {
      final subject = await repo.createSubject(
        name: 'Linear Algebra',
        colorHex: '#4CC2E0',
        nowUtc: clock.nowUtc(),
      );
      final prefs = await repo.loadPreferences();

      final started = await repo.startSession(
        mode: StudyTimerMode.free,
        subjectId: subject.id,
        subjectName: subject.name,
        topic: 'Eigenvalues',
        preferences: prefs,
        nowUtc: clock.nowUtc(),
      );

      // Study 12 minutes
      clock.advance(const Duration(minutes: 12));
      final paused = await repo.pauseSession(
        sessionId: started.id,
        nowUtc: clock.nowUtc(),
      );
      expect(paused!.status, StudySessionStatus.paused);
      expect(paused.actualStudySeconds, 720);

      // Double-pause must be idempotent
      final pausedAgain = await repo.pauseSession(
        sessionId: started.id,
        nowUtc: clock.nowUtc().add(const Duration(minutes: 5)),
      );
      expect(pausedAgain!.actualStudySeconds, 720);

      // Stay paused 8 minutes (must NOT count toward study seconds)
      clock.advance(const Duration(minutes: 8));
      final resumed = await repo.resumeSession(
        sessionId: started.id,
        nowUtc: clock.nowUtc(),
      );
      expect(resumed!.status, StudySessionStatus.active);
      expect(resumed.actualStudySeconds, 720);

      // Study 10 more minutes and finish
      clock.advance(const Duration(minutes: 10));
      final finished = await repo.finishSession(
        sessionId: started.id,
        notes: 'Completed spectral theorem exercises.',
        nowUtc: clock.nowUtc(),
      );
      expect(finished!.status, StudySessionStatus.completed);
      expect(finished.actualStudySeconds, 1320); // 22 min exactly
      expect(finished.breakSeconds, 0);
      expect(finished.durationMinutes, 22);
      expect(finished.notes, 'Completed spectral theorem exercises.');

      final pauses = await repo.loadPausesForSession(started.id);
      expect(pauses, hasLength(1));
      expect(pauses.single.pauseKind, StudyPauseKind.manual);
      expect(pauses.single.durationSecondsAt(clock.nowUtc()), 480); // 8 min
    });

    test(
        'Pomodoro tracks study vs break separately and preserves break on pause/resume',
        () async {
      final prefs = await repo.savePreferences(
        pomodoroStudyMinutes: 25,
        pomodoroShortBreakMinutes: 5,
        pomodoroLongBreakMinutes: 15,
        pomodoroRoundsBeforeLongBreak: 4,
        nowUtc: clock.nowUtc(),
      );

      final s = await repo.startSession(
        mode: StudyTimerMode.pomodoro,
        subjectName: 'Computer Science',
        preferences: prefs,
        nowUtc: clock.nowUtc(),
      );

      // Complete 25 min study round (plus simulate 10s drift — must cap at 25m)
      clock.advance(const Duration(minutes: 25, seconds: 10));
      final inBreak = await repo.advancePomodoroPhase(
        sessionId: s.id,
        preferences: prefs,
        nowUtc: clock.nowUtc(),
      );
      expect(inBreak!.status, StudySessionStatus.breakShort);
      expect(inBreak.actualStudySeconds, 25 * 60);
      expect(inBreak.completedRounds, 1);
      expect(inBreak.plannedPhaseSeconds, 5 * 60);

      // Take 2 min of break, pause for 3 min, resume -> must return to breakShort!
      clock.advance(const Duration(minutes: 2));
      final pausedBreak = await repo.pauseSession(
        sessionId: s.id,
        nowUtc: clock.nowUtc(),
      );
      expect(pausedBreak!.status, StudySessionStatus.paused);
      expect(pausedBreak.breakSeconds, 120);
      expect(pausedBreak.plannedPhaseSeconds, 180);

      clock.advance(const Duration(minutes: 3));
      final resumedBreak = await repo.resumeSession(
        sessionId: s.id,
        nowUtc: clock.nowUtc(),
      );
      expect(resumedBreak!.status, StudySessionStatus.breakShort);
      expect(resumedBreak.breakSeconds, 120);

      // Finish remaining 3 min of break and stop
      clock.advance(const Duration(minutes: 3));
      final done = await repo.finishSession(
        sessionId: s.id,
        nowUtc: clock.nowUtc(),
      );
      expect(done!.status, StudySessionStatus.completed);
      expect(done.actualStudySeconds, 25 * 60);
      expect(done.breakSeconds, 5 * 60);
    });

    test('controller restores active session and caps overdue Pomodoro after restart',
        () async {
      final container1 = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock),
        ],
      );
      final prefs = await repo.savePreferences(
        pomodoroStudyMinutes: 25,
        pomodoroShortBreakMinutes: 5,
        nowUtc: clock.nowUtc(),
      );
      expect(prefs.pomodoroStudyMinutes, 25);

      await container1.read(studyTimerControllerProvider.notifier).start(
            mode: StudyTimerMode.pomodoro,
            subjectName: 'Physics',
            topic: 'Optics',
          );
      final activeId = container1.read(studyTimerControllerProvider).session!.id;
      container1.dispose();

      // Simulate app closed for 2 hours!
      clock.advance(const Duration(hours: 2));

      final container2 = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock),
        ],
      );
      addTearDown(container2.dispose);

      await container2
          .read(studyTimerControllerProvider.notifier)
          .recoverActiveSession();

      final restored = container2.read(studyTimerControllerProvider);
      expect(restored.session, isNotNull);
      expect(restored.session!.id, activeId);
      // Study must be capped at 25 min, NOT 2 hours!
      expect(restored.session!.actualStudySeconds, 25 * 60);
      expect(restored.session!.breakSeconds, 0);
      expect(restored.session!.completedRounds, 1);
      expect(restored.session!.status, StudySessionStatus.paused);
      expect(restored.recoveredNotice, isNotNull);

      // Resuming after recovery must start the short break cleanly!
      await container2.read(studyTimerControllerProvider.notifier).resume();
      expect(
        container2.read(studyTimerControllerProvider).session!.status,
        StudySessionStatus.breakShort,
      );
    });

    test('archived subjects stay linked to historical sessions and stats are exact',
        () async {
      final physics = await repo.createSubject(
        name: 'Physics',
        colorHex: '#6E72EE',
        nowUtc: clock.nowUtc(),
      );
      final history = await repo.createSubject(
        name: 'History',
        colorHex: '#34C78D',
        nowUtc: clock.nowUtc(),
      );
      final prefs = await repo.loadPreferences();

      // Physics 40 min today
      final s1 = await repo.startSession(
        mode: StudyTimerMode.free,
        subjectId: physics.id,
        subjectName: physics.name,
        preferences: prefs,
        nowUtc: clock.nowUtc(),
      );
      clock.advance(const Duration(minutes: 40));
      await repo.finishSession(sessionId: s1.id, nowUtc: clock.nowUtc());

      // History 20 min today
      clock.advance(const Duration(minutes: 5));
      final s2 = await repo.startSession(
        mode: StudyTimerMode.free,
        subjectId: history.id,
        subjectName: history.name,
        preferences: prefs,
        nowUtc: clock.nowUtc(),
      );
      clock.advance(const Duration(minutes: 20));
      await repo.finishSession(sessionId: s2.id, nowUtc: clock.nowUtc());

      // Rename Physics and archive History
      await repo.updateSubject(
        id: physics.id,
        name: 'Theoretical Physics',
        nowUtc: clock.nowUtc(),
      );
      await repo.setSubjectArchived(
        id: history.id,
        archived: true,
        nowUtc: clock.nowUtc(),
      );

      final allSubjects = await repo.watchSubjects().first;
      final activeSubjects =
          await repo.watchSubjects(includeArchived: false).first;
      expect(allSubjects, hasLength(2));
      expect(activeSubjects, hasLength(1));

      final sessions = await repo.watchSessions().first;
      expect(
        sessions.firstWhere((s) => s.id == s1.id).subject,
        'Theoretical Physics',
      );
      expect(
        sessions.firstWhere((s) => s.id == s2.id).subjectId,
        history.id,
      );

      final stats = StudyTimerMath.computeStats(
        sessions: sessions,
        subjects: allSubjects,
        todayLocal: clock.nowUtc().toLocal(),
      );
      expect(stats.todaySeconds, 3600);
      expect(stats.weekSeconds, 3600);
      expect(stats.monthSeconds, 3600);
      expect(stats.totalSeconds, 3600);
      expect(stats.completedSessionsCount, 2);
      expect(stats.averageSessionSeconds, 1800);
      expect(stats.subjectDistribution, hasLength(2));
      expect(stats.subjectDistribution.first.subjectName, 'Theoretical Physics');

      // Focus Forest projection stays purely derived from stored sessions
      final forest = FocusForestProjection.fromSessions(
        sessions: sessions,
        subjects: allSubjects,
      );
      expect(forest.totalTrees, 2);
      expect(forest.stageCounts[ForestGrowthStage.youngTree], 1); // 40m
      expect(forest.stageCounts[ForestGrowthStage.sapling], 1); // 20m

      // Export CSV & JSON accurately
      final csv = StudyExporter.toCsv(sessions: sessions);
      expect(csv, contains('Theoretical Physics'));
      expect(csv, contains('History'));
      expect(csv, contains('2400'));
      expect(csv, contains('1200'));

      final pausesMap = await repo.loadAllPausesBySession();
      final jsonStr = StudyExporter.toJson(
        sessions: sessions,
        pausesBySession: pausesMap,
        exportedAtUtc: clock.nowUtc(),
      );
      final parsed = jsonDecode(jsonStr) as Map<String, Object?>;
      expect(parsed['format'], 'lifeos-study-journal');
      expect(parsed['sessionCount'], 2);
    });
  });
}
