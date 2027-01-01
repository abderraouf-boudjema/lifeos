import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/id_generator.dart';

enum CaptureType {
  idea('idea', 'Idea'),
  task('task', 'Task'),
  note('note', 'Note'),
  link('link', 'Link'),
  reminder('reminder', 'Reminder'),
  research('research', 'Research'),
  review('review', 'Review Later');

  const CaptureType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static CaptureType fromDb(String value) => CaptureType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => CaptureType.idea,
      );
}

class QuickCaptureRepository {
  QuickCaptureRepository(this._db);

  final AppDatabase _db;

  Stream<List<QuickCaptureItemRow>> watchInbox() {
    return (_db.select(_db.quickCaptureItems)
          ..where((t) => t.deletedAt.isNull() & t.triageStatus.equals('inbox'))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<List<QuickCaptureItemRow>> watchAll() {
    return (_db.select(_db.quickCaptureItems)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<String> capture({
    required String title,
    String content = '',
    CaptureType type = CaptureType.idea,
    String? sourceUrl,
    List<String> tags = const [],
    required DateTime nowUtc,
  }) async {
    final id = const UuidV4Generator().nextId();
    final now = nowUtc.toUtc();
    await _db.into(_db.quickCaptureItems).insert(
          QuickCaptureItemsCompanion.insert(
            id: id,
            title: title.trim(),
            content: Value(content.trim()),
            captureType: Value(type.dbValue),
            sourceUrl: Value(sourceUrl?.trim().isEmpty ?? true ? null : sourceUrl!.trim()),
            tagsJson: Value(jsonEncode(tags)),
            triageStatus: const Value('inbox'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> markProcessed({
    required String id,
    String? promotedEntityType,
    String? promotedEntityId,
    required DateTime nowUtc,
  }) async {
    await (_db.update(_db.quickCaptureItems)..where((t) => t.id.equals(id)))
        .write(
      QuickCaptureItemsCompanion(
        triageStatus: const Value('processed'),
        promotedEntityType: Value(promotedEntityType),
        promotedEntityId: Value(promotedEntityId),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  Future<void> archive({required String id, required DateTime nowUtc}) async {
    await (_db.update(_db.quickCaptureItems)..where((t) => t.id.equals(id)))
        .write(
      QuickCaptureItemsCompanion(
        triageStatus: const Value('archived'),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  Future<String> promoteToTask({
    required QuickCaptureItemRow item,
    required DateTime nowUtc,
  }) async {
    final taskId = const UuidV4Generator().nextId();
    final now = nowUtc.toUtc();
    await _db.transaction(() async {
      await _db.into(_db.tasks).insert(
            TasksCompanion.insert(
              id: taskId,
              title: item.title,
              notes: Value(item.content),
              priority: const Value('medium'),
              status: const Value('todo'),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await markProcessed(
        id: item.id,
        promotedEntityType: 'task',
        promotedEntityId: taskId,
        nowUtc: now,
      );
    });
    return taskId;
  }

  Future<String> promoteToNote({
    required QuickCaptureItemRow item,
    required DateTime nowUtc,
  }) async {
    final noteId = const UuidV4Generator().nextId();
    final now = nowUtc.toUtc();
    await _db.transaction(() async {
      await _db.into(_db.academicNotes).insert(
            AcademicNotesCompanion.insert(
              id: noteId,
              title: item.title,
              content: Value(
                item.sourceUrl != null
                    ? '${item.content}\n\nSource: ${item.sourceUrl}'
                    : item.content,
              ),
              noteType: const Value('fleeting'),
              tags: Value(item.tagsJson),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await markProcessed(
        id: item.id,
        promotedEntityType: 'academic_note',
        promotedEntityId: noteId,
        nowUtc: now,
      );
    });
    return noteId;
  }
}

final quickCaptureRepositoryProvider = Provider<QuickCaptureRepository>((ref) {
  return QuickCaptureRepository(ref.watch(appDatabaseProvider));
});

final inboxItemsStreamProvider =
    StreamProvider<List<QuickCaptureItemRow>>((ref) {
  return ref.watch(quickCaptureRepositoryProvider).watchInbox();
});
