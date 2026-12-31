import 'package:flutter/foundation.dart';

@immutable
class CalendarEventItem {
  const CalendarEventItem({
    required this.id,
    required this.title,
    required this.description,
    required this.startAt,
    required this.endAt,
    required this.isAllDay,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
    this.goalId,
    this.taskId,
    this.location,
  });

  final String id;
  final String? goalId;
  final String? taskId;
  final String title;
  final String description;
  final DateTime startAt;
  final DateTime endAt;
  final bool isAllDay;
  final String category;
  final String? location;
  final DateTime createdAt;
  final DateTime updatedAt;
}
