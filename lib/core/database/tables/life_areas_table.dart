import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// High-level life domains that organize strategic goals, habits, and projects.
@DataClassName('LifeAreaRow')
@TableIndex(name: 'idx_life_areas_deleted_at', columns: {#deletedAt})
@TableIndex(name: 'idx_life_areas_owner_id', columns: {#ownerId})
class LifeAreas extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get colorHex => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}
