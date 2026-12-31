import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/study_center_providers.dart';
import '../../domain/focus_forest_port.dart';
import '../../domain/focus_tree_3d.dart';
import '../../domain/forest_style_tree.dart';
import '../../domain/study_models.dart';
import '../../domain/study_timer_math.dart';
import 'focus_tree_3d_widget.dart';

/// Interactive 3D Focus Forest driven directly by completed study sessions.
///
/// Strictly read-only and decoupled from the timer engine and Drift writes:
/// a rendering error here can never affect study tracking.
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
    final forest = ref.watch(focusForestStateProvider);
    final placedTrees = Tree3DGenerator.layoutForest(
      forest.trees,
      maxVisibleTrees: 42,
    );

    final selectedTree = _selectedSessionId != null
        ? forest.trees
            .where((t) => t.sessionId == _selectedSessionId)
            .firstOrNull
        : null;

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
            // Header strip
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
                          'INTERACTIVE 3D FOCUS FOREST',
                          style: LifeOsTokens.sectionOverline(
                            color: LifeOsTokens.success,
                            size: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      forest.totalTrees == 0
                          ? 'Plant your first 3D tree with a focus session'
                          : '${forest.totalTrees} ${forest.totalTrees == 1 ? 'tree' : 'trees'} · ${StudyTimerMath.formatCompact(forest.totalStudySeconds)} focused',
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

            // Interactive 3D Island Canvas (or preview sprout if empty)
            if (placedTrees.isEmpty)
              LiveGrowingTreePanel(
                seedKey: 'first-tree-preview',
                studySeconds: 600,
                targetSeconds: 7200,
                accentColor: LifeOsTokens.success,
                isActive: false,
                isPaused: false,
                isBreak: false,
                height: isCompact ? 300 : 380,
              )
            else
              FocusForest3DCanvas(
                placedTrees: placedTrees,
                selectedSessionId: _selectedSessionId,
                height: isCompact ? 320 : 420,
                onSelectTree: (snap) {
                  setState(() => _selectedSessionId = snap?.sessionId);
                },
              ),

            // Selected tree detail card
            if (selectedTree != null) ...[
              const SizedBox(height: LifeOsTokens.spaceMd),
              Builder(
                builder: (context) {
                  final speciesLabel = ForestStyleSpecies.forSessionId(
                    selectedTree.sessionId,
                  ).label;
                  final color = parseHexColor(selectedTree.colorHex);
                  return ElevatedCard(
                    borderColor: color.withValues(alpha: 0.45),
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
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$speciesLabel · ${selectedTree.stage.label}',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${selectedTree.subjectName} · ${DateFormat('MMM d, y · HH:mm').format(selectedTree.plantedAt.toLocal())}',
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
                                selectedTree.studySeconds,
                              ),
                              style: LifeOsTokens.numeric(
                                color: color,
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

            const SizedBox(height: LifeOsTokens.spaceMd),

            // Growth stage counters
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
                          '${forest.stageCounts[stage] ?? 0}',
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

            // Interactive canopy list
            DashboardCard(
              title: 'Planted Trees',
              subtitle: forest.trees.length > 42
                  ? 'Showing newest 42 trees on island · ${forest.trees.length} total'
                  : 'Click any row to highlight it in 3D',
              icon: LifeOsIcons.layers,
              iconColor: LifeOsTokens.success,
              child: forest.trees.isEmpty
                  ? EmptyState(
                      icon: LifeOsIcons.sparkles,
                      iconColor: LifeOsTokens.success,
                      title: 'No planted trees yet',
                      subtitle:
                          'Every completed study session grows a unique 3D oak, pine, cypress, or willow.',
                      actionLabel: 'Start Study',
                      onAction: widget.onStartStudy,
                    )
                  : Column(
                      children: [
                        for (int i = 0;
                            i < (forest.trees.length > 20 ? 20 : forest.trees.length);
                            i++) ...[
                          if (i > 0)
                            Divider(height: 1, color: surfaces.subtleBorder),
                          Builder(
                            builder: (context) {
                              final tree = forest.trees[i];
                              final speciesLabel =
                                  ForestStyleSpecies.forSessionId(
                                tree.sessionId,
                              ).label;
                              final color = parseHexColor(tree.colorHex);
                              final isSelected =
                                  tree.sessionId == _selectedSessionId;
                              return InkWell(
                                onTap: () => setState(
                                  () => _selectedSessionId =
                                      isSelected ? null : tree.sessionId,
                                ),
                                borderRadius: LifeOsTokens.borderRadius(
                                  LifeOsTokens.radiusSm,
                                ),
                                child: Container(
                                  color: isSelected
                                      ? color.withValues(alpha: 0.10)
                                      : Colors.transparent,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 6,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '$speciesLabel · ${tree.stage.label} — ${tree.subjectName}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                            Text(
                                              DateFormat('MMM d, y · HH:mm')
                                                  .format(
                                                tree.plantedAt.toLocal(),
                                              ),
                                              style: LifeOsTokens.caption(
                                                color: surfaces.textMuted,
                                                size: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        StudyTimerMath.formatCompact(
                                          tree.studySeconds,
                                        ),
                                        style: LifeOsTokens.numeric(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                          size: 13,
                                          weight: LifeOsTokens.weightMedium,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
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
