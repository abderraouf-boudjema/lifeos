import 'package:flutter/foundation.dart';

import 'study_models.dart';

/// Growth maturity stages derived purely from session duration.
/// Used as the read-only data contract for the future Phase 4 3D Focus Forest.
enum ForestGrowthStage {
  seedling('Seedling', 0),
  sapling('Sapling', 15 * 60),
  youngTree('Young Tree', 30 * 60),
  matureTree('Mature Tree', 60 * 60),
  ancientTree('Ancient Tree', 120 * 60);

  const ForestGrowthStage(this.label, this.minStudySeconds);

  final String label;
  final int minStudySeconds;

  static ForestGrowthStage forDurationSeconds(int seconds) {
    if (seconds >= ancientTree.minStudySeconds) return ancientTree;
    if (seconds >= matureTree.minStudySeconds) return matureTree;
    if (seconds >= youngTree.minStudySeconds) return youngTree;
    if (seconds >= sapling.minStudySeconds) return sapling;
    return seedling;
  }
}

/// Immutable representation of a single planted tree derived from a completed
/// [StudyCenterSession]. No rendering code or Flutter widgets belong here.
@immutable
class ForestTreeSnapshot {
  const ForestTreeSnapshot({
    required this.sessionId,
    required this.subjectName,
    required this.colorHex,
    required this.plantedAt,
    required this.studySeconds,
    required this.stage,
  });

  final String sessionId;
  final String subjectName;
  final String colorHex;
  final DateTime plantedAt;
  final int studySeconds;
  final ForestGrowthStage stage;
}

/// Aggregate read-only state handed to any future Focus Forest renderer.
@immutable
class FocusForestState {
  const FocusForestState({
    required this.trees,
    required this.totalStudySeconds,
    required this.stageCounts,
  });

  final List<ForestTreeSnapshot> trees;
  final int totalStudySeconds;
  final Map<ForestGrowthStage, int> stageCounts;

  int get totalTrees => trees.length;

  static const FocusForestState empty = FocusForestState(
    trees: <ForestTreeSnapshot>[],
    totalStudySeconds: 0,
    stageCounts: <ForestGrowthStage, int>{},
  );
}

/// Modular Phase 4 boundary separating Study Center data & timer engine from
/// any future 3D/canvas forest renderer.
///
/// A failure inside a [FocusForestPort] implementation must never propagate
/// into session tracking or persistence.
abstract interface class FocusForestPort {
  void syncForestState(FocusForestState state);
  void dispose();
}

/// Safe Phase 1 adapter that intentionally performs no 3D rendering.
final class NoOpFocusForestAdapter implements FocusForestPort {
  const NoOpFocusForestAdapter();

  @override
  void syncForestState(FocusForestState state) {}

  @override
  void dispose() {}
}

/// Pure mapper transforming stored sessions into a deterministic forest state.
final class FocusForestProjection {
  FocusForestProjection._();

  static FocusForestState fromSessions({
    required List<StudyCenterSession> sessions,
    required List<StudySubjectItem> subjects,
  }) {
    final subjectColorById = <String, String>{
      for (final s in subjects) s.id: s.colorHex,
    };
    final subjectColorByName = <String, String>{
      for (final s in subjects) s.name.toLowerCase(): s.colorHex,
    };

    final trees = <ForestTreeSnapshot>[];
    final stageCounts = <ForestGrowthStage, int>{};
    var totalSeconds = 0;

    for (final session in sessions) {
      if (session.status != StudySessionStatus.completed) continue;
      final sec = session.effectiveStudySeconds;
      if (sec <= 0) continue;

      final subjectLabel =
          session.subject.trim().isEmpty ? 'General' : session.subject.trim();
      final colorHex =
          (session.subjectId != null ? subjectColorById[session.subjectId!] : null) ??
              subjectColorByName[subjectLabel.toLowerCase()] ??
              '#6E72EE';
      final stage = ForestGrowthStage.forDurationSeconds(sec);

      trees.add(
        ForestTreeSnapshot(
          sessionId: session.id,
          subjectName: subjectLabel,
          colorHex: colorHex,
          plantedAt: session.startedAt.toUtc(),
          studySeconds: sec,
          stage: stage,
        ),
      );
      stageCounts[stage] = (stageCounts[stage] ?? 0) + 1;
      totalSeconds += sec;
    }

    return FocusForestState(
      trees: trees,
      totalStudySeconds: totalSeconds,
      stageCounts: stageCounts,
    );
  }
}
