import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';

/// Timer operating modes supported by the Study Center engine.
enum StudyTimerMode {
  free('free', 'Free'),
  pomodoro('pomodoro', 'Pomodoro');

  const StudyTimerMode(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static StudyTimerMode fromDbValue(String value) => StudyTimerMode.values
      .firstWhere((m) => m.dbValue == value, orElse: () => StudyTimerMode.free);
}

/// Persistent lifecycle state of a study session row in SQLite.
enum StudySessionStatus {
  active('active', 'Studying'),
  paused('paused', 'Paused'),
  breakShort('break_short', 'Short break'),
  breakLong('break_long', 'Long break'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const StudySessionStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  bool get isInProgress =>
      this == StudySessionStatus.active ||
      this == StudySessionStatus.paused ||
      this == StudySessionStatus.breakShort ||
      this == StudySessionStatus.breakLong;

  bool get isBreak =>
      this == StudySessionStatus.breakShort ||
      this == StudySessionStatus.breakLong;

  static StudySessionStatus fromDbValue(String value) =>
      StudySessionStatus.values.firstWhere(
        (s) => s.dbValue == value,
        orElse: () => StudySessionStatus.completed,
      );
}

enum StudyPauseKind {
  manual('manual', 'Paused'),
  shortBreak('short_break', 'Short break'),
  longBreak('long_break', 'Long break');

  const StudyPauseKind(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static StudyPauseKind fromDbValue(String value) => StudyPauseKind.values
      .firstWhere((k) => k.dbValue == value, orElse: () => StudyPauseKind.manual);
}

enum AmbientPreset {
  none('none', 'Off', 'Silence'),
  rain('rain', 'Night Rain', 'Soft filtered rainfall'),
  forestWind('forest_wind', 'Forest Wind', 'Gentle canopy breeze'),
  brownNoise('brown_noise', 'Brown Noise', 'Warm deep focus hum'),
  softDrone('soft_drone', 'Ambient Drone', 'Calm harmonic chord');

  const AmbientPreset(this.dbValue, this.label, this.subtitle);

  final String dbValue;
  final String label;
  final String subtitle;

  static AmbientPreset fromDbValue(String value) => AmbientPreset.values
      .firstWhere((p) => p.dbValue == value, orElse: () => AmbientPreset.none);
}

/// Curated calm dark-theme subject palette.
const List<String> kStudySubjectPalette = <String>[
  '#6E72EE', // Indigo
  '#9B82F3', // Soft violet
  '#4CC2E0', // Cyan
  '#34C78D', // Emerald
  '#3FC1B0', // Teal
  '#E5A93B', // Amber
  '#EC6276', // Coral
  '#6BA3F5', // Sky blue
];

/// Curated Lucide icon keys mapped for subjects.
const Map<String, IconData> kStudySubjectIcons = <String, IconData>{
  'bookOpen': LifeOsIcons.quran,
  'graduationCap': LifeOsIcons.academic,
  'cpu': LifeOsIcons.cpu,
  'compass': LifeOsIcons.compass,
  'layers': LifeOsIcons.layers,
  'flame': LifeOsIcons.flame,
  'sparkles': LifeOsIcons.sparkles,
  'target': LifeOsIcons.goals,
};

Color parseHexColor(String hex, {Color fallback = const Color(0xFF6E72EE)}) {
  final cleaned = hex.replaceAll('#', '').trim();
  if (cleaned.length == 6) {
    final val = int.tryParse('FF$cleaned', radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}

IconData resolveSubjectIcon(String iconName) =>
    kStudySubjectIcons[iconName] ?? LifeOsIcons.quran;

@immutable
class StudySubjectItem {
  const StudySubjectItem({
    required this.id,
    required this.name,
    required this.colorHex,
    required this.iconName,
    required this.targetHours,
    required this.isArchived,
    required this.createdAt,
    required this.updatedAt,
    this.goalId,
    this.code,
  });

  final String id;
  final String? goalId;
  final String name;
  final String? code;
  final String colorHex;
  final String iconName;
  final double targetHours;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  Color get color => parseHexColor(colorHex);
  IconData get icon => resolveSubjectIcon(iconName);
}

@immutable
class StudyPauseInterval {
  const StudyPauseInterval({
    required this.id,
    required this.sessionId,
    required this.pausedAt,
    required this.pauseKind,
    this.resumedAt,
  });

  final String id;
  final String sessionId;
  final DateTime pausedAt;
  final DateTime? resumedAt;
  final StudyPauseKind pauseKind;

  int durationSecondsAt(DateTime nowUtc) {
    final end = (resumedAt ?? nowUtc).toUtc();
    final diff = end.difference(pausedAt.toUtc()).inSeconds;
    return diff < 0 ? 0 : diff;
  }
}

@immutable
class StudyCenterSession {
  const StudyCenterSession({
    required this.id,
    required this.subject,
    required this.topic,
    required this.startedAt,
    required this.durationMinutes,
    required this.notes,
    required this.timerMode,
    required this.status,
    required this.actualStudySeconds,
    required this.breakSeconds,
    required this.pomodoroRound,
    required this.completedRounds,
    required this.plannedPhaseSeconds,
    required this.createdAt,
    required this.updatedAt,
    this.goalId,
    this.projectId,
    this.subjectId,
    this.endedAt,
    this.phaseStartedAt,
  });

  final String id;
  final String? goalId;
  final String? projectId;
  final String? subjectId;
  final String subject;
  final String topic;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationMinutes;
  final String notes;
  final StudyTimerMode timerMode;
  final StudySessionStatus status;
  final int actualStudySeconds;
  final int breakSeconds;
  final int pomodoroRound;
  final int completedRounds;
  final DateTime? phaseStartedAt;
  final int plannedPhaseSeconds;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Effective study seconds for historical rows (supports legacy rows where
  /// only `durationMinutes` was populated).
  int get effectiveStudySeconds =>
      actualStudySeconds > 0 ? actualStudySeconds : durationMinutes * 60;
}

@immutable
class StudyPreferencesItem {
  const StudyPreferencesItem({
    required this.id,
    this.pomodoroStudyMinutes = 25,
    this.pomodoroShortBreakMinutes = 5,
    this.pomodoroLongBreakMinutes = 15,
    this.pomodoroRoundsBeforeLongBreak = 4,
    this.defaultMode = StudyTimerMode.free,
    this.lastSelectedSubjectId,
    this.ambientPreset = AmbientPreset.none,
    this.ambientVolume = 0.35,
    this.chimeEnabled = true,
  });

  final String id;
  final int pomodoroStudyMinutes;
  final int pomodoroShortBreakMinutes;
  final int pomodoroLongBreakMinutes;
  final int pomodoroRoundsBeforeLongBreak;
  final StudyTimerMode defaultMode;
  final String? lastSelectedSubjectId;
  final AmbientPreset ambientPreset;
  final double ambientVolume;
  final bool chimeEnabled;

  StudyPreferencesItem copyWith({
    int? pomodoroStudyMinutes,
    int? pomodoroShortBreakMinutes,
    int? pomodoroLongBreakMinutes,
    int? pomodoroRoundsBeforeLongBreak,
    StudyTimerMode? defaultMode,
    String? lastSelectedSubjectId,
    bool clearLastSubject = false,
    AmbientPreset? ambientPreset,
    double? ambientVolume,
    bool? chimeEnabled,
  }) {
    return StudyPreferencesItem(
      id: id,
      pomodoroStudyMinutes: pomodoroStudyMinutes ?? this.pomodoroStudyMinutes,
      pomodoroShortBreakMinutes:
          pomodoroShortBreakMinutes ?? this.pomodoroShortBreakMinutes,
      pomodoroLongBreakMinutes:
          pomodoroLongBreakMinutes ?? this.pomodoroLongBreakMinutes,
      pomodoroRoundsBeforeLongBreak:
          pomodoroRoundsBeforeLongBreak ?? this.pomodoroRoundsBeforeLongBreak,
      defaultMode: defaultMode ?? this.defaultMode,
      lastSelectedSubjectId: clearLastSubject
          ? null
          : (lastSelectedSubjectId ?? this.lastSelectedSubjectId),
      ambientPreset: ambientPreset ?? this.ambientPreset,
      ambientVolume: ambientVolume ?? this.ambientVolume,
      chimeEnabled: chimeEnabled ?? this.chimeEnabled,
    );
  }
}

@immutable
class StudyDailyBucket {
  const StudyDailyBucket({
    required this.date,
    required this.studySeconds,
    required this.sessionCount,
  });

  final DateTime date;
  final int studySeconds;
  final int sessionCount;

  int get minutes => (studySeconds / 60).round();
}

@immutable
class StudySubjectBreakdown {
  const StudySubjectBreakdown({
    required this.subjectName,
    required this.colorHex,
    required this.studySeconds,
    required this.sessionCount,
    required this.share,
  });

  final String subjectName;
  final String colorHex;
  final int studySeconds;
  final int sessionCount;
  final double share;
}

@immutable
class StudyStatsSnapshot {
  const StudyStatsSnapshot({
    required this.todaySeconds,
    required this.weekSeconds,
    required this.monthSeconds,
    required this.totalSeconds,
    required this.averageSessionSeconds,
    required this.completedSessionsCount,
    required this.last14Days,
    required this.subjectDistribution,
  });

  final int todaySeconds;
  final int weekSeconds;
  final int monthSeconds;
  final int totalSeconds;
  final int averageSessionSeconds;
  final int completedSessionsCount;
  final List<StudyDailyBucket> last14Days;
  final List<StudySubjectBreakdown> subjectDistribution;

  static const StudyStatsSnapshot empty = StudyStatsSnapshot(
    todaySeconds: 0,
    weekSeconds: 0,
    monthSeconds: 0,
    totalSeconds: 0,
    averageSessionSeconds: 0,
    completedSessionsCount: 0,
    last14Days: <StudyDailyBucket>[],
    subjectDistribution: <StudySubjectBreakdown>[],
  );
}
