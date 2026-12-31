import 'package:drift/drift.dart';

/// Standard identity, timestamp, soft-delete, and future sync metadata columns.
///
/// Applied across domain tables so every record has a UUID primary key and is
/// structurally ready for multi-user cloud sync in Phase 6 without running sync
/// in version 1.
mixin SyncableTable on Table {
  /// UUID v4 primary key.
  TextColumn get id => text()();

  /// Reserved for future multi-user support; null in single-user local v1.
  TextColumn get ownerId => text().nullable()();

  /// Creation timestamp (UTC).
  DateTimeColumn get createdAt => dateTime()();

  /// Last modification timestamp (UTC).
  DateTimeColumn get updatedAt => dateTime()();

  /// Soft-delete tombstone (UTC); null while active.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Future sync state: `local_only`, `pending_sync`, `synced`, `conflict`.
  TextColumn get syncStatus =>
      text().withDefault(const Constant('local_only'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
