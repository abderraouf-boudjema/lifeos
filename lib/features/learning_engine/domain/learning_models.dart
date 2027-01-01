import 'package:flutter/material.dart';

/// Six supported Study Garden tree species, each with distinct palette,
/// growth characteristics, and `.glb` fallback asset.
enum GardenTreeSpecies {
  sakura(
    id: 'sakura',
    label: 'Sakura',
    canopyColor: Color(0xFFF48FB1),
    trunkColor: Color(0xFF5D4037),
    accentColor: Color(0xFFF8BBD0),
    glbAssetId: 'oak_blossom',
    description: 'Delicate cherry blossoms that bloom through steady focus.',
  ),
  oak(
    id: 'oak',
    label: 'Oak',
    canopyColor: Color(0xFF4CAF50),
    trunkColor: Color(0xFF6D4C41),
    accentColor: Color(0xFF81C784),
    glbAssetId: 'oak_spring',
    description: 'Deep-rooted strength built from rigorous problem solving.',
  ),
  olive(
    id: 'olive',
    label: 'Olive',
    canopyColor: Color(0xFF7CB342),
    trunkColor: Color(0xFF795548),
    accentColor: Color(0xFFA5D6A7),
    glbAssetId: 'cypress_spring',
    description: 'Timeless Mediterranean resilience for long-term mastery.',
  ),
  maple(
    id: 'maple',
    label: 'Maple',
    canopyColor: Color(0xFFFF7043),
    trunkColor: Color(0xFF5D4037),
    accentColor: Color(0xFFFFAB91),
    glbAssetId: 'oak_autumn',
    description: 'Warm autumn foliage reflecting deep synthesis and revision.',
  ),
  baobab(
    id: 'baobab',
    label: 'Baobab',
    canopyColor: Color(0xFF26A69A),
    trunkColor: Color(0xFF8D6E63),
    accentColor: Color(0xFF80CBC4),
    glbAssetId: 'willow_night',
    description: 'Ancient reservoir of knowledge for ambitious research.',
  ),
  bamboo(
    id: 'bamboo',
    label: 'Bamboo',
    canopyColor: Color(0xFF66BB6A),
    trunkColor: Color(0xFF9CCC65),
    accentColor: Color(0xFFC5E1A5),
    glbAssetId: 'pine_night',
    description: 'Fast, disciplined vertical growth through daily consistency.',
  );

  const GardenTreeSpecies({
    required this.id,
    required this.label,
    required this.canopyColor,
    required this.trunkColor,
    required this.accentColor,
    required this.glbAssetId,
    required this.description,
  });

  final String id;
  final String label;
  final Color canopyColor;
  final Color trunkColor;
  final Color accentColor;
  final String glbAssetId;
  final String description;

  static GardenTreeSpecies fromId(String? id) => GardenTreeSpecies.values
      .firstWhere((e) => e.id == id, orElse: () => GardenTreeSpecies.oak);
}

/// Six deterministic growth stages derived from persisted growth progress.
enum TreeGrowthStage {
  seed('Seed', 0.0, 0.15),
  sprout('Sprout', 0.15, 0.30),
  sapling('Sapling', 0.30, 0.50),
  youngTree('Young Tree', 0.50, 0.72),
  matureTree('Mature Tree', 0.72, 0.90),
  ancientTree('Ancient Tree', 0.90, 1.01);

  const TreeGrowthStage(this.label, this.minProgress, this.maxProgress);

  final String label;
  final double minProgress;
  final double maxProgress;

  static TreeGrowthStage fromProgress(double progress) {
    final p = progress.clamp(0.0, 1.0);
    for (final stage in TreeGrowthStage.values) {
      if (p >= stage.minProgress && p < stage.maxProgress) {
        return stage;
      }
    }
    return TreeGrowthStage.ancientTree;
  }
}

enum TopicMasteryState {
  notStarted('not_started', 'Not Started', 0.15),
  learning('learning', 'Learning', 0.38),
  practicing('practicing', 'Practicing', 0.62),
  reviewing('reviewing', 'Reviewing', 0.82),
  mastered('mastered', 'Mastered', 1.0);

  const TopicMasteryState(this.dbValue, this.label, this.visualBrightness);

  final String dbValue;
  final String label;
  final double visualBrightness;

  static TopicMasteryState fromDb(String value) =>
      TopicMasteryState.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => TopicMasteryState.notStarted,
      );
}

enum StudySessionType {
  deepWork('deep_work', 'Deep Work'),
  problemSolving('problem_solving', 'Problem Solving'),
  reading('reading', 'Reading'),
  revision('revision', 'Revision'),
  research('research', 'Research'),
  examMode('exam_mode', 'Exam Mode');

  const StudySessionType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static StudySessionType fromDb(String value) =>
      StudySessionType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => StudySessionType.deepWork,
      );
}

class AchievementDefinition {
  const AchievementDefinition({
    required this.key,
    required this.title,
    required this.category,
    required this.description,
    required this.xpReward,
    this.unlocksSpaceItemKey,
  });

  final String key;
  final String title;
  final String category;
  final String description;
  final int xpReward;
  final String? unlocksSpaceItemKey;
}

class SpaceItemDefinition {
  const SpaceItemDefinition({
    required this.key,
    required this.name,
    required this.category,
    required this.defaultX,
    required this.defaultY,
    this.unlockedByAchievementKey,
  });

  final String key;
  final String name;
  final String category;
  final double defaultX;
  final double defaultY;
  final String? unlockedByAchievementKey;
}

abstract final class LearningCatalog {
  static const List<AchievementDefinition> achievements = [
    AchievementDefinition(
      key: 'first_steps',
      title: 'First Steps',
      category: 'Consistency',
      description: 'Complete your first verified study session.',
      xpReward: 50,
      unlocksSpaceItemKey: 'oak_desk',
    ),
    AchievementDefinition(
      key: 'deep_thinker',
      title: 'Deep Thinker',
      category: 'Deep Work',
      description: 'Complete 20 deep-work or focus sessions.',
      xpReward: 250,
      unlocksSpaceItemKey: 'chalk_blackboard',
    ),
    AchievementDefinition(
      key: 'problem_solver',
      title: 'Problem Solver',
      category: 'Problem Solving',
      description: 'Solve 100 verified exercises across your topics.',
      xpReward: 300,
      unlocksSpaceItemKey: 'trophy_rack',
    ),
    AchievementDefinition(
      key: 'bookworm',
      title: 'Bookworm',
      category: 'Reading',
      description: 'Complete a book or textbook in your Personal Library.',
      xpReward: 200,
      unlocksSpaceItemKey: 'virtual_bookshelf',
    ),
    AchievementDefinition(
      key: 'mathematician',
      title: 'Mathematician',
      category: 'Mathematics',
      description: 'Master 10 topics in your Knowledge World.',
      xpReward: 400,
      unlocksSpaceItemKey: 'star_map',
    ),
    AchievementDefinition(
      key: 'physicist_lens',
      title: 'Observer of Nature',
      category: 'Physics',
      description: 'Complete 5 Physics or Research sessions.',
      xpReward: 180,
      unlocksSpaceItemKey: 'brass_telescope',
    ),
    AchievementDefinition(
      key: 'researcher',
      title: 'Researcher',
      category: 'Research',
      description: 'Complete a research milestone or research session.',
      xpReward: 220,
      unlocksSpaceItemKey: 'lab_instruments',
    ),
    AchievementDefinition(
      key: 'knowledge_architect',
      title: 'Knowledge Architect',
      category: 'Knowledge',
      description: 'Create 15 permanent notes or knowledge relations.',
      xpReward: 180,
      unlocksSpaceItemKey: 'night_window',
    ),
    AchievementDefinition(
      key: 'garden_keeper',
      title: 'Garden Keeper',
      category: 'Personal Development',
      description: 'Grow 5 trees to Mature or Ancient stage.',
      xpReward: 240,
      unlocksSpaceItemKey: 'bonsai_plant',
    ),
  ];

  static const List<SpaceItemDefinition> spaceItems = [
    SpaceItemDefinition(
      key: 'oak_desk',
      name: 'Minimalist Study Desk',
      category: 'desk',
      defaultX: 0.50,
      defaultY: 0.72,
      unlockedByAchievementKey: null,
    ),
    SpaceItemDefinition(
      key: 'night_window',
      name: 'Observatory Window',
      category: 'window',
      defaultX: 0.50,
      defaultY: 0.24,
      unlockedByAchievementKey: 'knowledge_architect',
    ),
    SpaceItemDefinition(
      key: 'virtual_bookshelf',
      name: 'Scholar Bookshelf',
      category: 'bookshelf',
      defaultX: 0.16,
      defaultY: 0.48,
      unlockedByAchievementKey: 'bookworm',
    ),
    SpaceItemDefinition(
      key: 'brass_telescope',
      name: 'Brass Telescope',
      category: 'telescope',
      defaultX: 0.82,
      defaultY: 0.36,
      unlockedByAchievementKey: 'physicist_lens',
    ),
    SpaceItemDefinition(
      key: 'chalk_blackboard',
      name: 'Derivation Blackboard',
      category: 'blackboard',
      defaultX: 0.26,
      defaultY: 0.24,
      unlockedByAchievementKey: 'deep_thinker',
    ),
    SpaceItemDefinition(
      key: 'star_map',
      name: 'Celestial Star Map',
      category: 'starmap',
      defaultX: 0.76,
      defaultY: 0.20,
      unlockedByAchievementKey: 'mathematician',
    ),
    SpaceItemDefinition(
      key: 'lab_instruments',
      name: 'Scientific Instruments',
      category: 'instrument',
      defaultX: 0.64,
      defaultY: 0.66,
      unlockedByAchievementKey: 'researcher',
    ),
    SpaceItemDefinition(
      key: 'bonsai_plant',
      name: 'Study Garden Bonsai',
      category: 'plant',
      defaultX: 0.34,
      defaultY: 0.66,
      unlockedByAchievementKey: 'garden_keeper',
    ),
    SpaceItemDefinition(
      key: 'trophy_rack',
      name: 'Achievement Display',
      category: 'trophy',
      defaultX: 0.84,
      defaultY: 0.64,
      unlockedByAchievementKey: 'problem_solver',
    ),
  ];
}
