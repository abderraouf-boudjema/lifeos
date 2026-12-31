import 'package:flutter/material.dart';

import '../../../core/theme/design_tokens.dart';

/// Zettelkasten note taxonomy matching Obsidian-style workflows.
enum AcademicNoteType {
  fleeting('fleeting', 'Fleeting', 'Quick raw capture'),
  literature('literature', 'Literature', 'Source / paper summary'),
  permanent('permanent', 'Permanent', 'Atomic linked idea'),
  moc('moc', 'MOC', 'Map of Content / Index');

  const AcademicNoteType(this.dbValue, this.label, this.description);

  final String dbValue;
  final String label;
  final String description;

  Color get color => switch (this) {
        AcademicNoteType.fleeting => LifeOsTokens.warning,
        AcademicNoteType.literature => LifeOsTokens.highlightCyan,
        AcademicNoteType.permanent => LifeOsTokens.secondary,
        AcademicNoteType.moc => LifeOsTokens.success,
      };

  static AcademicNoteType fromDbValue(String value) =>
      AcademicNoteType.values.firstWhere(
        (t) => t.dbValue == value,
        orElse: () => AcademicNoteType.permanent,
      );
}

@immutable
class AcademicNote {
  const AcademicNote({
    required this.id,
    required this.title,
    required this.content,
    required this.noteType,
    required this.tags,
    required this.isPinned,
    required this.createdAt,
    required this.updatedAt,
    this.subjectId,
    this.zettelId,
    this.sourceRef,
    this.deletedAt,
  });

  final String id;
  final String? subjectId;
  final String title;
  final String content;
  final AcademicNoteType noteType;
  final String? zettelId;
  final String? sourceRef;
  final List<String> tags;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

@immutable
class AcademicNoteLink {
  const AcademicNoteLink({
    required this.id,
    required this.sourceNoteId,
    required this.targetNoteId,
  });

  final String id;
  final String sourceNoteId;
  final String targetNoteId;
}
