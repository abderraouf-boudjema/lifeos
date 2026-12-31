import 'dart:convert';

import 'study_models.dart';

/// Pure RFC 4180 CSV and JSON exporter for Study Journal records.
final class StudyExporter {
  StudyExporter._();

  static String toCsv({
    required List<StudyCenterSession> sessions,
    Map<String, String> projectNames = const {},
  }) {
    final buf = StringBuffer();
    buf.writeln(
      'id,started_at,ended_at,subject,project,topic,timer_mode,status,'
      'actual_study_seconds,break_seconds,completed_rounds,notes',
    );
    for (final s in sessions) {
      final project =
          s.projectId != null ? (projectNames[s.projectId!] ?? '') : '';
      buf.writeln(
        [
          _csvField(s.id),
          _csvField(s.startedAt.toUtc().toIso8601String()),
          _csvField(s.endedAt?.toUtc().toIso8601String() ?? ''),
          _csvField(s.subject),
          _csvField(project),
          _csvField(s.topic),
          _csvField(s.timerMode.dbValue),
          _csvField(s.status.dbValue),
          s.effectiveStudySeconds.toString(),
          s.breakSeconds.toString(),
          s.completedRounds.toString(),
          _csvField(s.notes),
        ].join(','),
      );
    }
    return buf.toString();
  }

  static String toJson({
    required List<StudyCenterSession> sessions,
    required Map<String, List<StudyPauseInterval>> pausesBySession,
    required DateTime exportedAtUtc,
    Map<String, String> projectNames = const {},
  }) {
    final payload = <String, Object?>{
      'format': 'lifeos-study-journal',
      'version': 1,
      'exportedAt': exportedAtUtc.toUtc().toIso8601String(),
      'sessionCount': sessions.length,
      'sessions': sessions
          .map(
            (s) => <String, Object?>{
              'id': s.id,
              'subjectId': s.subjectId,
              'subject': s.subject,
              'projectId': s.projectId,
              'projectName':
                  s.projectId != null ? projectNames[s.projectId!] : null,
              'topic': s.topic,
              'timerMode': s.timerMode.dbValue,
              'status': s.status.dbValue,
              'startedAt': s.startedAt.toUtc().toIso8601String(),
              'endedAt': s.endedAt?.toUtc().toIso8601String(),
              'actualStudySeconds': s.effectiveStudySeconds,
              'breakSeconds': s.breakSeconds,
              'completedRounds': s.completedRounds,
              'notes': s.notes,
              'pauses': (pausesBySession[s.id] ?? const [])
                  .map(
                    (p) => <String, Object?>{
                      'id': p.id,
                      'kind': p.pauseKind.dbValue,
                      'pausedAt': p.pausedAt.toUtc().toIso8601String(),
                      'resumedAt': p.resumedAt?.toUtc().toIso8601String(),
                    },
                  )
                  .toList(growable: false),
              'createdAt': s.createdAt.toUtc().toIso8601String(),
              'updatedAt': s.updatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static String _csvField(String raw) {
    final needsQuote =
        raw.contains(',') || raw.contains('"') || raw.contains('\n');
    if (!needsQuote) return raw;
    return '"${raw.replaceAll('"', '""')}"';
  }
}
