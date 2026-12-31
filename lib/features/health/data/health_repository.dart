import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/health_models.dart';

/// Strictly local-only repository for personal health records.
///
/// Health data is never transmitted to analytics or external services.
class DriftHealthRepository {
  DriftHealthRepository(this._db);

  final AppDatabase _db;

  Stream<List<HealthAppointment>> watchAppointments() {
    final q = _db.select(_db.healthAppointments)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.scheduledAt)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => HealthAppointment(
              id: r.id,
              title: r.title,
              provider: r.provider,
              location: r.location,
              scheduledAt: r.scheduledAt,
              status: r.status,
              notes: r.notes,
            ),
          )
          .toList(),
    );
  }

  Future<void> addAppointment({
    required String id,
    required String title,
    String? provider,
    String? location,
    required DateTime scheduledAt,
    String notes = '',
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.healthAppointments)
        .insert(
          HealthAppointmentsCompanion.insert(
            id: id,
            title: title.trim(),
            provider: Value(
              provider?.trim().isEmpty == true ? null : provider?.trim(),
            ),
            location: Value(
              location?.trim().isEmpty == true ? null : location?.trim(),
            ),
            scheduledAt: scheduledAt.toUtc(),
            notes: Value(notes.trim()),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> markAppointmentStatus({
    required String id,
    required String status,
    required DateTime now,
  }) async {
    await (_db.update(
      _db.healthAppointments,
    )..where((t) => t.id.equals(id))).write(
      HealthAppointmentsCompanion(
        status: Value(status),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  Stream<List<HealthMedication>> watchMedications() {
    final q = _db.select(_db.healthMedications)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => HealthMedication(
              id: r.id,
              name: r.name,
              dosage: r.dosage,
              schedule: r.schedule,
              reminderEnabled: r.reminderEnabled,
              isActive: r.isActive,
              notes: r.notes,
            ),
          )
          .toList(),
    );
  }

  Future<void> addMedication({
    required String id,
    required String name,
    String dosage = '',
    String schedule = '',
    bool reminderEnabled = false,
    String notes = '',
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.healthMedications)
        .insert(
          HealthMedicationsCompanion.insert(
            id: id,
            name: name.trim(),
            dosage: Value(dosage.trim()),
            schedule: Value(schedule.trim()),
            reminderEnabled: Value(reminderEnabled),
            notes: Value(notes.trim()),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Stream<List<HealthRecord>> watchRecords() {
    final q = _db.select(_db.healthRecords)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.recordDate)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => HealthRecord(
              id: r.id,
              recordDate: r.recordDate,
              category: r.category,
              title: r.title,
              details: r.details,
            ),
          )
          .toList(),
    );
  }

  Future<void> addRecord({
    required String id,
    required String recordDate,
    required String category,
    required String title,
    String details = '',
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.healthRecords)
        .insert(
          HealthRecordsCompanion.insert(
            id: id,
            recordDate: recordDate,
            category: Value(category),
            title: title.trim(),
            details: Value(details.trim()),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Stream<List<HealthTask>> watchTasks() {
    final q = _db.select(_db.healthTasks)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.isCompleted)]);
    return q.watch().map(
      (rows) => rows
          .map(
            (r) => HealthTask(
              id: r.id,
              title: r.title,
              dueDate: r.dueDate,
              isCompleted: r.isCompleted,
              notes: r.notes,
            ),
          )
          .toList(),
    );
  }

  Future<void> addTask({
    required String id,
    required String title,
    String? dueDate,
    String notes = '',
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db
        .into(_db.healthTasks)
        .insert(
          HealthTasksCompanion.insert(
            id: id,
            title: title.trim(),
            dueDate: Value(dueDate),
            notes: Value(notes.trim()),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
  }

  Future<void> toggleTask({
    required String id,
    required bool isCompleted,
    required DateTime now,
  }) async {
    await (_db.update(_db.healthTasks)..where((t) => t.id.equals(id))).write(
      HealthTasksCompanion(
        isCompleted: Value(isCompleted),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }
}

final healthRepositoryProvider = Provider<DriftHealthRepository>((ref) {
  return DriftHealthRepository(ref.watch(appDatabaseProvider));
});

final healthAppointmentsProvider = StreamProvider<List<HealthAppointment>>((
  ref,
) {
  return ref.watch(healthRepositoryProvider).watchAppointments();
});

final healthMedicationsProvider = StreamProvider<List<HealthMedication>>((ref) {
  return ref.watch(healthRepositoryProvider).watchMedications();
});

final healthRecordsProvider = StreamProvider<List<HealthRecord>>((ref) {
  return ref.watch(healthRepositoryProvider).watchRecords();
});

final healthTasksProvider = StreamProvider<List<HealthTask>>((ref) {
  return ref.watch(healthRepositoryProvider).watchTasks();
});
