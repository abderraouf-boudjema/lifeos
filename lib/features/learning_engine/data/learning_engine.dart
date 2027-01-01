import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/id_generator.dart';
import '../domain/learning_models.dart';

class LearningEventResult {
  const LearningEventResult({
    required this.alreadyProcessed,
    required this.xpAwarded,
    required this.treeGrowthDelta,
    required this.unlockedAchievements,
  });

  final bool alreadyProcessed;
  final int xpAwarded;
  final double treeGrowthDelta;
  final List<String> unlockedAchievements;
}

class LearningStatsSummary {
  const LearningStatsSummary({
    required this.totalXp,
    required this.level,
    required this.xpInCurrentLevel,
    required this.xpForNextLevel,
    required this.unlockedAchievementCount,
    required this.masteredTopicsCount,
    required this.totalExercisesSolved,
  });

  final int totalXp;
  final int level;
  final int xpInCurrentLevel;
  final int xpForNextLevel;
  final int unlockedAchievementCount;
  final int masteredTopicsCount;
  final int totalExercisesSolved;
}

/// Unified, idempotent Learning Engine connecting Focus Room, Study Garden,
/// Achievements, Knowledge World, Personal Library, Constellation, and Study Space.
class LearningEngine {
  LearningEngine(this._db);

  final AppDatabase _db;

  static int levelForXp(int totalXp) {
    if (totalXp <= 0) return 1;
    // Smooth quadratic progression: level 2 at 100 XP, level 3 at 250 XP, etc.
    var level = 1;
    var threshold = 100;
    var remaining = totalXp;
    while (remaining >= threshold) {
      remaining -= threshold;
      level++;
      threshold += 50;
    }
    return level;
  }

  static ({int inLevel, int needed}) xpProgressForLevel(int totalXp) {
    var threshold = 100;
    var remaining = totalXp.clamp(0, 1 << 30);
    while (remaining >= threshold) {
      remaining -= threshold;
      threshold += 50;
    }
    return (inLevel: remaining, needed: threshold);
  }

  /// Ensures default Study Space items exist in SQLite without duplicating.
  Future<void> ensureDefaultSpaceItems(DateTime nowUtc) async {
    final now = nowUtc.toUtc();
    for (final def in LearningCatalog.spaceItems) {
      final existing = await (_db.select(_db.studySpaceItems)
            ..where((t) => t.itemKey.equals(def.key)))
          .getSingleOrNull();
      if (existing == null) {
        final unlockedByDefault = def.unlockedByAchievementKey == null;
        await _db.into(_db.studySpaceItems).insert(
              StudySpaceItemsCompanion.insert(
                id: const UuidV4Generator().nextId(),
                itemKey: def.key,
                name: def.name,
                category: def.category,
                isUnlocked: Value(unlockedByDefault),
                isPlaced: Value(unlockedByDefault),
                posX: Value(def.defaultX),
                posY: Value(def.defaultY),
                unlockedByAchievementKey: Value(def.unlockedByAchievementKey),
                unlockedAt: Value(unlockedByDefault ? now : null),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
    }
  }

  /// Idempotent handler for `study_session_completed`.
  ///
  /// Never rewards 0-duration or unverified sessions; prevents duplicate XP
  /// or duplicate tree growth via unique `idempotencyKey`.
  Future<LearningEventResult> processStudySessionCompleted({
    required String sessionId,
    required int actualStudySeconds,
    required String? subjectId,
    required String? topicId,
    required String sessionType,
    required int exercisesSolved,
    required int pagesRead,
    required String selectedTreeSpecies,
    required DateTime nowUtc,
  }) async {
    final idempotencyKey = 'study_session_completed:$sessionId';
    return _db.transaction(() async {
      final existing = await (_db.select(_db.studyEvents)
            ..where((t) => t.idempotencyKey.equals(idempotencyKey)))
          .getSingleOrNull();
      if (existing != null) {
        return LearningEventResult(
          alreadyProcessed: true,
          xpAwarded: existing.xpAwarded,
          treeGrowthDelta: 0.0,
          unlockedAchievements: const [],
        );
      }

      // Verified activity check: require at least 60s of study OR verified
      // exercises/pages. Never reward simply leaving an empty timer.
      final studyMinutes = actualStudySeconds ~/ 60;
      if (studyMinutes < 1 && exercisesSolved <= 0 && pagesRead <= 0) {
        return const LearningEventResult(
          alreadyProcessed: false,
          xpAwarded: 0,
          treeGrowthDelta: 0.0,
          unlockedAchievements: [],
        );
      }

      final now = nowUtc.toUtc();
      // Capped per-session XP to prevent farming.
      final timeXp = (studyMinutes * 2).clamp(0, 240);
      final exerciseXp = (exercisesSolved * 8).clamp(0, 200);
      final pageXp = (pagesRead * 2).clamp(0, 100);
      final totalXp = (timeXp + exerciseXp + pageXp).clamp(5, 450);

      final eventId = const UuidV4Generator().nextId();
      await _db.into(_db.studyEvents).insert(
            StudyEventsCompanion.insert(
              id: eventId,
              eventType: 'study_session_completed',
              idempotencyKey: idempotencyKey,
              payloadJson: Value(
                jsonEncode({
                  'sessionId': sessionId,
                  'studyMinutes': studyMinutes,
                  'exercisesSolved': exercisesSolved,
                  'pagesRead': pagesRead,
                  'sessionType': sessionType,
                }),
              ),
              xpAwarded: Value(totalXp),
              processedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );

      await _db.into(_db.xpLedger).insert(
            XpLedgerCompanion.insert(
              id: const UuidV4Generator().nextId(),
              eventId: eventId,
              sourceType: 'study_session',
              sourceId: sessionId,
              subjectId: Value(subjectId),
              amount: totalXp,
              reason:
                  'Completed ${StudySessionType.fromDb(sessionType).label} '
                  '(${studyMinutes}m, $exercisesSolved exercises)',
              awardedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Deterministic tree growth delta.
      final growthDelta =
          ((studyMinutes / 120.0) * 0.45 + exercisesSolved * 0.015)
              .clamp(0.04, 0.55);

      final tree = await (_db.select(_db.studyForestTrees)
            ..where((t) =>
                t.studySessionId.equals(sessionId) & t.deletedAt.isNull()))
          .getSingleOrNull();
      if (tree != null) {
        final nextProgress = (tree.growthProgress + growthDelta).clamp(0.06, 1.0);
        await (_db.update(_db.studyForestTrees)
              ..where((t) => t.id.equals(tree.id)))
            .write(
          StudyForestTreesCompanion(
            growthProgress: Value(nextProgress),
            completionStatus: const Value('completed'),
            sessionDuration: Value(actualStudySeconds),
            updatedAt: Value(now),
          ),
        );
        await _db.into(_db.treeGrowthEvents).insert(
              TreeGrowthEventsCompanion.insert(
                id: const UuidV4Generator().nextId(),
                treeId: tree.id,
                eventId: Value(eventId),
                sessionId: Value(sessionId),
                growthDelta: growthDelta,
                xpDelta: Value(totalXp),
                reason: 'Verified study session completed',
                recordedAt: now,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      // Update linked topic if any.
      if (topicId != null && topicId.isNotEmpty) {
        final topic = await (_db.select(_db.studyTopics)
              ..where((t) => t.id.equals(topicId)))
            .getSingleOrNull();
        if (topic != null) {
          final nextExercises = topic.exercisesSolved + exercisesSolved;
          final nextRev =
              topic.revisionCount + (sessionType == 'revision' ? 1 : 0);
          var nextState = TopicMasteryState.fromDb(topic.masteryState);
          if (nextState == TopicMasteryState.notStarted) {
            nextState = TopicMasteryState.learning;
          }
          if (nextExercises >= 5 && nextState == TopicMasteryState.learning) {
            nextState = TopicMasteryState.practicing;
          }
          await (_db.update(_db.studyTopics)
                ..where((t) => t.id.equals(topic.id)))
              .write(
            StudyTopicsCompanion(
              exercisesSolved: Value(nextExercises),
              revisionCount: Value(nextRev),
              masteryState: Value(nextState.dbValue),
              lastStudiedAt: Value(now),
              updatedAt: Value(now),
            ),
          );
        }
      }

      final unlocked = await _evaluateAchievements(eventId: eventId, now: now);
      return LearningEventResult(
        alreadyProcessed: false,
        xpAwarded: totalXp,
        treeGrowthDelta: growthDelta,
        unlockedAchievements: unlocked,
      );
    });
  }

  /// Records evidence-based topic mastery and emits `topic_mastery_updated`.
  Future<LearningEventResult> recordMasteryEvidence({
    required String topicId,
    String? sessionId,
    required String evidenceType,
    required int exercisesAttempted,
    required int exercisesCorrect,
    required double score,
    String notes = '',
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    final recordId = const UuidV4Generator().nextId();
    final idempotencyKey = 'mastery_record:$recordId';

    return _db.transaction(() async {
      await _db.into(_db.masteryRecords).insert(
            MasteryRecordsCompanion.insert(
              id: recordId,
              topicId: topicId,
              sessionId: Value(sessionId),
              evidenceType: Value(evidenceType),
              exercisesAttempted: Value(exercisesAttempted),
              exercisesCorrect: Value(exercisesCorrect),
              score: Value(score.clamp(0.0, 1.0)),
              notes: Value(notes),
              recordedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );

      final topic = await (_db.select(_db.studyTopics)
            ..where((t) => t.id.equals(topicId)))
          .getSingleOrNull();
      if (topic != null) {
        final totalExercises = topic.exercisesSolved + exercisesCorrect;
        final blendedScore = ((topic.masteryScore * 0.5) + (score * 0.5))
            .clamp(0.0, 1.0);
        TopicMasteryState nextState;
        if (blendedScore >= 0.85 && totalExercises >= 10) {
          nextState = TopicMasteryState.mastered;
        } else if (evidenceType == 'revision' || blendedScore >= 0.7) {
          nextState = TopicMasteryState.reviewing;
        } else if (totalExercises >= 3) {
          nextState = TopicMasteryState.practicing;
        } else {
          nextState = TopicMasteryState.learning;
        }

        await (_db.update(_db.studyTopics)
              ..where((t) => t.id.equals(topicId)))
            .write(
          StudyTopicsCompanion(
            exercisesSolved: Value(totalExercises),
            masteryScore: Value(blendedScore),
            masteryState: Value(nextState.dbValue),
            lastStudiedAt: Value(now),
            nextRevisionAt: Value(
              now.add(Duration(days: nextState == TopicMasteryState.mastered ? 14 : 3)),
            ),
            updatedAt: Value(now),
          ),
        );
      }

      final xp = (exercisesCorrect * 6 + (score * 25).round()).clamp(5, 150);
      final eventId = const UuidV4Generator().nextId();
      await _db.into(_db.studyEvents).insert(
            StudyEventsCompanion.insert(
              id: eventId,
              eventType: 'topic_mastery_updated',
              idempotencyKey: idempotencyKey,
              payloadJson: Value(
                jsonEncode({'topicId': topicId, 'score': score}),
              ),
              xpAwarded: Value(xp),
              processedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _db.into(_db.xpLedger).insert(
            XpLedgerCompanion.insert(
              id: const UuidV4Generator().nextId(),
              eventId: eventId,
              sourceType: 'mastery_evidence',
              sourceId: recordId,
              subjectId: Value(topic?.subjectId),
              amount: xp,
              reason: 'Mastery evidence ($evidenceType)',
              awardedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );

      final unlocked = await _evaluateAchievements(eventId: eventId, now: now);
      return LearningEventResult(
        alreadyProcessed: false,
        xpAwarded: xp,
        treeGrowthDelta: 0.0,
        unlockedAchievements: unlocked,
      );
    });
  }

  /// Idempotent handler for `book_completed`.
  Future<LearningEventResult> processBookCompleted({
    required String resourceId,
    required String title,
    required DateTime nowUtc,
  }) async {
    final idempotencyKey = 'book_completed:$resourceId';
    return _db.transaction(() async {
      final existing = await (_db.select(_db.studyEvents)
            ..where((t) => t.idempotencyKey.equals(idempotencyKey)))
          .getSingleOrNull();
      if (existing != null) {
        return LearningEventResult(
          alreadyProcessed: true,
          xpAwarded: existing.xpAwarded,
          treeGrowthDelta: 0.0,
          unlockedAchievements: const [],
        );
      }

      final now = nowUtc.toUtc();
      const xp = 120;
      final eventId = const UuidV4Generator().nextId();
      await _db.into(_db.studyEvents).insert(
            StudyEventsCompanion.insert(
              id: eventId,
              eventType: 'book_completed',
              idempotencyKey: idempotencyKey,
              payloadJson: Value(jsonEncode({'resourceId': resourceId})),
              xpAwarded: const Value(xp),
              processedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _db.into(_db.xpLedger).insert(
            XpLedgerCompanion.insert(
              id: const UuidV4Generator().nextId(),
              eventId: eventId,
              sourceType: 'library_book',
              sourceId: resourceId,
              amount: xp,
              reason: 'Completed resource: $title',
              awardedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
      final unlocked = await _evaluateAchievements(eventId: eventId, now: now);
      return LearningEventResult(
        alreadyProcessed: false,
        xpAwarded: xp,
        treeGrowthDelta: 0.0,
        unlockedAchievements: unlocked,
      );
    });
  }

  Future<List<String>> _evaluateAchievements({
    required String eventId,
    required DateTime now,
  }) async {
    await ensureDefaultSpaceItems(now);
    final unlockedNow = <String>[];

    final existingKeys = (await (_db.select(_db.userAchievements)
              ..where((t) => t.deletedAt.isNull()))
            .get())
        .map((r) => r.achievementKey)
        .toSet();

    final completedSessions = await (_db.select(_db.studySessions)
          ..where((t) => t.deletedAt.isNull() & t.status.equals('completed')))
        .get();
    final topics = await (_db.select(_db.studyTopics)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final resources = await (_db.select(_db.academicResources)
          ..where((t) => t.deletedAt.isNull() & t.status.equals('completed')))
        .get();
    final notes = await (_db.select(_db.academicNotes)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final trees = await (_db.select(_db.studyForestTrees)
          ..where((t) => t.deletedAt.isNull()))
        .get();

    final totalExercises =
        topics.fold<int>(0, (s, t) => s + t.exercisesSolved) +
            completedSessions.fold<int>(0, (s, sess) => s + sess.exercisesSolved);
    final masteredTopics =
        topics.where((t) => t.masteryState == 'mastered').length;
    final matureTrees = trees.where((t) => t.growthProgress >= 0.72).length;
    final researchSessions = completedSessions
        .where((s) => s.sessionType == 'research' || s.subject.toLowerCase().contains('physics'))
        .length;

    final conditions = <String, bool>{
      'first_steps': completedSessions.isNotEmpty,
      'deep_thinker': completedSessions.length >= 20,
      'problem_solver': totalExercises >= 100,
      'bookworm': resources.isNotEmpty,
      'mathematician': masteredTopics >= 10,
      'physicist_lens': researchSessions >= 5,
      'researcher': completedSessions.any((s) => s.sessionType == 'research'),
      'knowledge_architect': notes.length >= 15,
      'garden_keeper': matureTrees >= 5,
    };

    for (final def in LearningCatalog.achievements) {
      if (existingKeys.contains(def.key)) continue;
      if (conditions[def.key] != true) continue;

      await _db.into(_db.userAchievements).insert(
            UserAchievementsCompanion.insert(
              id: const UuidV4Generator().nextId(),
              achievementKey: def.key,
              title: def.title,
              category: def.category,
              description: def.description,
              xpReward: Value(def.xpReward),
              unlockedAt: now,
              eventId: Value(eventId),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _db.into(_db.xpLedger).insert(
            XpLedgerCompanion.insert(
              id: const UuidV4Generator().nextId(),
              eventId: eventId,
              sourceType: 'achievement',
              sourceId: def.key,
              amount: def.xpReward,
              reason: 'Achievement unlocked: ${def.title}',
              awardedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
      if (def.unlocksSpaceItemKey != null) {
        await (_db.update(_db.studySpaceItems)
              ..where((t) => t.itemKey.equals(def.unlocksSpaceItemKey!)))
            .write(
          StudySpaceItemsCompanion(
            isUnlocked: const Value(true),
            isPlaced: const Value(true),
            unlockedAt: Value(now),
            updatedAt: Value(now),
          ),
        );
      }
      unlockedNow.add(def.title);
    }

    return unlockedNow;
  }
}

final learningEngineProvider = Provider<LearningEngine>((ref) {
  return LearningEngine(ref.watch(appDatabaseProvider));
});

final xpLedgerStreamProvider = StreamProvider<List<XpLedgerRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.xpLedger)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.desc(t.awardedAt)]))
      .watch();
});

final userAchievementsStreamProvider =
    StreamProvider<List<UserAchievementRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.userAchievements)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.desc(t.unlockedAt)]))
      .watch();
});

final studyTopicsStreamProvider = StreamProvider<List<StudyTopicRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.studyTopics)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
      .watch();
});

final studyWorldsStreamProvider = StreamProvider<List<StudyWorldRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.studyWorlds)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
      .watch();
});

final studyRegionsStreamProvider = StreamProvider<List<StudyRegionRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.studyRegions)
        ..where((t) => t.deletedAt.isNull())
        ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
      .watch();
});

final studySpaceItemsStreamProvider =
    StreamProvider<List<StudySpaceItemRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.studySpaceItems)
        ..where((t) => t.deletedAt.isNull()))
      .watch();
});

final knowledgeRelationsStreamProvider =
    StreamProvider<List<KnowledgeRelationRow>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.knowledgeRelations)
        ..where((t) => t.deletedAt.isNull()))
      .watch();
});

final learningStatsSummaryProvider = Provider<LearningStatsSummary>((ref) {
  final xpRows = ref.watch(xpLedgerStreamProvider).value ?? const [];
  final achievements =
      ref.watch(userAchievementsStreamProvider).value ?? const [];
  final topics = ref.watch(studyTopicsStreamProvider).value ?? const [];

  final totalXp = xpRows.fold<int>(0, (s, r) => s + r.amount);
  final level = LearningEngine.levelForXp(totalXp);
  final prog = LearningEngine.xpProgressForLevel(totalXp);
  final mastered = topics.where((t) => t.masteryState == 'mastered').length;
  final exercises = topics.fold<int>(0, (s, t) => s + t.exercisesSolved);

  return LearningStatsSummary(
    totalXp: totalXp,
    level: level,
    xpInCurrentLevel: prog.inLevel,
    xpForNextLevel: prog.needed,
    unlockedAchievementCount: achievements.length,
    masteredTopicsCount: mastered,
    totalExercisesSolved: exercises,
  );
});
