import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../study_center/data/study_center_providers.dart';
import '../data/learning_engine.dart';
import '../domain/learning_models.dart';

class KnowledgeWorldView extends ConsumerStatefulWidget {
  const KnowledgeWorldView({super.key});

  @override
  ConsumerState<KnowledgeWorldView> createState() => _KnowledgeWorldViewState();
}

class _KnowledgeWorldViewState extends ConsumerState<KnowledgeWorldView> {
  String? _selectedWorldId;
  String? _selectedRegionId;
  String _filterState = 'all';

  Future<void> _createWorld() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Knowledge World'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'World Name (e.g. Mathematics, Physics)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          GhostButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final db = ref.read(appDatabaseProvider);
      final now = ref.read(clockProvider).nowUtc();
      final id = const UuidV4Generator().nextId();
      await db.into(db.studyWorlds).insert(
            StudyWorldsCompanion.insert(
              id: id,
              name: nameCtrl.text.trim(),
              description: Value(descCtrl.text.trim()),
              createdAt: now,
              updatedAt: now,
            ),
          );
      setState(() => _selectedWorldId = id);
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _createRegion(String worldId) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Region'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Region Name (e.g. Calculus, Quantum Mechanics)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          GhostButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final db = ref.read(appDatabaseProvider);
      final now = ref.read(clockProvider).nowUtc();
      final id = const UuidV4Generator().nextId();
      await db.into(db.studyRegions).insert(
            StudyRegionsCompanion.insert(
              id: id,
              worldId: worldId,
              name: nameCtrl.text.trim(),
              description: Value(descCtrl.text.trim()),
              createdAt: now,
              updatedAt: now,
            ),
          );
      setState(() => _selectedRegionId = id);
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _createTopic({
    String? regionId,
    required List<StudyTopicRow> allTopics,
  }) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final subjects = ref.read(studySubjectsStreamProvider).value ?? const [];
    String? subjectId = subjects.isNotEmpty ? subjects.first.id : null;
    String? prereqId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Create Study Topic'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Topic Title (e.g. Eigenvalues, Lagrangians)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                if (subjects.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: subjectId,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('None')),
                      for (final s in subjects)
                        DropdownMenuItem(value: s.id, child: Text(s.name)),
                    ],
                    onChanged: (v) => setS(() => subjectId = v),
                  ),
                ],
                if (allTopics.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: prereqId,
                    decoration: const InputDecoration(
                      labelText: 'Prerequisite Topic (optional)',
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('None')),
                      for (final t in allTopics)
                        DropdownMenuItem(value: t.id, child: Text(t.title)),
                    ],
                    onChanged: (v) => setS(() => prereqId = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      final db = ref.read(appDatabaseProvider);
      final now = ref.read(clockProvider).nowUtc();
      await db.into(db.studyTopics).insert(
            StudyTopicsCompanion.insert(
              id: const UuidV4Generator().nextId(),
              subjectId: Value(subjectId),
              regionId: Value(regionId),
              title: titleCtrl.text.trim(),
              description: Value(descCtrl.text.trim()),
              prerequisiteIdsJson: Value(
                prereqId == null ? '[]' : jsonEncode([prereqId]),
              ),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    titleCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _recordEvidence(StudyTopicRow topic) async {
    final attemptedCtrl = TextEditingController(text: '10');
    final correctCtrl = TextEditingController(text: '8');
    String evidenceType = 'exercise_set';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Record Mastery Evidence · ${topic.title}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: evidenceType,
                decoration: const InputDecoration(labelText: 'Evidence Type'),
                items: const [
                  DropdownMenuItem(
                    value: 'exercise_set',
                    child: Text('Exercise Set'),
                  ),
                  DropdownMenuItem(value: 'revision', child: Text('Revision')),
                  DropdownMenuItem(value: 'exam', child: Text('Exam / Quiz')),
                  DropdownMenuItem(value: 'reading', child: Text('Reading')),
                ],
                onChanged: (v) => setS(() => evidenceType = v ?? 'exercise_set'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: attemptedCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Exercises Attempted',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: correctCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Exercises Solved Correctly',
                ),
              ),
            ],
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Record Evidence'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final attempted = int.tryParse(attemptedCtrl.text.trim()) ?? 0;
      final correct = int.tryParse(correctCtrl.text.trim()) ?? 0;
      final score = attempted > 0 ? (correct / attempted).clamp(0.0, 1.0) : 0.7;
      await ref.read(learningEngineProvider).recordMasteryEvidence(
            topicId: topic.id,
            evidenceType: evidenceType,
            exercisesAttempted: attempted,
            exercisesCorrect: correct,
            score: score,
            nowUtc: ref.read(clockProvider).nowUtc(),
          );
    }
    attemptedCtrl.dispose();
    correctCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final worlds = ref.watch(studyWorldsStreamProvider).value ?? const [];
    final regions = ref.watch(studyRegionsStreamProvider).value ?? const [];
    final topics = ref.watch(studyTopicsStreamProvider).value ?? const [];

    final activeWorldId = _selectedWorldId ??
        (worlds.isNotEmpty ? worlds.first.id : null);
    final worldRegions = regions
        .where((r) => activeWorldId == null || r.worldId == activeWorldId)
        .toList();
    final activeRegionId = _selectedRegionId != null &&
            worldRegions.any((r) => r.id == _selectedRegionId)
        ? _selectedRegionId
        : (worldRegions.isNotEmpty ? worldRegions.first.id : null);

    final filteredTopics = topics.where((t) {
      if (activeRegionId != null && t.regionId != activeRegionId) return false;
      if (_filterState != 'all' && t.masteryState != _filterState) return false;
      return true;
    }).toList();

    final topicById = {for (final t in topics) t.id: t};

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Knowledge World',
                  style: LifeOsTokens.heading2(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  'World → Region → Topic curriculum paths with evidence-based mastery.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                SecondaryButton(
                  onPressed: _createWorld,
                  icon: LifeOsIcons.add,
                  child: const Text('New World'),
                ),
                if (activeWorldId != null)
                  SecondaryButton(
                    onPressed: () => _createRegion(activeWorldId),
                    icon: LifeOsIcons.add,
                    child: const Text('New Region'),
                  ),
                PrimaryButton(
                  onPressed: () => _createTopic(
                    regionId: activeRegionId,
                    allTopics: topics,
                  ),
                  icon: LifeOsIcons.add,
                  child: const Text('New Topic'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (worlds.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final w in worlds) ...[
                  ChoiceChip(
                    label: Text(w.name),
                    selected: w.id == activeWorldId,
                    onSelected: (_) => setState(() {
                      _selectedWorldId = w.id;
                      _selectedRegionId = null;
                    }),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        if (worldRegions.isNotEmpty) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final r in worldRegions) ...[
                  FilterChip(
                    label: Text(r.name),
                    selected: r.id == activeRegionId,
                    onSelected: (_) => setState(() => _selectedRegionId = r.id),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All States'),
                selected: _filterState == 'all',
                onSelected: (_) => setState(() => _filterState = 'all'),
              ),
              const SizedBox(width: 6),
              for (final st in TopicMasteryState.values) ...[
                ChoiceChip(
                  label: Text(st.label),
                  selected: _filterState == st.dbValue,
                  onSelected: (_) => setState(() => _filterState = st.dbValue),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (filteredTopics.isEmpty)
          ElevatedCard(
            padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: LifeOsIcons.compass,
              title: 'Build your custom Knowledge World',
              subtitle:
                  'Create a World (e.g. Mathematics), add Regions (e.g. Real Analysis), and add Topics with prerequisites.',
              actionLabel: 'Create Topic',
              onAction: () => _createTopic(
                regionId: activeRegionId,
                allTopics: topics,
              ),
            ),
          )
        else
          for (final tp in filteredTopics) ...[
            Builder(
              builder: (context) {
                final mastery = TopicMasteryState.fromDb(tp.masteryState);
                final prereqIds = (jsonDecode(tp.prerequisiteIdsJson) as List)
                    .cast<String>();
                final unmetPrereqs = prereqIds.where((pid) {
                  final p = topicById[pid];
                  return p != null && p.masteryState != 'mastered';
                }).toList();

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ElevatedCard(
                    padding: const EdgeInsetsDirectional.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusBadge(
                              label: mastery.label,
                              color: mastery == TopicMasteryState.mastered
                                  ? LifeOsTokens.success
                                  : LifeOsTokens.highlightCyan,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                tp.title,
                                style: LifeOsTokens.heading3(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ),
                            SecondaryButton(
                              onPressed: () => _recordEvidence(tp),
                              child: const Text('Record Evidence'),
                            ),
                          ],
                        ),
                        if (tp.description.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            tp.description,
                            style: LifeOsTokens.bodySmall(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: tp.masteryScore),
                        const SizedBox(height: 6),
                        Text(
                          '${tp.exercisesSolved} exercises solved · '
                          '${tp.revisionCount} revisions · '
                          'Mastery ${(tp.masteryScore * 100).round()}%'
                          '${unmetPrereqs.isNotEmpty ? ' · ${unmetPrereqs.length} prerequisite(s) in progress' : ''}',
                          style: LifeOsTokens.caption(color: surfaces.textMuted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
      ],
    );
  }
}
