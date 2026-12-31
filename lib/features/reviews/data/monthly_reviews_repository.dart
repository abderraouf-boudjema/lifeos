import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/monthly_review_item.dart';

class DriftMonthlyReviewsRepository {
  DriftMonthlyReviewsRepository(this._db);

  final AppDatabase _db;

  Stream<List<MonthlyReviewItem>> watchReviews() {
    final q = _db.select(_db.monthlyReviews)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.reviewYear),
        (t) => OrderingTerm.desc(t.reviewMonth),
      ]);
    return q.watch().map((rows) => rows.map(_map).toList());
  }

  Future<MonthlyReviewItem> openOrCreateReview({
    required String id,
    required int year,
    required int month,
    required DateTime now,
  }) async {
    final existing =
        await (_db.select(_db.monthlyReviews)..where(
              (t) =>
                  t.reviewYear.equals(year) &
                  t.reviewMonth.equals(month) &
                  t.deletedAt.isNull(),
            ))
            .getSingleOrNull();

    if (existing != null) {
      return _map(existing);
    }

    final utcNow = now.toUtc();
    await _db
        .into(_db.monthlyReviews)
        .insert(
          MonthlyReviewsCompanion.insert(
            id: id,
            reviewYear: year,
            reviewMonth: month,
            conductedAt: Value(utcNow),
            status: Value(MonthlyReviewStatus.inProgress.dbValue),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );

    return MonthlyReviewItem(
      id: id,
      reviewYear: year,
      reviewMonth: month,
      conductedAt: utcNow,
      status: MonthlyReviewStatus.inProgress,
      summary: '',
      nextMonthPriorities: const [],
    );
  }

  Future<void> saveReview({
    required String id,
    required String summary,
    required List<String> nextMonthPriorities,
    required MonthlyReviewStatus status,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.monthlyReviews)..where((t) => t.id.equals(id))).write(
      MonthlyReviewsCompanion(
        summary: Value(summary.trim()),
        nextMonthPrioritiesJson: Value(
          jsonEncode(
            nextMonthPriorities
                .map((p) => p.trim())
                .where((p) => p.isNotEmpty)
                .toList(growable: false),
          ),
        ),
        status: Value(status.dbValue),
        conductedAt: status == MonthlyReviewStatus.completed
            ? Value(utcNow)
            : const Value.absent(),
        updatedAt: Value(utcNow),
      ),
    );
  }

  MonthlyReviewItem _map(MonthlyReviewRow row) => MonthlyReviewItem(
    id: row.id,
    reviewYear: row.reviewYear,
    reviewMonth: row.reviewMonth,
    conductedAt: row.conductedAt,
    status: MonthlyReviewStatus.fromDbValue(row.status),
    summary: row.summary,
    nextMonthPriorities: MonthlyReviewItem.decodePriorities(
      row.nextMonthPrioritiesJson,
    ),
  );
}

final monthlyReviewsRepositoryProvider =
    Provider<DriftMonthlyReviewsRepository>((ref) {
      return DriftMonthlyReviewsRepository(ref.watch(appDatabaseProvider));
    });

final monthlyReviewsStreamProvider = StreamProvider<List<MonthlyReviewItem>>((
  ref,
) {
  return ref.watch(monthlyReviewsRepositoryProvider).watchReviews();
});
