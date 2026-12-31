import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'goal_enums.dart';

/// Immutable domain entity representing a locked strategic goal.
@immutable
class StrategicGoal {
  const StrategicGoal({
    required this.id,
    required this.title,
    required this.description,
    required this.rationale,
    required this.status,
    required this.currentVersion,
    required this.isLocked,
    required this.createdAt,
    required this.updatedAt,
    this.lifeAreaId,
    this.targetDate,
  });

  final String id;
  final String? lifeAreaId;
  final String title;
  final String description;
  final String rationale;
  final DateTime? targetDate;
  final GoalStatus status;
  final int currentVersion;
  final bool isLocked;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toSnapshotMap() => <String, Object?>{
    'title': title,
    'description': description,
    'rationale': rationale,
    'lifeAreaId': lifeAreaId,
    'targetDate': targetDate?.toUtc().toIso8601String(),
    'status': status.dbValue,
    'versionNumber': currentVersion,
  };

  String toSnapshotJson() => jsonEncode(toSnapshotMap());
}

/// Measurable outcome attached to a strategic goal.
@immutable
class GoalMetric {
  const GoalMetric({
    required this.id,
    required this.goalId,
    required this.name,
    required this.unit,
    required this.targetValue,
    required this.currentValue,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String goalId;
  final String name;
  final String unit;
  final double targetValue;
  final double currentValue;
  final DateTime createdAt;
  final DateTime updatedAt;

  double get progressFraction {
    if (targetValue <= 0) return 0;
    return (currentValue / targetValue).clamp(0, 1);
  }
}

/// Proposed set of changes to a strategic goal.
///
/// Only fields explicitly included (using `clearTargetDate` / `clearLifeArea`
/// when clearing nullable values) will be changed when approved or applied via
/// an emergency exception.
@immutable
class GoalChangePatch {
  const GoalChangePatch({
    this.title,
    this.description,
    this.rationale,
    this.lifeAreaId,
    this.clearLifeArea = false,
    this.targetDate,
    this.clearTargetDate = false,
    this.status,
  });

  final String? title;
  final String? description;
  final String? rationale;
  final String? lifeAreaId;
  final bool clearLifeArea;
  final DateTime? targetDate;
  final bool clearTargetDate;
  final GoalStatus? status;

  bool get isEmpty =>
      title == null &&
      description == null &&
      rationale == null &&
      lifeAreaId == null &&
      !clearLifeArea &&
      targetDate == null &&
      !clearTargetDate &&
      status == null;

  bool hasEffectiveChange(StrategicGoal current) {
    if (title != null && title!.trim() != current.title) return true;
    if (description != null && description!.trim() != current.description) {
      return true;
    }
    if (rationale != null && rationale!.trim() != current.rationale) {
      return true;
    }
    if (clearLifeArea && current.lifeAreaId != null) return true;
    if (lifeAreaId != null && lifeAreaId != current.lifeAreaId) return true;
    if (clearTargetDate && current.targetDate != null) return true;
    if (targetDate != null &&
        targetDate!.toUtc() != current.targetDate?.toUtc()) {
      return true;
    }
    if (status != null && status != current.status) return true;
    return false;
  }

  StrategicGoal applyTo(
    StrategicGoal current, {
    required int nextVersion,
    required DateTime updatedAt,
  }) {
    return StrategicGoal(
      id: current.id,
      lifeAreaId: clearLifeArea ? null : (lifeAreaId ?? current.lifeAreaId),
      title: title != null ? title!.trim() : current.title,
      description: description != null
          ? description!.trim()
          : current.description,
      rationale: rationale != null ? rationale!.trim() : current.rationale,
      targetDate: clearTargetDate
          ? null
          : (targetDate?.toUtc() ?? current.targetDate),
      status: status ?? current.status,
      currentVersion: nextVersion,
      isLocked: current.isLocked,
      createdAt: current.createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, Object?> toJsonMap() => <String, Object?>{
    if (title != null) 'title': title!.trim(),
    if (description != null) 'description': description!.trim(),
    if (rationale != null) 'rationale': rationale!.trim(),
    if (clearLifeArea)
      'lifeAreaId': null
    else if (lifeAreaId != null)
      'lifeAreaId': lifeAreaId,
    if (clearTargetDate)
      'targetDate': null
    else if (targetDate != null)
      'targetDate': targetDate!.toUtc().toIso8601String(),
    if (status != null) 'status': status!.dbValue,
  };

  String toJson() => jsonEncode(toJsonMap());

  static GoalChangePatch fromJson(String raw) {
    final map = jsonDecode(raw) as Map<String, Object?>;
    final hasLifeAreaKey = map.containsKey('lifeAreaId');
    final hasTargetDateKey = map.containsKey('targetDate');

    return GoalChangePatch(
      title: map['title'] as String?,
      description: map['description'] as String?,
      rationale: map['rationale'] as String?,
      lifeAreaId: map['lifeAreaId'] as String?,
      clearLifeArea: hasLifeAreaKey && map['lifeAreaId'] == null,
      targetDate: map['targetDate'] is String
          ? DateTime.parse(map['targetDate'] as String).toUtc()
          : null,
      clearTargetDate: hasTargetDateKey && map['targetDate'] == null,
      status: map['status'] is String
          ? GoalStatus.fromDbValue(map['status'] as String)
          : null,
    );
  }

  /// Concise human-readable list of proposed field changes.
  List<String> describeChanges() {
    final changes = <String>[];
    if (title != null) changes.add('Title -> "${title!.trim()}"');
    if (description != null) changes.add('Description updated');
    if (rationale != null) changes.add('Rationale updated');
    if (clearLifeArea) {
      changes.add('Life area cleared');
    } else if (lifeAreaId != null) {
      changes.add('Life area changed');
    }
    if (clearTargetDate) {
      changes.add('Target date cleared');
    } else if (targetDate != null) {
      final d = targetDate!.toUtc();
      changes.add(
        'Target date -> ${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      );
    }
    if (status != null) changes.add('Status -> ${status!.label}');
    return changes;
  }
}

/// Immutable version snapshot recorded for every strategic goal revision.
@immutable
class GoalVersion {
  const GoalVersion({
    required this.id,
    required this.goalId,
    required this.versionNumber,
    required this.snapshotJson,
    required this.changeReason,
    required this.isEmergency,
    required this.effectiveAt,
    this.changeRequestId,
  });

  final String id;
  final String goalId;
  final int versionNumber;
  final String snapshotJson;
  final String changeReason;
  final String? changeRequestId;
  final bool isEmergency;
  final DateTime effectiveAt;

  Map<String, Object?> get snapshot =>
      jsonDecode(snapshotJson) as Map<String, Object?>;
}

/// Formal request to change a locked strategic goal (or emergency record).
@immutable
class GoalChangeRequest {
  const GoalChangeRequest({
    required this.id,
    required this.goalId,
    required this.requestedChangeJson,
    required this.reason,
    required this.submittedAt,
    required this.status,
    required this.isEmergency,
    this.emergencyCategory,
    this.monthlyReviewId,
    this.resultingVersionId,
    this.reviewedAt,
    this.reviewNote,
  });

  final String id;
  final String goalId;
  final String requestedChangeJson;
  final String reason;
  final DateTime submittedAt;
  final ChangeRequestStatus status;
  final bool isEmergency;
  final EmergencyCategory? emergencyCategory;
  final String? monthlyReviewId;
  final String? resultingVersionId;
  final DateTime? reviewedAt;
  final String? reviewNote;

  GoalChangePatch get patch => GoalChangePatch.fromJson(requestedChangeJson);
}

/// Immutable audit log entry.
@immutable
class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.payloadJson,
    required this.isEmergency,
    required this.occurredAt,
    this.actorId,
    this.reason,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String action;
  final String? actorId;
  final String payloadJson;
  final String? reason;
  final bool isEmergency;
  final DateTime occurredAt;
}
