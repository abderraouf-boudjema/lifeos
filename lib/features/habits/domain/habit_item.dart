import 'package:flutter/foundation.dart';

import '../../../core/utils/date_key.dart';

enum HabitCadence {
  daily('daily', 'Daily'),
  weekly('weekly', 'Weekly');

  const HabitCadence(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static HabitCadence fromDbValue(String value) {
    return HabitCadence.values.firstWhere(
      (c) => c.dbValue == value,
      orElse: () => HabitCadence.daily,
    );
  }
}

@immutable
class HabitItem {
  const HabitItem({
    required this.id,
    required this.name,
    required this.description,
    required this.cadence,
    required this.targetPerPeriod,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.goalId,
    this.lifeAreaId,
  });

  final String id;
  final String? goalId;
  final String? lifeAreaId;
  final String name;
  final String description;
  final HabitCadence cadence;
  final int targetPerPeriod;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
}

@immutable
class HabitLogEntry {
  const HabitLogEntry({
    required this.id,
    required this.habitId,
    required this.logDate,
    required this.completed,
    this.note,
  });

  final String id;
  final String habitId;
  final DateTime logDate;
  final bool completed;
  final String? note;

  String get dateKey => formatDateKey(logDate);
}
