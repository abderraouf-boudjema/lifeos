import 'package:flutter/foundation.dart';

@immutable
class HealthAppointment {
  const HealthAppointment({
    required this.id,
    required this.title,
    required this.scheduledAt,
    required this.status,
    required this.notes,
    this.provider,
    this.location,
  });

  final String id;
  final String title;
  final String? provider;
  final String? location;
  final DateTime scheduledAt;
  final String status;
  final String notes;
}

@immutable
class HealthMedication {
  const HealthMedication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.schedule,
    required this.reminderEnabled,
    required this.isActive,
    required this.notes,
  });

  final String id;
  final String name;
  final String dosage;
  final String schedule;
  final bool reminderEnabled;
  final bool isActive;
  final String notes;
}

@immutable
class HealthRecord {
  const HealthRecord({
    required this.id,
    required this.recordDate,
    required this.category,
    required this.title,
    required this.details,
  });

  final String id;
  final String recordDate;
  final String category;
  final String title;
  final String details;
}

@immutable
class HealthTask {
  const HealthTask({
    required this.id,
    required this.title,
    required this.isCompleted,
    required this.notes,
    this.dueDate,
  });

  final String id;
  final String title;
  final String? dueDate;
  final bool isCompleted;
  final String notes;
}
