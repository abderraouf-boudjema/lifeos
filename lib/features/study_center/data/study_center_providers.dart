import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../learning_engine/data/learning_engine.dart';
import '../../projects/data/projects_repository.dart';
import '../domain/audio_controller_port.dart';
import '../domain/focus_forest_port.dart';
import '../domain/study_models.dart';
import '../domain/study_timer_math.dart';
import 'drift_study_center_repository.dart';
import 'study_forest_repository.dart';

final studyCenterRepositoryProvider =
    Provider<DriftStudyCenterRepository>((ref) {
  return DriftStudyCenterRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(idGeneratorProvider),
  );
});

/// Modular Ambient Audio integration point. Phase 1 uses a safe no-op adapter.
final ambientAudioPortProvider = Provider<AmbientAudioPort>((ref) {
  const port = NoOpAmbientAudioAdapter();
  ref.onDispose(port.dispose);
  return port;
});

/// Modular Focus Forest integration point. Phase 1 uses a safe no-op adapter.
final focusForestPortProvider = Provider<FocusForestPort>((ref) {
  const port = NoOpFocusForestAdapter();
  ref.onDispose(port.dispose);
  return port;
});

final studySubjectsStreamProvider =
    StreamProvider<List<StudySubjectItem>>((ref) {
  return ref.watch(studyCenterRepositoryProvider).watchSubjects();
});

final activeStudySubjectsProvider = Provider<List<StudySubjectItem>>((ref) {
  final all = ref.watch(studySubjectsStreamProvider).value ?? const [];
  return all.where((s) => !s.isArchived).toList(growable: false);
});

final studySessionsStreamProvider =
    StreamProvider<List<StudyCenterSession>>((ref) {
  return ref.watch(studyCenterRepositoryProvider).watchSessions();
});

final activeStudySessionStreamProvider =
    StreamProvider<StudyCenterSession?>((ref) {
  return ref.watch(studyCenterRepositoryProvider).watchActiveSession();
});

final studyPreferencesStreamProvider =
    StreamProvider<StudyPreferencesItem>((ref) {
  return ref.watch(studyCenterRepositoryProvider).watchPreferences();
});

final studyPausesBySessionProvider =
    StreamProvider.family<List<StudyPauseInterval>, String>((ref, sessionId) {
  return ref
      .watch(studyCenterRepositoryProvider)
      .watchPausesForSession(sessionId);
});

final studyProjectNamesProvider = Provider<Map<String, String>>((ref) {
  final projects = ref.watch(projectsStreamProvider).value ?? const [];
  return {for (final p in projects) p.id: p.name};
});

final studyStatsProvider = Provider<StudyStatsSnapshot>((ref) {
  final sessions = ref.watch(studySessionsStreamProvider).value ?? const [];
  final subjects = ref.watch(studySubjectsStreamProvider).value ?? const [];
  final today = ref.watch(clockProvider).nowUtc().toLocal();
  return StudyTimerMath.computeStats(
    sessions: sessions,
    subjects: subjects,
    todayLocal: today,
  );
});

/// Read-only projection consumed by the future Phase 4 Focus Forest renderer.
final focusForestStateProvider = Provider<FocusForestState>((ref) {
  final sessions = ref.watch(studySessionsStreamProvider).value ?? const [];
  final subjects = ref.watch(studySubjectsStreamProvider).value ?? const [];
  final state = FocusForestProjection.fromSessions(
    sessions: sessions,
    subjects: subjects,
  );
  // Isolate any future forest renderer failure from study tracking.
  try {
    ref.read(focusForestPortProvider).syncForestState(state);
  } catch (e) {
    debugPrint('FocusForest sync ignored: $e');
  }
  return state;
});

@immutable
class StudyTimerState {
  const StudyTimerState({
    this.session,
    this.nowUtc,
    this.isBusy = false,
    this.recoveredNotice,
    this.errorMessage,
  });

  final StudyCenterSession? session;
  final DateTime? nowUtc;
  final bool isBusy;
  final String? recoveredNotice;
  final String? errorMessage;

  bool get hasActiveSession =>
      session != null && session!.status.isInProgress;

  int get liveStudySeconds {
    final s = session;
    final t = nowUtc;
    if (s == null || t == null) return s?.actualStudySeconds ?? 0;
    return StudyTimerMath.liveStudySeconds(s, t);
  }

  int get liveBreakSeconds {
    final s = session;
    final t = nowUtc;
    if (s == null || t == null) return s?.breakSeconds ?? 0;
    return StudyTimerMath.liveBreakSeconds(s, t);
  }

  int get remainingPhaseSeconds {
    final s = session;
    final t = nowUtc;
    if (s == null || t == null) return s?.plannedPhaseSeconds ?? 0;
    return StudyTimerMath.remainingPhaseSeconds(s, t);
  }

  StudyTimerState copyWith({
    StudyCenterSession? session,
    bool clearSession = false,
    DateTime? nowUtc,
    bool? isBusy,
    String? recoveredNotice,
    bool clearNotice = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return StudyTimerState(
      session: clearSession ? null : (session ?? this.session),
      nowUtc: nowUtc ?? this.nowUtc,
      isBusy: isBusy ?? this.isBusy,
      recoveredNotice:
          clearNotice ? null : (recoveredNotice ?? this.recoveredNotice),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Timestamp-driven timer engine controller.
///
/// The periodic tick never increments a counter; it simply refreshes `nowUtc`
/// so displayed seconds are always derived strictly from persisted UTC
/// timestamps in SQLite. Recovering from backgrounding or full app restart is
/// automatic and idempotent.
class StudyTimerController extends Notifier<StudyTimerState> {
  Timer? _ticker;
  bool _transitioning = false;
  int _lastTreePersistSeconds = -1;

  DriftStudyCenterRepository get _repo =>
      ref.read(studyCenterRepositoryProvider);

  StudyForestRepository get _forestRepo =>
      ref.read(studyForestRepositoryProvider);

  double _growthForSeconds(int seconds) {
    if (seconds <= 0) return 0.06;
    final ratio = (seconds / 7200.0).clamp(0.0, 1.0);
    return (0.08 + 0.92 * ratio).clamp(0.08, 1.0);
  }

  Future<void> _syncTree({
    required StudyCenterSession session,
    required DateTime nowUtc,
    TreeCompletionStatus? overrideStatus,
  }) async {
    final seconds = StudyTimerMath.liveStudySeconds(session, nowUtc);
    final status = overrideStatus ??
        (session.status == StudySessionStatus.completed
            ? TreeCompletionStatus.completed
            : (session.status == StudySessionStatus.active ||
                    session.status.isBreak)
                ? TreeCompletionStatus.active
                : TreeCompletionStatus.interrupted);
    try {
      await _forestRepo.upsertSessionTree(
        studySessionId: session.id,
        subject: session.subject,
        sessionDurationSeconds: seconds,
        growthProgress: _growthForSeconds(seconds),
        status: status,
        nowUtc: nowUtc,
      );
      _lastTreePersistSeconds = seconds;
    } catch (e) {
      debugPrint('Study forest sync ignored: $e');
    }
  }

  DateTime _now() => ref.read(clockProvider).nowUtc();

  @override
  StudyTimerState build() {
    ref.onDispose(() {
      _ticker?.cancel();
      _ticker = null;
    });

    // Trigger immediate recovery on startup without blocking frame rendering.
    Future.microtask(recoverActiveSession);
    return StudyTimerState(nowUtc: _now());
  }

  Future<void> recoverActiveSession() async {
    try {
      final existing = await _repo.getActiveSession();
      final now = _now();
      if (existing == null) {
        _stopTicker();
        await _forestRepo.markStaleActiveAsInterrupted(nowUtc: now);
        state = state.copyWith(clearSession: true, nowUtc: now, clearError: true);
        return;
      }
      await _forestRepo.markStaleActiveAsInterrupted(
        keepSessionId: existing.id,
        nowUtc: now,
      );
      await _syncTree(session: existing, nowUtc: now);

      if (StudyTimerMath.isPomodoroPhaseDue(existing, now)) {
        final overdue =
            StudyTimerMath.currentPhaseElapsedSeconds(existing, now) -
                existing.plannedPhaseSeconds;
        final prefs = await _repo.loadPreferences();
        final pauseAfter = overdue > 15;
        final updated = await _repo.advancePomodoroPhase(
          sessionId: existing.id,
          preferences: prefs,
          nowUtc: now,
          pauseAfterTransition: pauseAfter,
        );
        if (!pauseAfter) {
          _playChimeIfEnabled(prefs);
        }
        state = state.copyWith(
          session: updated,
          nowUtc: now,
          clearError: true,
          recoveredNotice: pauseAfter
              ? 'Session restored — the previous ${existing.status.isBreak ? "break" : "focus round"} completed while you were away.'
              : null,
        );
      } else {
        state = state.copyWith(
          session: existing,
          nowUtc: now,
          clearError: true,
        );
      }
      _syncTicker();
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Could not restore study session: $e',
      );
    }
  }

  Future<void> onAppResumed() => recoverActiveSession();

  Future<void> start({
    required StudyTimerMode mode,
    String? subjectId,
    required String subjectName,
    String? projectId,
    String? goalId,
    String topic = '',
  }) async {
    if (state.isBusy) return;
    state = state.copyWith(isBusy: true, clearError: true, clearNotice: true);
    try {
      final now = _now();
      final prefs = await _repo.loadPreferences();
      final session = await _repo.startSession(
        mode: mode,
        subjectId: subjectId,
        subjectName: subjectName,
        projectId: projectId,
        goalId: goalId,
        topic: topic,
        preferences: prefs,
        nowUtc: now,
      );
      if (subjectId != null) {
        await _repo.savePreferences(
          lastSelectedSubjectId: subjectId,
          defaultMode: mode,
          nowUtc: now,
        );
      } else {
        await _repo.savePreferences(defaultMode: mode, nowUtc: now);
      }
      state = state.copyWith(session: session, nowUtc: now, isBusy: false);
      await _syncTree(
        session: session,
        nowUtc: now,
        overrideStatus: TreeCompletionStatus.active,
      );
      _syncTicker();
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Unable to start session: $e',
      );
    }
  }

  Future<void> pause() async {
    final s = state.session;
    if (s == null || state.isBusy) return;
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final now = _now();
      final updated = await _repo.pauseSession(sessionId: s.id, nowUtc: now);
      state = state.copyWith(session: updated, nowUtc: now, isBusy: false);
      if (updated != null) {
        await _syncTree(
          session: updated,
          nowUtc: now,
          overrideStatus: TreeCompletionStatus.interrupted,
        );
      }
      _syncTicker();
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Unable to pause session: $e',
      );
    }
  }

  Future<void> resume() async {
    final s = state.session;
    if (s == null || state.isBusy) return;
    state = state.copyWith(isBusy: true, clearError: true, clearNotice: true);
    try {
      final now = _now();
      final updated = await _repo.resumeSession(sessionId: s.id, nowUtc: now);
      state = state.copyWith(session: updated, nowUtc: now, isBusy: false);
      if (updated != null) {
        await _syncTree(
          session: updated,
          nowUtc: now,
          overrideStatus: TreeCompletionStatus.active,
        );
      }
      _syncTicker();
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Unable to resume session: $e',
      );
    }
  }

  Future<void> skipPomodoroPhase() async {
    final s = state.session;
    if (s == null || state.isBusy || s.timerMode != StudyTimerMode.pomodoro) {
      return;
    }
    state = state.copyWith(isBusy: true, clearError: true, clearNotice: true);
    try {
      final now = _now();
      final prefs = await _repo.loadPreferences();
      final updated = await _repo.advancePomodoroPhase(
        sessionId: s.id,
        preferences: prefs,
        nowUtc: now,
      );
      _playChimeIfEnabled(prefs);
      state = state.copyWith(session: updated, nowUtc: now, isBusy: false);
      _syncTicker();
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Unable to advance phase: $e',
      );
    }
  }

  Future<StudyCenterSession?> finish({
    String? notes,
    int exercisesSolved = 0,
    int pagesRead = 0,
    int concentrationRating = 0,
    int distractionCount = 0,
    String? topicId,
    String sessionType = 'deep_work',
    String selectedTreeSpecies = 'oak',
  }) async {
    final s = state.session;
    if (s == null || state.isBusy) return null;
    state = state.copyWith(isBusy: true, clearError: true, clearNotice: true);
    try {
      final now = _now();
      final completed = await _repo.finishSession(
        sessionId: s.id,
        notes: notes,
        nowUtc: now,
      );
      if (completed != null) {
        await _syncTree(
          session: completed,
          nowUtc: now,
          overrideStatus: TreeCompletionStatus.completed,
        );
        final res = await ref
            .read(learningEngineProvider)
            .processStudySessionCompleted(
              sessionId: completed.id,
              actualStudySeconds: completed.actualStudySeconds,
              subjectId: completed.subjectId,
              topicId: topicId,
              sessionType: sessionType,
              exercisesSolved: exercisesSolved,
              pagesRead: pagesRead,
              selectedTreeSpecies: selectedTreeSpecies,
              nowUtc: now,
            );
        final msg = res.xpAwarded > 0
            ? 'Session completed! +${res.xpAwarded} XP'
                '${res.unlockedAchievements.isNotEmpty ? ' · Unlocked: ${res.unlockedAchievements.join(', ')}' : ''}'
            : 'Session saved.';
        _stopTicker();
        state = state.copyWith(
          clearSession: true,
          nowUtc: now,
          isBusy: false,
          recoveredNotice: msg,
        );
        return completed;
      }
      _stopTicker();
      state = state.copyWith(clearSession: true, nowUtc: now, isBusy: false);
      return completed;
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Unable to finish session: $e',
      );
      return null;
    }
  }

  Future<void> cancel() async {
    final s = state.session;
    if (s == null || state.isBusy) return;
    state = state.copyWith(isBusy: true, clearError: true, clearNotice: true);
    try {
      final now = _now();
      // Preserve partially grown tree before closing out the session.
      await _syncTree(
        session: s,
        nowUtc: now,
        overrideStatus: TreeCompletionStatus.interrupted,
      );
      await _repo.cancelSession(sessionId: s.id, nowUtc: now);
      _stopTicker();
      state = state.copyWith(clearSession: true, nowUtc: now, isBusy: false);
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Unable to cancel session: $e',
      );
    }
  }

  Future<void> updateNotes(String notes) async {
    final s = state.session;
    if (s == null) return;
    await _repo.updateActiveSessionMetadata(
      sessionId: s.id,
      subjectId: s.subjectId,
      subjectName: s.subject,
      projectId: s.projectId,
      topic: s.topic,
      notes: notes,
      nowUtc: _now(),
    );
    final refreshed = await _repo.getSessionById(s.id);
    if (refreshed != null) {
      state = state.copyWith(session: refreshed);
    }
  }

  void dismissNotice() => state = state.copyWith(clearNotice: true);
  void dismissError() => state = state.copyWith(clearError: true);

  void _syncTicker() {
    final s = state.session;
    if (s != null &&
        (s.status == StudySessionStatus.active || s.status.isBreak)) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    } else {
      _stopTicker();
    }
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<void> _onTick() async {
    final s = state.session;
    if (s == null) {
      _stopTicker();
      return;
    }
    final now = _now();
    if (!_transitioning && StudyTimerMath.isPomodoroPhaseDue(s, now)) {
      _transitioning = true;
      try {
        final prefs = await _repo.loadPreferences();
        final overdue = StudyTimerMath.currentPhaseElapsedSeconds(s, now) -
            s.plannedPhaseSeconds;
        final pauseAfter = overdue > 15;
        final updated = await _repo.advancePomodoroPhase(
          sessionId: s.id,
          preferences: prefs,
          nowUtc: now,
          pauseAfterTransition: pauseAfter,
        );
        if (!pauseAfter) {
          _playChimeIfEnabled(prefs);
        }
        state = state.copyWith(
          session: updated,
          nowUtc: now,
          recoveredNotice: pauseAfter
              ? 'Previous phase completed while the app was inactive.'
              : null,
        );
        _syncTicker();
      } catch (e) {
        state = state.copyWith(
          errorMessage: 'Phase transition error: $e',
        );
      } finally {
        _transitioning = false;
      }
      return;
    }
    final liveSeconds = StudyTimerMath.liveStudySeconds(s, now);
    if (liveSeconds >= 0 && (liveSeconds - _lastTreePersistSeconds).abs() >= 15) {
      unawaited(_syncTree(session: s, nowUtc: now));
    }
    state = state.copyWith(nowUtc: now);
  }

  void _playChimeIfEnabled(StudyPreferencesItem prefs) {
    if (!prefs.chimeEnabled) return;
    try {
      ref.read(ambientAudioPortProvider).playChime();
    } catch (e) {
      debugPrint('Ambient chime ignored: $e');
    }
  }
}

final studyTimerControllerProvider =
    NotifierProvider<StudyTimerController, StudyTimerState>(
  StudyTimerController.new,
);
