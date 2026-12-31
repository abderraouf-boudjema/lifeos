import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';

/// Legacy-compatible memorization status preserved for existing records & tests.
enum MemorizationStatus {
  inProgress('in_progress', 'In progress'),
  memorized('memorized', 'Memorized'),
  needsRevision('needs_revision', 'Needs revision');

  const MemorizationStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static MemorizationStatus fromDbValue(String value) =>
      MemorizationStatus.values.firstWhere(
        (s) => s.dbValue == value,
        orElse: () => MemorizationStatus.inProgress,
      );
}

/// Refined mastery state distinguishing started vs memorized vs needing reinforcement.
enum MasteryLevel {
  newPassage('new', 'New', LifeOsTokens.textMuted),
  learning('learning', 'Learning', LifeOsTokens.highlightCyan),
  memorized('memorized', 'Memorized', LifeOsTokens.accentQuran),
  needsReinforcement(
    'needs_reinforcement',
    'Needs reinforcement',
    LifeOsTokens.warning,
  );

  const MasteryLevel(this.dbValue, this.label, this.color);

  final String dbValue;
  final String label;
  final Color color;

  MemorizationStatus toLegacyStatus() => switch (this) {
        MasteryLevel.memorized => MemorizationStatus.memorized,
        MasteryLevel.needsReinforcement => MemorizationStatus.needsRevision,
        MasteryLevel.newPassage ||
        MasteryLevel.learning => MemorizationStatus.inProgress,
      };

  static MasteryLevel fromDbValue(String value) =>
      MasteryLevel.values.firstWhere(
        (m) => m.dbValue == value,
        orElse: () => MasteryLevel.learning,
      );
}

/// Derived revision scheduling state (never assumes mastery from elapsed time).
enum RevisionState {
  notScheduled('Not scheduled', LifeOsTokens.textMuted),
  upcoming('Upcoming', LifeOsTokens.highlightCyan),
  due('Due', LifeOsTokens.accentQuran),
  overdue('Overdue', LifeOsTokens.warning),
  needsReinforcement('Needs reinforcement', LifeOsTokens.error);

  const RevisionState(this.label, this.color);

  final String label;
  final Color color;
}

/// Self-reported revision performance driving transparent interval adjustments.
enum RevisionOutcome {
  excellent('excellent', 'Excellent', LifeOsTokens.accentQuran),
  good('good', 'Good', LifeOsTokens.highlightCyan),
  difficult('difficult', 'Difficult', LifeOsTokens.warning),
  failed('failed', 'Failed', LifeOsTokens.error);

  const RevisionOutcome(this.dbValue, this.label, this.color);

  final String dbValue;
  final String label;
  final Color color;

  static RevisionOutcome fromDbValue(String value) =>
      RevisionOutcome.values.firstWhere(
        (o) => o.dbValue == value,
        orElse: () => RevisionOutcome.good,
      );
}

/// Five interconnected Quran activities tracked in unified sessions.
enum QuranSessionType {
  memorization('memorization', 'Memorization', LifeOsTokens.accentQuran),
  revision('revision', 'Revision', LifeOsTokens.highlightCyan),
  recitation('recitation', 'Recitation', LifeOsTokens.secondary),
  reading('reading', 'Reading', LifeOsTokens.success),
  listening('listening', 'Listening', LifeOsTokens.warning);

  const QuranSessionType(this.dbValue, this.label, this.color);

  final String dbValue;
  final String label;
  final Color color;

  static QuranSessionType fromDbValue(String value) =>
      QuranSessionType.values.firstWhere(
        (t) => t.dbValue == value,
        orElse: () => QuranSessionType.revision,
      );
}

enum QuranSessionStatus {
  active('active', 'Active'),
  completed('completed', 'Completed'),
  interrupted('interrupted', 'Interrupted');

  const QuranSessionStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static QuranSessionStatus fromDbValue(String value) =>
      QuranSessionStatus.values.firstWhere(
        (s) => s.dbValue == value,
        orElse: () => QuranSessionStatus.completed,
      );
}

enum RevisionType {
  newMemorization('new_memorization', 'New memorization'),
  recentRevision('recent_revision', 'Recent revision'),
  longTermRevision('long_term_revision', 'Long-term revision');

  const RevisionType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static RevisionType fromDbValue(String value) =>
      RevisionType.values.firstWhere(
        (s) => s.dbValue == value,
        orElse: () => RevisionType.recentRevision,
      );
}

@immutable
class QuranProgressItem {
  const QuranProgressItem({
    required this.id,
    required this.surahNumber,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
    required this.totalAyahs,
    required this.status,
    required this.notes,
    this.masteryLevel = MasteryLevel.learning,
    this.edition = 'madinah_hafs_asim',
    this.startedAt,
    this.completedAt,
    this.lastRevisedAt,
    this.nextRevisionAt,
    this.intervalDays = 1,
    this.revisionCount = 0,
  });

  final String id;
  final int surahNumber;
  final String surahName;
  final int ayahFrom;
  final int ayahTo;
  final int totalAyahs;
  final MemorizationStatus status;
  final MasteryLevel masteryLevel;
  final String edition;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? lastRevisedAt;
  final DateTime? nextRevisionAt;
  final int intervalDays;
  final int revisionCount;
  final String notes;

  int get verseCount => (ayahTo - ayahFrom + 1).clamp(0, totalAyahs);

  RevisionState revisionStateAt(DateTime nowLocal) {
    if (masteryLevel == MasteryLevel.needsReinforcement) {
      return RevisionState.needsReinforcement;
    }
    final next = nextRevisionAt?.toLocal();
    if (next == null) return RevisionState.notScheduled;
    final todayStart = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final nextDay = DateTime(next.year, next.month, next.day);
    final diffDays = nextDay.difference(todayStart).inDays;
    if (diffDays < 0) return RevisionState.overdue;
    if (diffDays == 0) return RevisionState.due;
    return RevisionState.upcoming;
  }
}

@immutable
class QuranSessionItem {
  const QuranSessionItem({
    required this.id,
    required this.sessionType,
    required this.startedAt,
    required this.durationSeconds,
    required this.status,
    required this.mistakesCount,
    required this.notes,
    this.passageId,
    this.surahNumber,
    this.ayahFrom,
    this.ayahTo,
    this.endedAt,
    this.outcome,
    this.difficultRange,
  });

  final String id;
  final String? passageId;
  final QuranSessionType sessionType;
  final int? surahNumber;
  final int? ayahFrom;
  final int? ayahTo;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
  final QuranSessionStatus status;
  final RevisionOutcome? outcome;
  final int mistakesCount;
  final String? difficultRange;
  final String notes;
}

@immutable
class QuranRevisionHistoryItem {
  const QuranRevisionHistoryItem({
    required this.id,
    required this.passageId,
    required this.reviewedAt,
    required this.outcome,
    required this.mistakesCount,
    required this.durationSeconds,
    required this.previousIntervalDays,
    required this.newIntervalDays,
    required this.scheduledNextAt,
    required this.notes,
    this.sessionId,
    this.difficultRange,
  });

  final String id;
  final String passageId;
  final String? sessionId;
  final DateTime reviewedAt;
  final RevisionOutcome outcome;
  final int mistakesCount;
  final String? difficultRange;
  final int durationSeconds;
  final int previousIntervalDays;
  final int newIntervalDays;
  final DateTime scheduledNextAt;
  final String notes;
}

@immutable
class QuranPreferencesData {
  const QuranPreferencesData({
    this.mushafEdition = 'madinah_hafs_asim',
    this.excellentFactor = 2.0,
    this.goodFactor = 1.3,
    this.difficultFactor = 0.7,
    this.failedIntervalDays = 1,
    this.initialIntervalDays = 1,
    this.maxIntervalDays = 60,
  });

  final String mushafEdition;
  final double excellentFactor;
  final double goodFactor;
  final double difficultFactor;
  final int failedIntervalDays;
  final int initialIntervalDays;
  final int maxIntervalDays;
}

@immutable
class QuranRevisionEntry {
  const QuranRevisionEntry({
    required this.id,
    required this.logDate,
    required this.surahRange,
    required this.revisionType,
    required this.durationMinutes,
    this.note,
  });

  final String id;
  final String logDate;
  final String surahRange;
  final RevisionType revisionType;
  final int durationMinutes;
  final String? note;
}

@immutable
class QuranTargetItem {
  const QuranTargetItem({
    required this.id,
    required this.targetType,
    required this.description,
    required this.dailyAmount,
    required this.unit,
    required this.isActive,
  });

  final String id;
  final String targetType;
  final String description;
  final int dailyAmount;
  final String unit;
  final bool isActive;
}

@immutable
class QuranReadingEntry {
  const QuranReadingEntry({
    required this.id,
    required this.logDate,
    required this.startReference,
    required this.endReference,
    required this.pagesRead,
    this.note,
  });

  final String id;
  final String logDate;
  final String startReference;
  final String endReference;
  final double pagesRead;
  final String? note;
}
