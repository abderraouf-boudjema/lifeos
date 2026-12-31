import 'package:flutter/services.dart';

import '../domain/study_export.dart';
import '../domain/study_models.dart';
import 'drift_study_center_repository.dart';
import 'study_export_io.dart'
    if (dart.library.js_interop) 'study_export_web.dart' as export_platform;

enum StudyExportFormat {
  csv('csv', 'CSV', 'text/csv'),
  json('json', 'JSON', 'application/json');

  const StudyExportFormat(this.extension, this.label, this.mimeType);

  final String extension;
  final String label;
  final String mimeType;
}

class StudyExportResult {
  const StudyExportResult({
    required this.content,
    required this.filename,
    this.savedPath,
  });

  final String content;
  final String filename;
  final String? savedPath;
}

/// Coordinates RFC 4180 CSV and JSON export across Android, Linux, and Web.
class StudyExportService {
  StudyExportService(this._repo);

  final DriftStudyCenterRepository _repo;

  Future<StudyExportResult> buildExport({
    required List<StudyCenterSession> sessions,
    required Map<String, String> projectNames,
    required StudyExportFormat format,
    required DateTime nowUtc,
  }) async {
    final stamp = nowUtc
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final filename = 'lifeos_study_journal_$stamp.${format.extension}';

    final String content;
    if (format == StudyExportFormat.csv) {
      content = StudyExporter.toCsv(
        sessions: sessions,
        projectNames: projectNames,
      );
    } else {
      final pauses = await _repo.loadAllPausesBySession();
      content = StudyExporter.toJson(
        sessions: sessions,
        pausesBySession: pauses,
        exportedAtUtc: nowUtc,
        projectNames: projectNames,
      );
    }

    return StudyExportResult(content: content, filename: filename);
  }

  Future<void> copyToClipboard(StudyExportResult result) async {
    await Clipboard.setData(ClipboardData(text: result.content));
  }

  /// Saves locally (Android/Linux) and opens share sheet where supported.
  /// Returns saved file path on desktop/mobile, or `null` on web.
  Future<String?> saveAndShare(
    StudyExportResult result,
    StudyExportFormat format,
  ) {
    return export_platform.saveAndShareExport(
      content: result.content,
      filename: result.filename,
      mimeType: format.mimeType,
      label: format.label,
    );
  }
}
