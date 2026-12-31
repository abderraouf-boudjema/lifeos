import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/id_generator.dart';
import '../domain/study_models.dart';
import '../domain/study_timer_math.dart';

/// Persistent offline-first Drift repository for LifeOS Study Center.
///
/// Guarantees:
/// - Every timer state transition executes inside an atomic SQLite transaction.
/// - Active study seconds and break seconds are accumulated strictly from
///   authoritative UTC timestamps (`phaseStartedAt -> nowUtc`).
/// - Historical records are soft-deleted only and never silently discarded.
/// - Archived subjects stay linked to historical sessions.
class DriftStudyCenterRepository {
  DriftStudyCenterRepository(this._db, this._ids);

  static const String preferencesSingletonId = 'study_preferences_default';

  final AppDatabase _db;
  final IdGenerator _ids;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Subjects
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Stream<List<StudySubjectItem>> watchSubjects({bool includeArchived = true}) {
    final query = _db.select(_db.studySubjects)
      ..where(
        (t) => includeArchived
            ? t.deletedAt.isNull()
            : (t.deletedAt.isNull() & t.isArchived.equals(false)),
      )
      ..orderBy([
        (t) => OrderingTerm.asc(t.isArchived),
        (t) => OrderingTerm.asc(t.name),
      ]);
    return query.watch().map((rows) => rows.map(_mapSubject).toList());
  }

  Future<StudySubjectItem> createSubject({
    required String name,
    String? code,
    String? goalId,
    String colorHex = '#6E72EE',
    String iconName = 'bookOpen',
    double targetHours = 0,
    required DateTime nowUtc,
  }) async {
    final id = _ids.nextId();
    final utcNow = nowUtc.toUtc();
    final cleanName = name.trim();
    final cleanCode = (code == null || code.trim().isEmpty) ? null : code.trim();
    final cleanGoalId =
        (goalId == null || goalId.trim().isEmpty) ? null : goalId.trim();
    await _db.into(_db.studySubjects).insert(
          StudySubjectsCompanion.insert(
            id: id,
            goalId: Value(cleanGoalId),
            name: cleanName,
            code: Value(cleanCode),
            colorHex: Value(colorHex),
            iconName: Value(iconName),
            targetHours: Value(targetHours < 0 ? 0 : targetHours),
            isArchived: const Value(false),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
    return StudySubjectItem(
      id: id,
      goalId: cleanGoalId,
      name: cleanName,
      code: cleanCode,
      colorHex: colorHex,
      iconName: iconName,
      targetHours: targetHours < 0 ? 0 : targetHours,
      isArchived: false,
      createdAt: utcNow,
      updatedAt: utcNow,
    );
  }

  Future<void> updateSubject({
    required String id,
    required String name,
    String? code,
    String? colorHex,
    String? iconName,
    double? targetHours,
    bool? isArchived,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    final cleanName = name.trim();
    final cleanCode = code == null
        ? const Value<String?>.absent()
        : Value<String?>(code.trim().isEmpty ? null : code.trim());

    await _db.transaction(() async {
      await (_db.update(_db.studySubjects)..where((t) => t.id.equals(id))).write(
        StudySubjectsCompanion(
          name: Value(cleanName),
          code: cleanCode,
          colorHex:
              colorHex != null ? Value(colorHex) : const Value.absent(),
          iconName:
              iconName != null ? Value(iconName) : const Value.absent(),
          targetHours: targetHours != null
              ? Value(targetHours < 0 ? 0 : targetHours)
              : const Value.absent(),
          isArchived:
              isArchived != null ? Value(isArchived) : const Value.absent(),
          updatedAt: Value(utcNow),
        ),
      );
      // Keep denormalized display name on linked sessions synchronized when renamed.
      if (cleanName.isNotEmpty) {
        await (_db.update(_db.studySessions)
              ..where((s) => s.subjectId.equals(id) & s.deletedAt.isNull()))
            .write(StudySessionsCompanion(subject: Value(cleanName)));
      }
    });
  }

  Future<void> setSubjectArchived({
    required String id,
    required bool archived,
    required DateTime nowUtc,
  }) async {
    await (_db.update(_db.studySubjects)..where((t) => t.id.equals(id))).write(
      StudySubjectsCompanion(
        isArchived: Value(archived),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Preferences (Pomodoro + Ambient Audio placeholder)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Stream<StudyPreferencesItem> watchPreferences() {
    final query = _db.select(_db.studyPreferences)
      ..where(
        (t) =>
            t.id.equals(preferencesSingletonId) & t.deletedAt.isNull(),
      );
    return query.watchSingleOrNull().map(
          (row) => row == null
              ? const StudyPreferencesItem(id: preferencesSingletonId)
              : _mapPreferences(row),
        );
  }

  Future<StudyPreferencesItem> loadPreferences() async {
    final row = await (_db.select(_db.studyPreferences)
          ..where(
            (t) =>
                t.id.equals(preferencesSingletonId) & t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    return row == null
        ? const StudyPreferencesItem(id: preferencesSingletonId)
        : _mapPreferences(row);
  }

  Future<StudyPreferencesItem> savePreferences({
    int? pomodoroStudyMinutes,
    int? pomodoroShortBreakMinutes,
    int? pomodoroLongBreakMinutes,
    int? pomodoroRoundsBeforeLongBreak,
    StudyTimerMode? defaultMode,
    String? lastSelectedSubjectId,
    bool clearLastSelectedSubject = false,
    AmbientPreset? ambientPreset,
    double? ambientVolume,
    bool? chimeEnabled,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final existing = await (_db.select(_db.studyPreferences)
            ..where((t) => t.id.equals(preferencesSingletonId)))
          .getSingleOrNull();
      final base = existing == null
          ? const StudyPreferencesItem(id: preferencesSingletonId)
          : _mapPreferences(existing);

      final next = base.copyWith(
        pomodoroStudyMinutes:
            pomodoroStudyMinutes?.clamp(1, 180),
        pomodoroShortBreakMinutes:
            pomodoroShortBreakMinutes?.clamp(1, 60),
        pomodoroLongBreakMinutes:
            pomodoroLongBreakMinutes?.clamp(1, 90),
        pomodoroRoundsBeforeLongBreak:
            pomodoroRoundsBeforeLongBreak?.clamp(1, 12),
        defaultMode: defaultMode,
        lastSelectedSubjectId: lastSelectedSubjectId,
        clearLastSubject: clearLastSelectedSubject,
        ambientPreset: ambientPreset,
        ambientVolume: ambientVolume?.clamp(0.0, 1.0),
        chimeEnabled: chimeEnabled,
      );

      if (existing == null) {
        await _db.into(_db.studyPreferences).insert(
              StudyPreferencesCompanion.insert(
                id: preferencesSingletonId,
                pomodoroStudyMinutes: Value(next.pomodoroStudyMinutes),
                pomodoroShortBreakMinutes:
                    Value(next.pomodoroShortBreakMinutes),
                pomodoroLongBreakMinutes: Value(next.pomodoroLongBreakMinutes),
                pomodoroRoundsBeforeLongBreak:
                    Value(next.pomodoroRoundsBeforeLongBreak),
                defaultMode: Value(next.defaultMode.dbValue),
                lastSelectedSubjectId: Value(next.lastSelectedSubjectId),
                ambientPreset: Value(next.ambientPreset.dbValue),
                ambientVolume: Value(next.ambientVolume),
                chimeEnabled: Value(next.chimeEnabled),
                createdAt: utcNow,
                updatedAt: utcNow,
              ),
            );
      } else {
        await (_db.update(_db.studyPreferences)
              ..where((t) => t.id.equals(preferencesSingletonId)))
            .write(
          StudyPreferencesCompanion(
            pomodoroStudyMinutes: Value(next.pomodoroStudyMinutes),
            pomodoroShortBreakMinutes: Value(next.pomodoroShortBreakMinutes),
            pomodoroLongBreakMinutes: Value(next.pomodoroLongBreakMinutes),
            pomodoroRoundsBeforeLongBreak:
                Value(next.pomodoroRoundsBeforeLongBreak),
            defaultMode: Value(next.defaultMode.dbValue),
            lastSelectedSubjectId: Value(next.lastSelectedSubjectId),
            ambientPreset: Value(next.ambientPreset.dbValue),
            ambientVolume: Value(next.ambientVolume),
            chimeEnabled: Value(next.chimeEnabled),
            deletedAt: const Value(null),
            updatedAt: Value(utcNow),
          ),
        );
      }

      return next;
    });
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Sessions & Pauses Streams
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Stream<List<StudyCenterSession>> watchSessions() {
    final query = _db.select(_db.studySessions)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
    return query.watch().map((rows) => rows.map(_mapSession).toList());
  }

  Stream<StudyCenterSession?> watchActiveSession() {
    const activeStatuses = <String>[
      'active',
      'paused',
      'break_short',
      'break_long',
    ];
    final query = _db.select(_db.studySessions)
      ..where(
        (t) => t.deletedAt.isNull() & t.status.isIn(activeStatuses),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
      ..limit(1);
    return query
        .watchSingleOrNull()
        .map((row) => row == null ? null : _mapSession(row));
  }

  Future<StudyCenterSession?> getActiveSession() async {
    const activeStatuses = <String>[
      'active',
      'paused',
      'break_short',
      'break_long',
    ];
    final row = await (_db.select(_db.studySessions)
          ..where(
            (t) => t.deletedAt.isNull() & t.status.isIn(activeStatuses),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
          ..limit(1))
        .getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  Future<StudyCenterSession?> getSessionById(String id) async {
    final row = await (_db.select(_db.studySessions)
          ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
        .getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  Stream<List<StudyPauseInterval>> watchPausesForSession(String sessionId) {
    final query = _db.select(_db.studyPauses)
      ..where(
        (t) => t.sessionId.equals(sessionId) & t.deletedAt.isNull(),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.pausedAt)]);
    return query.watch().map((rows) => rows.map(_mapPause).toList());
  }

  Future<List<StudyPauseInterval>> loadPausesForSession(
    String sessionId,
  ) async {
    final rows = await (_db.select(_db.studyPauses)
          ..where(
            (t) => t.sessionId.equals(sessionId) & t.deletedAt.isNull(),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.pausedAt)]))
        .get();
    return rows.map(_mapPause).toList(growable: false);
  }

  Future<Map<String, List<StudyPauseInterval>>> loadAllPausesBySession() async {
    final rows = await (_db.select(_db.studyPauses)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.pausedAt)]))
        .get();
    final grouped = <String, List<StudyPauseInterval>>{};
    for (final row in rows) {
      grouped.putIfAbsent(row.sessionId, () => <StudyPauseInterval>[]).add(
            _mapPause(row),
          );
    }
    return grouped;
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Timer State Machine (Atomic Timestamp Transitions)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Future<StudyCenterSession> startSession({
    required StudyTimerMode mode,
    String? subjectId,
    required String subjectName,
    String? projectId,
    String? goalId,
    String topic = '',
    String notes = '',
    required StudyPreferencesItem preferences,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final existing = await getActiveSession();
      if (existing != null) {
        return existing;
      }

      final id = _ids.nextId();
      final cleanSubject =
          subjectName.trim().isEmpty ? 'General' : subjectName.trim();
      final plannedSeconds = mode == StudyTimerMode.pomodoro
          ? preferences.pomodoroStudyMinutes * 60
          : 0;

      await _db.into(_db.studySessions).insert(
            StudySessionsCompanion.insert(
              id: id,
              goalId: Value(goalId),
              projectId: Value(projectId),
              subjectId: Value(subjectId),
              subject: cleanSubject,
              topic: Value(topic.trim()),
              startedAt: utcNow,
              durationMinutes: const Value(0),
              notes: Value(notes.trim()),
              timerMode: Value(mode.dbValue),
              status: Value(StudySessionStatus.active.dbValue),
              actualStudySeconds: const Value(0),
              breakSeconds: const Value(0),
              pomodoroRound: Value(mode == StudyTimerMode.pomodoro ? 1 : 0),
              completedRounds: const Value(0),
              phaseStartedAt: Value(utcNow),
              plannedPhaseSeconds: Value(plannedSeconds),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      final created = await getSessionById(id);
      return created!;
    });
  }

  Future<StudyCenterSession?> pauseSession({
    required String sessionId,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final session = await getSessionById(sessionId);
      if (session == null) return null;
      if (session.status != StudySessionStatus.active &&
          !session.status.isBreak) {
        return session;
      }

      final delta = StudyTimerMath.phaseCreditSeconds(
        session,
        utcNow,
        capToPlanned: true,
      );

      final isBreak = session.status.isBreak;
      final newStudy =
          isBreak ? session.actualStudySeconds : session.actualStudySeconds + delta;
      final newBreak =
          isBreak ? session.breakSeconds + delta : session.breakSeconds;
      final newPlanned = session.plannedPhaseSeconds > 0
          ? math.max(1, session.plannedPhaseSeconds - delta)
          : 0;

      if (isBreak) {
        await _closeOpenPauses(
          sessionId: sessionId,
          nowUtc: utcNow,
          kinds: const ['short_break', 'long_break'],
        );
      }

      await _db.into(_db.studyPauses).insert(
            StudyPausesCompanion.insert(
              id: _ids.nextId(),
              sessionId: sessionId,
              pausedAt: utcNow,
              pauseKind: Value(StudyPauseKind.manual.dbValue),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await (_db.update(_db.studySessions)
            ..where((t) => t.id.equals(sessionId)))
          .write(
        StudySessionsCompanion(
          status: Value(StudySessionStatus.paused.dbValue),
          actualStudySeconds: Value(newStudy),
          breakSeconds: Value(newBreak),
          durationMinutes: Value(StudyTimerMath.toDisplayMinutes(newStudy)),
          phaseStartedAt: const Value(null),
          plannedPhaseSeconds: Value(newPlanned),
          updatedAt: Value(utcNow),
        ),
      );

      return getSessionById(sessionId);
    });
  }

  Future<StudyCenterSession?> resumeSession({
    required String sessionId,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final session = await getSessionById(sessionId);
      if (session == null || session.status != StudySessionStatus.paused) {
        return session;
      }

      final openManual = await (_db.select(_db.studyPauses)
            ..where(
              (t) =>
                  t.sessionId.equals(sessionId) &
                  t.deletedAt.isNull() &
                  t.resumedAt.isNull() &
                  t.pauseKind.equals(StudyPauseKind.manual.dbValue),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.pausedAt)]))
          .get();

      StudySessionStatus nextStatus = StudySessionStatus.active;
      if (openManual.isNotEmpty) {
        final pausedBreakKind = await _detectPausedBreakKind(
          sessionId: sessionId,
          manualPausedAt: openManual.first.pausedAt,
        );
        if (pausedBreakKind != null) {
          nextStatus = pausedBreakKind;
        }
      }

      await _closeOpenPauses(sessionId: sessionId, nowUtc: utcNow);

      if (nextStatus.isBreak) {
        await _db.into(_db.studyPauses).insert(
              StudyPausesCompanion.insert(
                id: _ids.nextId(),
                sessionId: sessionId,
                pausedAt: utcNow,
                pauseKind: Value(
                  nextStatus == StudySessionStatus.breakLong
                      ? StudyPauseKind.longBreak.dbValue
                      : StudyPauseKind.shortBreak.dbValue,
                ),
                createdAt: utcNow,
                updatedAt: utcNow,
              ),
            );
      }

      await (_db.update(_db.studySessions)
            ..where((t) => t.id.equals(sessionId)))
          .write(
        StudySessionsCompanion(
          status: Value(nextStatus.dbValue),
          phaseStartedAt: Value(utcNow),
          updatedAt: Value(utcNow),
        ),
      );

      return getSessionById(sessionId);
    });
  }

  /// Advances a Pomodoro session from study -> break or break -> next round.
  ///
  /// When [pauseAfterTransition] is true (used when recovering a phase that
  /// ended while the app was closed), the session enters `paused` right at the
  /// start of the next phase with zero phantom time added.
  Future<StudyCenterSession?> advancePomodoroPhase({
    required String sessionId,
    required StudyPreferencesItem preferences,
    required DateTime nowUtc,
    bool pauseAfterTransition = false,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final session = await getSessionById(sessionId);
      if (session == null || !session.status.isInProgress) return session;
      if (session.timerMode != StudyTimerMode.pomodoro) return session;

      StudySessionStatus effectiveStatus = session.status;
      if (session.status == StudySessionStatus.paused) {
        final openManual = await (_db.select(_db.studyPauses)
              ..where(
                (t) =>
                    t.sessionId.equals(sessionId) &
                    t.deletedAt.isNull() &
                    t.resumedAt.isNull() &
                    t.pauseKind.equals(StudyPauseKind.manual.dbValue),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.pausedAt)]))
            .get();
        if (openManual.isNotEmpty) {
          effectiveStatus = await _detectPausedBreakKind(
                sessionId: sessionId,
                manualPausedAt: openManual.first.pausedAt,
              ) ??
              StudySessionStatus.active;
        } else {
          effectiveStatus = StudySessionStatus.active;
        }
      }

      final credit = session.status == StudySessionStatus.paused
          ? 0
          : StudyTimerMath.phaseCreditSeconds(
              session,
              utcNow,
              capToPlanned: true,
            );

      final newStudy = effectiveStatus == StudySessionStatus.active
          ? session.actualStudySeconds + credit
          : session.actualStudySeconds;
      final newBreak = effectiveStatus.isBreak
          ? session.breakSeconds + credit
          : session.breakSeconds;

      await _closeOpenPauses(sessionId: sessionId, nowUtc: utcNow);

      final transition = StudyTimerMath.nextPomodoroTransition(
        session: session,
        prefs: preferences,
        effectiveStatus: effectiveStatus,
      );

      final targetStatus = pauseAfterTransition
          ? StudySessionStatus.paused
          : transition.nextStatus;

      if (pauseAfterTransition) {
        if (transition.nextStatus.isBreak) {
          // Zero-duration marker lets Resume restore the exact break phase.
          await _db.into(_db.studyPauses).insert(
                StudyPausesCompanion.insert(
                  id: _ids.nextId(),
                  sessionId: sessionId,
                  pausedAt: utcNow,
                  resumedAt: Value(utcNow),
                  pauseKind: Value(
                    transition.nextStatus == StudySessionStatus.breakLong
                        ? StudyPauseKind.longBreak.dbValue
                        : StudyPauseKind.shortBreak.dbValue,
                  ),
                  createdAt: utcNow,
                  updatedAt: utcNow,
                ),
              );
        }
        await _db.into(_db.studyPauses).insert(
              StudyPausesCompanion.insert(
                id: _ids.nextId(),
                sessionId: sessionId,
                pausedAt: utcNow,
                pauseKind: Value(StudyPauseKind.manual.dbValue),
                createdAt: utcNow,
                updatedAt: utcNow,
              ),
            );
      } else if (transition.nextStatus.isBreak) {
        await _db.into(_db.studyPauses).insert(
              StudyPausesCompanion.insert(
                id: _ids.nextId(),
                sessionId: sessionId,
                pausedAt: utcNow,
                pauseKind: Value(
                  transition.nextStatus == StudySessionStatus.breakLong
                      ? StudyPauseKind.longBreak.dbValue
                      : StudyPauseKind.shortBreak.dbValue,
                ),
                createdAt: utcNow,
                updatedAt: utcNow,
              ),
            );
      }

      await (_db.update(_db.studySessions)
            ..where((t) => t.id.equals(sessionId)))
          .write(
        StudySessionsCompanion(
          status: Value(targetStatus.dbValue),
          actualStudySeconds: Value(newStudy),
          breakSeconds: Value(newBreak),
          durationMinutes: Value(StudyTimerMath.toDisplayMinutes(newStudy)),
          completedRounds: Value(transition.nextCompletedRounds),
          pomodoroRound: Value(transition.nextRound),
          phaseStartedAt:
              pauseAfterTransition ? const Value(null) : Value(utcNow),
          plannedPhaseSeconds: Value(transition.plannedSeconds),
          updatedAt: Value(utcNow),
        ),
      );

      return getSessionById(sessionId);
    });
  }

  Future<StudyCenterSession?> finishSession({
    required String sessionId,
    String? notes,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final session = await getSessionById(sessionId);
      if (session == null || !session.status.isInProgress) return session;

      final credit = StudyTimerMath.phaseCreditSeconds(
        session,
        utcNow,
        capToPlanned: true,
      );

      final newStudy = session.status == StudySessionStatus.active
          ? session.actualStudySeconds + credit
          : session.actualStudySeconds;
      final newBreak = session.status.isBreak
          ? session.breakSeconds + credit
          : session.breakSeconds;

      await _closeOpenPauses(sessionId: sessionId, nowUtc: utcNow);

      await (_db.update(_db.studySessions)
            ..where((t) => t.id.equals(sessionId)))
          .write(
        StudySessionsCompanion(
          status: Value(StudySessionStatus.completed.dbValue),
          endedAt: Value(utcNow),
          actualStudySeconds: Value(newStudy),
          breakSeconds: Value(newBreak),
          durationMinutes: Value(StudyTimerMath.toDisplayMinutes(newStudy)),
          phaseStartedAt: const Value(null),
          plannedPhaseSeconds: const Value(0),
          notes: notes != null ? Value(notes.trim()) : const Value.absent(),
          updatedAt: Value(utcNow),
        ),
      );

      return getSessionById(sessionId);
    });
  }

  Future<StudyCenterSession?> cancelSession({
    required String sessionId,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    return _db.transaction(() async {
      final session = await getSessionById(sessionId);
      if (session == null || !session.status.isInProgress) return session;

      await _closeOpenPauses(sessionId: sessionId, nowUtc: utcNow);

      await (_db.update(_db.studySessions)
            ..where((t) => t.id.equals(sessionId)))
          .write(
        StudySessionsCompanion(
          status: Value(StudySessionStatus.cancelled.dbValue),
          endedAt: Value(utcNow),
          phaseStartedAt: const Value(null),
          plannedPhaseSeconds: const Value(0),
          updatedAt: Value(utcNow),
        ),
      );

      return getSessionById(sessionId);
    });
  }

  Future<void> updateActiveSessionMetadata({
    required String sessionId,
    String? subjectId,
    required String subjectName,
    String? projectId,
    bool clearProject = false,
    String? topic,
    String? notes,
    required DateTime nowUtc,
  }) async {
    await (_db.update(_db.studySessions)..where((t) => t.id.equals(sessionId)))
        .write(
      StudySessionsCompanion(
        subjectId: Value(subjectId),
        subject: Value(
          subjectName.trim().isEmpty ? 'General' : subjectName.trim(),
        ),
        projectId: clearProject
            ? const Value(null)
            : (projectId != null ? Value(projectId) : const Value.absent()),
        topic: topic != null ? Value(topic.trim()) : const Value.absent(),
        notes: notes != null ? Value(notes.trim()) : const Value.absent(),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Historical Journal CRUD
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Future<void> updateHistoricalSession({
    required String id,
    String? subjectId,
    required String subjectName,
    String? projectId,
    required String topic,
    required DateTime startedAtUtc,
    required int actualStudySeconds,
    required int breakSeconds,
    required StudySessionStatus status,
    required String notes,
    required DateTime nowUtc,
  }) async {
    final safeStudy = actualStudySeconds < 0 ? 0 : actualStudySeconds;
    final safeBreak = breakSeconds < 0 ? 0 : breakSeconds;
    final utcStart = startedAtUtc.toUtc();
    final utcEnd = utcStart.add(Duration(seconds: safeStudy + safeBreak));

    await (_db.update(_db.studySessions)..where((t) => t.id.equals(id))).write(
      StudySessionsCompanion(
        subjectId: Value(subjectId),
        subject: Value(
          subjectName.trim().isEmpty ? 'General' : subjectName.trim(),
        ),
        projectId: Value(projectId),
        topic: Value(topic.trim()),
        startedAt: Value(utcStart),
        endedAt: Value(utcEnd),
        actualStudySeconds: Value(safeStudy),
        breakSeconds: Value(safeBreak),
        durationMinutes: Value(StudyTimerMath.toDisplayMinutes(safeStudy)),
        status: Value(status.dbValue),
        notes: Value(notes.trim()),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  Future<void> softDeleteSession({
    required String id,
    required DateTime nowUtc,
  }) async {
    final utcNow = nowUtc.toUtc();
    await _db.transaction(() async {
      await _closeOpenPauses(sessionId: id, nowUtc: utcNow);
      await (_db.update(_db.studySessions)..where((t) => t.id.equals(id)))
          .write(
        StudySessionsCompanion(
          deletedAt: Value(utcNow),
          updatedAt: Value(utcNow),
        ),
      );
    });
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Helpers
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  Future<void> _closeOpenPauses({
    required String sessionId,
    required DateTime nowUtc,
    List<String>? kinds,
  }) async {
    await (_db.update(_db.studyPauses)
          ..where((t) {
            final base = t.sessionId.equals(sessionId) &
                t.deletedAt.isNull() &
                t.resumedAt.isNull();
            return kinds == null ? base : (base & t.pauseKind.isIn(kinds));
          }))
        .write(
      StudyPausesCompanion(
        resumedAt: Value(nowUtc.toUtc()),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  Future<StudySessionStatus?> _detectPausedBreakKind({
    required String sessionId,
    required DateTime manualPausedAt,
  }) async {
    final lastBreak = await (_db.select(_db.studyPauses)
          ..where(
            (t) =>
                t.sessionId.equals(sessionId) &
                t.deletedAt.isNull() &
                t.resumedAt.isNotNull() &
                t.pauseKind.isIn(const ['short_break', 'long_break']),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.resumedAt)])
          ..limit(1))
        .getSingleOrNull();
    if (lastBreak == null || lastBreak.resumedAt == null) return null;
    if (!lastBreak.resumedAt!.toUtc().isAtSameMomentAs(manualPausedAt.toUtc())) {
      return null;
    }
    return lastBreak.pauseKind == StudyPauseKind.longBreak.dbValue
        ? StudySessionStatus.breakLong
        : StudySessionStatus.breakShort;
  }

  StudySubjectItem _mapSubject(StudySubjectRow r) => StudySubjectItem(
        id: r.id,
        goalId: r.goalId,
        name: r.name,
        code: r.code,
        colorHex: r.colorHex,
        iconName: r.iconName,
        targetHours: r.targetHours,
        isArchived: r.isArchived,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
      );

  StudyCenterSession _mapSession(StudySessionRow r) => StudyCenterSession(
        id: r.id,
        goalId: r.goalId,
        projectId: r.projectId,
        subjectId: r.subjectId,
        subject: r.subject,
        topic: r.topic,
        startedAt: r.startedAt,
        endedAt: r.endedAt,
        durationMinutes: r.durationMinutes,
        notes: r.notes,
        timerMode: StudyTimerMode.fromDbValue(r.timerMode),
        status: StudySessionStatus.fromDbValue(r.status),
        actualStudySeconds: r.actualStudySeconds,
        breakSeconds: r.breakSeconds,
        pomodoroRound: r.pomodoroRound,
        completedRounds: r.completedRounds,
        phaseStartedAt: r.phaseStartedAt,
        plannedPhaseSeconds: r.plannedPhaseSeconds,
        createdAt: r.createdAt,
        updatedAt: r.updatedAt,
      );

  StudyPauseInterval _mapPause(StudyPauseRow r) => StudyPauseInterval(
        id: r.id,
        sessionId: r.sessionId,
        pausedAt: r.pausedAt,
        resumedAt: r.resumedAt,
        pauseKind: StudyPauseKind.fromDbValue(r.pauseKind),
      );

  StudyPreferencesItem _mapPreferences(StudyPreferencesRow r) =>
      StudyPreferencesItem(
        id: r.id,
        pomodoroStudyMinutes: r.pomodoroStudyMinutes,
        pomodoroShortBreakMinutes: r.pomodoroShortBreakMinutes,
        pomodoroLongBreakMinutes: r.pomodoroLongBreakMinutes,
        pomodoroRoundsBeforeLongBreak: r.pomodoroRoundsBeforeLongBreak,
        defaultMode: StudyTimerMode.fromDbValue(r.defaultMode),
        lastSelectedSubjectId: r.lastSelectedSubjectId,
        ambientPreset: AmbientPreset.fromDbValue(r.ambientPreset),
        ambientVolume: r.ambientVolume,
        chimeEnabled: r.chimeEnabled,
      );
}
