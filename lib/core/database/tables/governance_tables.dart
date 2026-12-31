import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// Structured monthly governance reviews where pending goal changes are decided.
@DataClassName('MonthlyReviewRow')
@TableIndex(
  name: 'idx_monthly_reviews_year_month',
  columns: {#reviewYear, #reviewMonth},
  unique: true,
)
@TableIndex(name: 'idx_monthly_reviews_deleted_at', columns: {#deletedAt})
class MonthlyReviews extends Table with SyncableTable {
  IntColumn get reviewYear => integer()();
  IntColumn get reviewMonth => integer()();
  DateTimeColumn get conductedAt => dateTime().nullable()();

  /// `draft`, `in_progress`, `completed`.
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get summary => text().withDefault(const Constant(''))();
  TextColumn get nextMonthPrioritiesJson =>
      text().withDefault(const Constant('[]'))();
}

/// Append-only audit log recording goal changes, rejections, and emergency overrides.
@DataClassName('AuditLogRow')
@TableIndex(name: 'idx_audit_logs_entity', columns: {#entityType, #entityId})
@TableIndex(name: 'idx_audit_logs_occurred_at', columns: {#occurredAt})
class AuditLogs extends Table with SyncableTable {
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get action => text()();
  TextColumn get actorId => text().nullable()();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();
  TextColumn get reason => text().nullable()();
  BoolColumn get isEmergency => boolean().withDefault(const Constant(false))();
  DateTimeColumn get occurredAt => dateTime()();
}

/// Local outbox reserved for future cloud synchronization (Phase 6).
///
/// Not consumed in version 1; kept in schema so sync can be layered cleanly.
@DataClassName('SyncOutboxRow')
@TableIndex(name: 'idx_sync_outbox_processed_at', columns: {#processedAt})
@TableIndex(name: 'idx_sync_outbox_entity', columns: {#entityType, #entityId})
class SyncOutbox extends Table with SyncableTable {
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();

  /// `upsert` or `soft_delete`.
  TextColumn get operation => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get enqueuedAt => dateTime()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get processedAt => dateTime().nullable()();
}
