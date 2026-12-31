import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/study_forest_repository.dart';
import '../../domain/focus_forest_port.dart';
import '../../domain/study_timer_math.dart';
import 'glb_tree_3d_renderer.dart';

/// Interactive 3D Study Forest backed strictly by persisted
/// `study_forest_trees` rows and the real exported `.glb` models in
/// `assets/models/trees/`.
class FocusForestPrepView extends ConsumerStatefulWidget {
  const FocusForestPrepView({super.key, required this.onStartStudy});

  final VoidCallback onStartStudy;

  @override
  ConsumerState<FocusForestPrepView> createState() =>
      _FocusForestPrepViewState();
}

class _FocusForestPrepViewState extends ConsumerState<FocusForestPrepView> {
  String? _selectedSessionId;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final completedTrees =
        ref.watch(completedForestTreesProvider).value ?? const [];
    final interruptedTrees =
        ref.watch(interruptedForestTreesProvider).value ?? const [];

    final placedTrees = layoutGlbForest(completedTrees, maxVisible: 28);
    final totalSeconds = completedTrees.fold<int>(
      0,
      (sum, t) => sum + t.sessionDuration,
    );

    final stageCounts = <ForestGrowthStage, int>{};
    for (final t in completedTrees) {
      final st = ForestGrowthStage.forDurationSeconds(t.sessionDuration);
      stageCounts[st] = (stageCounts[st] ?? 0) + 1;
    }

    final selectedTree = _selectedSessionId == null
        ? null
        : [...completedTrees, ...interruptedTrees]
            .where((t) => t.studySessionId == _selectedSessionId)
            .firstOrNull;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 520;
        final hPad = isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg;

        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            hPad,
            LifeOsTokens.spaceMd,
            hPad,
            LifeOsTokens.spaceXl,
          ),
          children: [
            Wrap(
              spacing: LifeOsTokens.spaceMd,
              runSpacing: LifeOsTokens.spaceSm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LifeOsIcons.sparkles,
                          size: 14,
                          color: LifeOsTokens.success,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '3D STUDY FOREST · GLB MODELS',
                          style: LifeOsTokens.sectionOverline(
                            color: LifeOsTokens.success,
                            size: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      completedTrees.isEmpty
                          ? 'Plant your first 3D tree with a focus session'
                          : '${completedTrees.length} ${completedTrees.length == 1 ? 'tree' : 'trees'} · ${StudyTimerMath.formatCompact(totalSeconds)} focused',
                      style: LifeOsTokens.heading1(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                PrimaryButton(
                  icon: LifeOsIcons.play,
                  color: LifeOsTokens.success,
                  foregroundColor: LifeOsTokens.bgPrimary,
                  onPressed: widget.onStartStudy,
                  child: const Text('Grow a tree'),
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),

            if (placedTrees.isEmpty)
              GlbSingleTreeView(
                treeAssetId: 'oak_spring',
                growthProgress: 0.72,
                height: isCompact ? 300 : 380,
              )
            else
              GlbForestSceneCanvas(
                placedTrees: placedTrees,
                selectedSessionId: _selectedSessionId,
                height: isCompact ? 320 : 420,
                onSelectTree: (tree) =>
                    setState(() => _selectedSessionId = tree?.studySessionId),
              ),

            if (selectedTree != null) ...[
              const SizedBox(height: LifeOsTokens.spaceMd),
              Builder(
                builder: (context) {
                  final asset = selectedTree.asset;
                  final stage = ForestGrowthStage.forDurationSeconds(
                    selectedTree.sessionDuration,
                  );
                  return ElevatedCard(
                    borderColor: asset.accentColor.withValues(alpha: 0.45),
                    padding: const EdgeInsetsDirectional.all(16),
                    child: Wrap(
                      spacing: LifeOsTokens.spaceLg,
                      runSpacing: LifeOsTokens.spaceSm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: asset.accentColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${asset.label} · ${stage.label} (${(selectedTree.growthProgress * 100).round()}%)',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${selectedTree.subject} · ${selectedTree.completionStatus.dbValue} · ${DateFormat('MMM d, y · HH:mm').format(selectedTree.creationDate.toLocal())}',
                                  style: LifeOsTokens.caption(
                                    color: surfaces.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              StudyTimerMath.formatCompact(
                                selectedTree.sessionDuration,
                              ),
                              style: LifeOsTokens.numeric(
                                color: asset.accentColor,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 8),
                            LifeOsIconButton(
                              icon: LifeOsIcons.close,
                              tooltip: 'Clear selection',
                              size: 26,
                              iconSize: 13,
                              onPressed: () =>
                                  setState(() => _selectedSessionId = null),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],

            if (interruptedTrees.isNotEmpty) ...[
              const SizedBox(height: LifeOsTokens.spaceMd),
              DashboardCard(
                title: 'Interrupted / Partially Grown',
                subtitle: 'Saved progress preserved across restarts',
                icon: LifeOsIcons.pause,
                iconColor: LifeOsTokens.warning,
                child: Column(
                  children: [
                    for (int i = 0; i < interruptedTrees.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
                      _TreeListRow(
                        tree: interruptedTrees[i],
                        isSelected: interruptedTrees[i].studySessionId ==
                            _selectedSessionId,
                        onTap: () => setState(
                          () => _selectedSessionId =
                              interruptedTrees[i].studySessionId,
                        ),
                        trailingLabel:
                            '${(interruptedTrees[i].growthProgress * 100).round()}%',
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: LifeOsTokens.spaceMd),

            Wrap(
              spacing: LifeOsTokens.spaceSm,
              runSpacing: LifeOsTokens.spaceSm,
              children: [
                for (final stage in ForestGrowthStage.values)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: surfaces.cardBackground,
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                      border: Border.all(color: surfaces.subtleBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${stageCounts[stage] ?? 0}',
                          style: LifeOsTokens.numeric(
                            color: Theme.of(context).colorScheme.onSurface,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          stage.label,
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: LifeOsTokens.spaceMd),

            DashboardCard(
              title: 'Planted Trees',
              subtitle: completedTrees.length > 28
                  ? 'Showing newest 28 trees on island · ${completedTrees.length} total'
                  : 'Click any row to highlight its GLB model in 3D',
              icon: LifeOsIcons.layers,
              iconColor: LifeOsTokens.success,
              child: completedTrees.isEmpty
                  ? EmptyState(
                      icon: LifeOsIcons.sparkles,
                      iconColor: LifeOsTokens.success,
                      title: 'No planted trees yet',
                      subtitle:
                          'Every completed study session plants its exported GLB oak, pine, cypress, or willow permanently.',
                      actionLabel: 'Start Study',
                      onAction: widget.onStartStudy,
                    )
                  : Column(
                      children: [
                        for (int i = 0;
                            i < (completedTrees.length > 20 ? 20 : completedTrees.length);
                            i++) ...[
                          if (i > 0)
                            Divider(height: 1, color: surfaces.subtleBorder),
                          _TreeListRow(
                            tree: completedTrees[i],
                            isSelected: completedTrees[i].studySessionId ==
                                _selectedSessionId,
                            onTap: () => setState(
                              () => _selectedSessionId =
                                  completedTrees[i].studySessionId ==
                                          _selectedSessionId
                                      ? null
                                      : completedTrees[i].studySessionId,
                            ),
                            trailingLabel: StudyTimerMath.formatCompact(
                              completedTrees[i].sessionDuration,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _TreeListRow extends StatelessWidget {
  const _TreeListRow({
    required this.tree,
    required this.isSelected,
    required this.onTap,
    required this.trailingLabel,
  });

  final PersistedForestTree tree;
  final bool isSelected;
  final VoidCallback onTap;
  final String trailingLabel;

  @override
  Widget build(BuildContext context) {
    final asset = tree.asset;
    final stage = ForestGrowthStage.forDurationSeconds(tree.sessionDuration);
    final surfaces = LifeOsSurfaceColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
      child: Container(
        color: isSelected
            ? asset.accentColor.withValues(alpha: 0.1)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: asset.accentColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${asset.label} · ${stage.label} — ${tree.subject}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    '${tree.treeAssetId}.glb · ${DateFormat('MMM d, y · HH:mm').format(tree.creationDate.toLocal())}',
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 11,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              trailingLabel,
              style: LifeOsTokens.numeric(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 13,
                weight: LifeOsTokens.weightMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
