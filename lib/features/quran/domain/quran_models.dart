import 'package:flutter/foundation.dart';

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
    this.lastRevisedAt,
  });

  final String id;
  final int surahNumber;
  final String surahName;
  final int ayahFrom;
  final int ayahTo;
  final int totalAyahs;
  final MemorizationStatus status;
  final DateTime? lastRevisedAt;
  final String notes;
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
