import 'dart:convert';

import 'package:flutter/foundation.dart';

enum MonthlyReviewStatus {
  draft('draft', 'Draft'),
  inProgress('in_progress', 'In progress'),
  completed('completed', 'Completed');

  const MonthlyReviewStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static MonthlyReviewStatus fromDbValue(String value) =>
      MonthlyReviewStatus.values.firstWhere(
        (s) => s.dbValue == value,
        orElse: () => MonthlyReviewStatus.draft,
      );
}

@immutable
class MonthlyReviewItem {
  const MonthlyReviewItem({
    required this.id,
    required this.reviewYear,
    required this.reviewMonth,
    required this.status,
    required this.summary,
    required this.nextMonthPriorities,
    this.conductedAt,
  });

  final String id;
  final int reviewYear;
  final int reviewMonth;
  final DateTime? conductedAt;
  final MonthlyReviewStatus status;
  final String summary;
  final List<String> nextMonthPriorities;

  String get periodLabel =>
      '$reviewYear-${reviewMonth.toString().padLeft(2, '0')}';

  static List<String> decodePriorities(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList(growable: false);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }
}
