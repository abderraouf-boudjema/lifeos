import 'package:drift/drift.dart';

import 'goals_tables.dart';
import 'study_center_tables.dart';
import 'table_mixins.dart';

// --- Academic ---

@DataClassName('AcademicSubjectRow')
@TableIndex(name: 'idx_academic_subjects_deleted_at', columns: {#deletedAt})
class AcademicSubjects extends Table with SyncableTable {
  TextColumn get goalId => text().nullable().references(Goals, #id)();
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get code => text().nullable()();
  TextColumn get description => text().withDefault(const Constant(''))();
  RealColumn get targetHours => real().withDefault(const Constant(0))();
}

@DataClassName('AcademicResourceRow')
@TableIndex(name: 'idx_academic_resources_subject_id', columns: {#subjectId})
@TableIndex(name: 'idx_academic_resources_deleted_at', columns: {#deletedAt})
class AcademicResources extends Table with SyncableTable {
  TextColumn get subjectId =>
      text().nullable().references(AcademicSubjects, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();

  /// `book`, `paper`, `course`, `video`, `notes`, `link`.
  TextColumn get resourceType => text().withDefault(const Constant('book'))();
  TextColumn get reference => text().withDefault(const Constant(''))();

  /// `planned`, `in_progress`, `completed`.
  TextColumn get status => text().withDefault(const Constant('planned'))();
}

@DataClassName('StudyPlanRow')
@TableIndex(name: 'idx_study_plans_subject_id', columns: {#subjectId})
@TableIndex(name: 'idx_study_plans_deleted_at', columns: {#deletedAt})
class StudyPlans extends Table with SyncableTable {
  TextColumn get subjectId =>
      text().nullable().references(AcademicSubjects, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get startDate => text().withLength(min: 10, max: 10)();
  TextColumn get endDate => text().nullable()();
  IntColumn get weeklyTargetMinutes =>
      integer().withDefault(const Constant(180))();

  /// `active`, `paused`, `completed`.
  TextColumn get status => text().withDefault(const Constant('active'))();
}

/// Obsidian-style Markdown & Zettelkasten knowledge notes linked to Study Center subjects.
@DataClassName('AcademicNoteRow')
@TableIndex(name: 'idx_academic_notes_type', columns: {#noteType})
@TableIndex(name: 'idx_academic_notes_subject_id', columns: {#subjectId})
@TableIndex(name: 'idx_academic_notes_zettel_id', columns: {#zettelId})
@TableIndex(name: 'idx_academic_notes_deleted_at', columns: {#deletedAt})
class AcademicNotes extends Table with SyncableTable {
  TextColumn get subjectId =>
      text().nullable().references(StudySubjects, #id)();
  TextColumn get title => text().withLength(min: 1, max: 240)();
  TextColumn get content => text().withDefault(const Constant(''))();

  /// `fleeting`, `literature`, `permanent`, `moc`.
  TextColumn get noteType => text().withDefault(const Constant('permanent'))();
  TextColumn get zettelId => text().nullable()();
  TextColumn get sourceRef => text().nullable()();

  /// JSON-encoded lowercase tag list, e.g. `["physics","mechanics"]`.
  TextColumn get tags => text().withDefault(const Constant('[]'))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
}

/// Directed `[[wikilink]]` edges between [AcademicNotes] powering backlinks
/// and the interactive Zettelkasten knowledge graph.
@DataClassName('AcademicNoteLinkRow')
@TableIndex(name: 'idx_academic_note_links_source', columns: {#sourceNoteId})
@TableIndex(name: 'idx_academic_note_links_target', columns: {#targetNoteId})
@TableIndex(name: 'idx_academic_note_links_deleted_at', columns: {#deletedAt})
class AcademicNoteLinks extends Table with SyncableTable {
  TextColumn get sourceNoteId => text().references(AcademicNotes, #id)();
  TextColumn get targetNoteId => text().references(AcademicNotes, #id)();
}

// --- Quran ---

@DataClassName('QuranProgressRow')
@TableIndex(name: 'idx_quran_progress_surah', columns: {#surahNumber})
@TableIndex(name: 'idx_quran_progress_deleted_at', columns: {#deletedAt})
class QuranProgress extends Table with SyncableTable {
  IntColumn get surahNumber => integer()();
  TextColumn get surahName => text().withLength(min: 1, max: 80)();
  IntColumn get ayahFrom => integer().withDefault(const Constant(1))();
  IntColumn get ayahTo => integer()();
  IntColumn get totalAyahs => integer()();

  /// `memorized`, `in_progress`, `needs_revision`.
  TextColumn get status => text().withDefault(const Constant('in_progress'))();
  DateTimeColumn get lastRevisedAt => dateTime().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('QuranRevisionLogRow')
@TableIndex(name: 'idx_quran_revision_logs_date', columns: {#logDate})
@TableIndex(name: 'idx_quran_revision_logs_deleted_at', columns: {#deletedAt})
class QuranRevisionLogs extends Table with SyncableTable {
  TextColumn get logDate => text().withLength(min: 10, max: 10)();
  TextColumn get surahRange => text().withLength(min: 1, max: 160)();

  /// `new_memorization`, `recent_revision`, `long_term_revision`.
  TextColumn get revisionType =>
      text().withDefault(const Constant('recent_revision'))();
  IntColumn get durationMinutes => integer().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
}

@DataClassName('QuranTargetRow')
@TableIndex(name: 'idx_quran_targets_deleted_at', columns: {#deletedAt})
class QuranTargets extends Table with SyncableTable {
  /// `memorization`, `revision`, `reading`.
  TextColumn get targetType => text().withDefault(const Constant('revision'))();
  TextColumn get description => text().withLength(min: 1, max: 200)();
  IntColumn get dailyAmount => integer().withDefault(const Constant(1))();

  /// `ayahs`, `pages`, `minutes`.
  TextColumn get unit => text().withDefault(const Constant('pages'))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

@DataClassName('QuranReadingLogRow')
@TableIndex(name: 'idx_quran_reading_logs_date', columns: {#logDate})
@TableIndex(name: 'idx_quran_reading_logs_deleted_at', columns: {#deletedAt})
class QuranReadingLogs extends Table with SyncableTable {
  TextColumn get logDate => text().withLength(min: 10, max: 10)();
  TextColumn get startReference => text().withLength(min: 1, max: 120)();
  TextColumn get endReference => text().withLength(min: 1, max: 120)();
  RealColumn get pagesRead => real().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
}

// --- Private Local-Only Health ---

@DataClassName('HealthAppointmentRow')
@TableIndex(name: 'idx_health_appointments_at', columns: {#scheduledAt})
@TableIndex(name: 'idx_health_appointments_deleted_at', columns: {#deletedAt})
class HealthAppointments extends Table with SyncableTable {
  TextColumn get title => text().withLength(min: 1, max: 180)();
  TextColumn get provider => text().nullable()();
  TextColumn get location => text().nullable()();
  DateTimeColumn get scheduledAt => dateTime()();

  /// `upcoming`, `completed`, `cancelled`.
  TextColumn get status => text().withDefault(const Constant('upcoming'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('HealthMedicationRow')
@TableIndex(name: 'idx_health_medications_deleted_at', columns: {#deletedAt})
class HealthMedications extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get dosage => text().withDefault(const Constant(''))();
  TextColumn get schedule => text().withDefault(const Constant(''))();
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('HealthRecordRow')
@TableIndex(name: 'idx_health_records_date', columns: {#recordDate})
@TableIndex(name: 'idx_health_records_deleted_at', columns: {#deletedAt})
class HealthRecords extends Table with SyncableTable {
  TextColumn get recordDate => text().withLength(min: 10, max: 10)();

  /// `note`, `lab`, `symptom`, `measurement`, `document`.
  TextColumn get category => text().withDefault(const Constant('note'))();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get details => text().withDefault(const Constant(''))();
}

@DataClassName('HealthTaskRow')
@TableIndex(name: 'idx_health_tasks_deleted_at', columns: {#deletedAt})
class HealthTasks extends Table with SyncableTable {
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get dueDate => text().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}
