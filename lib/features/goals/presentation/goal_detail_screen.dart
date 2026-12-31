import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/goals_providers.dart';
import '../domain/entities/goal_enums.dart';
import '../domain/entities/life_area.dart';
import 'goals_dialogs.dart';
import 'goals_screen.dart';

class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final goalAsync = ref.watch(goalByIdStreamProvider(goalId));
    final lifeAreas = ref.watch(lifeAreasStreamProvider).value ?? const [];
    final areaById = <String, LifeArea>{for (final a in lifeAreas) a.id: a};
    final metricsAsync = ref.watch(goalMetricsStreamProvider(goalId));
    final versionsAsync = ref.watch(goalVersionsStreamProvider(goalId));
    final requestsAsync = ref.watch(goalChangeRequestsStreamProvider(goalId));

    return goalAsync.when(
      data: (goal) {
        if (goal == null) {
          return EmptyState(
            icon: LifeOsIcons.goals,
            title: 'Strategic goal not found',
            subtitle: 'This commitment may have been removed or unavailable.',
            actionLabel: 'Back to goals',
            onAction: () => context.go('/goals'),
          );
        }

        final areaName = goal.lifeAreaId == null
            ? null
            : areaById[goal.lifeAreaId!]?.name;
        final metrics = metricsAsync.value ?? const [];
        final overallProgress = metrics.isEmpty
            ? 0.0
            : metrics.fold<double>(0, (sum, m) => sum + m.progressFraction) /
                metrics.length;

        final statusColor = switch (goal.status) {
          GoalStatus.active => surfaces.accentPrimary,
          GoalStatus.completed => surfaces.success,
          GoalStatus.paused => surfaces.warning,
          GoalStatus.archived => surfaces.textMuted,
        };

        return Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LifeOsTokens.maxContentWidth,
            ),
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(
                LifeOsTokens.spaceLg,
                LifeOsTokens.spaceMd,
                LifeOsTokens.spaceLg,
                LifeOsTokens.spaceXl,
              ),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GhostButton(
                    icon: LifeOsIcons.arrowLeft,
                    onPressed: () => context.go('/goals'),
                    child: const Text('Back to goals'),
                  ),
                ),
                const SizedBox(height: LifeOsTokens.spaceMdSm),
                // ── Commitment Header ──────────────────────────────────────
                Wrap(
                  spacing: LifeOsTokens.spaceMd,
                  runSpacing: LifeOsTokens.spaceSm,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (areaName != null) ...[
                            Text(
                              areaName.toUpperCase(),
                              style: LifeOsTokens.sectionOverline(
                                color: surfaces.accentSecondary,
                                size: 10.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          Text(
                            goal.title,
                            style: LifeOsTokens.displayLarge(
                              color: theme.colorScheme.onSurface,
                              size: 28,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: surfaces.accentPrimary.withValues(alpha: 0.12),
                        borderRadius:
                            LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
                        border: Border.all(
                          color: surfaces.accentPrimary.withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LifeOsIcons.locked,
                            size: 14,
                            color: surfaces.accentPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Locked · v${goal.currentVersion}',
                            style: LifeOsTokens.label(
                              color: surfaces.accentPrimary,
                              weight: LifeOsTokens.weightSemibold,
                              size: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: LifeOsTokens.spaceLg),

                // ── Responsive 2-Column Governance Layout ──────────────────
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 860;

                    final charterCard = ElevatedCard(
                      isLocked: true,
                      padding: const EdgeInsetsDirectional.all(
                        LifeOsTokens.spaceLg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: LifeOsTokens.spaceSm,
                            runSpacing: LifeOsTokens.spaceSm,
                            children: [
                              _DetailPill(
                                icon: LifeOsIcons.active,
                                label: goal.status.label,
                                color: statusColor,
                              ),
                              if (areaName != null)
                                _DetailPill(
                                  icon: LifeOsIcons.lifeArea,
                                  label: areaName,
                                  color: surfaces.accentSecondary,
                                ),
                              if (goal.targetDate != null)
                                _DetailPill(
                                  icon: LifeOsIcons.calendar,
                                  label:
                                      'Target ${formatShortDate(goal.targetDate!)}',
                                  color: surfaces.textMuted,
                                ),
                            ],
                          ),
                          if (goal.description.isNotEmpty) ...[
                            const SizedBox(height: LifeOsTokens.spaceLg),
                            Text(
                              'DESCRIPTION',
                              style: LifeOsTokens.sectionOverline(
                                color: surfaces.textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              goal.description,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                          if (goal.rationale.isNotEmpty) ...[
                            const SizedBox(height: LifeOsTokens.spaceLg),
                            Text(
                              'WHY THIS COMMITMENT MATTERS',
                              style: LifeOsTokens.sectionOverline(
                                color: surfaces.textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              goal.rationale,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: LifeOsTokens.spaceLg),
                          Container(
                            padding: const EdgeInsetsDirectional.all(
                              LifeOsTokens.spaceMd,
                            ),
                            decoration: BoxDecoration(
                              color: surfaces.cardElevated
                                  .withValues(alpha: 0.65),
                              borderRadius: LifeOsTokens.borderRadius(
                                LifeOsTokens.radiusMd,
                              ),
                              border: Border.all(
                                color: surfaces.subtleBorder,
                                width: 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      LifeOsIcons.shieldCheck,
                                      size: 16,
                                      color: surfaces.accentPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Commitment lock active',
                                        style: LifeOsTokens.heading3(
                                          color: theme.colorScheme.onSurface,
                                          size: 13.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Direct editing is disabled at the domain and '
                                  'database levels. Submit a formal change '
                                  'request for monthly review, or document an '
                                  'emergency exception if required.',
                                  style: LifeOsTokens.caption(
                                    color: surfaces.textMuted,
                                    size: 11.5,
                                  ),
                                ),
                                const SizedBox(height: LifeOsTokens.spaceMd),
                                Wrap(
                                  spacing: LifeOsTokens.spaceSm,
                                  runSpacing: LifeOsTokens.spaceSm,
                                  children: [
                                    PrimaryButton(
                                      onPressed: () =>
                                          showSubmitChangeRequestDialog(
                                            context,
                                            ref,
                                            goal,
                                            lifeAreas,
                                          ),
                                      icon: LifeOsIcons.changeRequest,
                                      child: const Text('Request change'),
                                    ),
                                    SecondaryButton(
                                      onPressed: () =>
                                          showEmergencyChangeDialog(
                                            context,
                                            ref,
                                            goal,
                                          ),
                                      icon: LifeOsIcons.emergency,
                                      borderColor:
                                          surfaces.error.withValues(alpha: 0.35),
                                      foregroundColor: surfaces.error,
                                      child: const Text('Emergency exception'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );

                    final outcomesCard = DashboardCard(
                      title: 'Measurable outcomes',
                      subtitle: 'Log progress without altering the locked goal',
                      icon: LifeOsIcons.goals,
                      iconColor: surfaces.success,
                      action: GhostButton(
                        icon: LifeOsIcons.add,
                        color: surfaces.accentPrimary,
                        onPressed: () =>
                            showAddMetricDialog(context, ref, goal.id),
                        child: const Text('Add metric'),
                      ),
                      child: metricsAsync.when(
                        data: (items) {
                          if (items.isEmpty) {
                            return const EmptyState(
                              icon: LifeOsIcons.goals,
                              title: 'No outcomes attached',
                              subtitle:
                                  'Add measurable milestones to track progress '
                                  'against this locked commitment.',
                            );
                          }
                          return Column(
                            children: [
                              for (int i = 0; i < items.length; i++) ...[
                                if (i > 0)
                                  const SizedBox(
                                    height: LifeOsTokens.spaceMdSm,
                                  ),
                                Container(
                                  padding: const EdgeInsetsDirectional.all(
                                    LifeOsTokens.spaceMd,
                                  ),
                                  decoration: BoxDecoration(
                                    color: surfaces.cardElevated
                                        .withValues(alpha: 0.55),
                                    borderRadius: LifeOsTokens.borderRadius(
                                      LifeOsTokens.radiusMd,
                                    ),
                                    border: Border.all(
                                      color: surfaces.subtleBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              items[i].name,
                                              style:
                                                  theme.textTheme.titleSmall,
                                            ),
                                          ),
                                          GhostButton(
                                            color: surfaces.accentPrimary,
                                            onPressed: () =>
                                                showUpdateMetricProgressDialog(
                                                  context,
                                                  ref,
                                                  items[i],
                                                ),
                                            child: const Text('Log progress'),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ProgressBar(
                                        value: items[i].progressFraction,
                                        color: items[i].progressFraction >= 1
                                            ? surfaces.success
                                            : surfaces.accentPrimary,
                                        label:
                                            '${items[i].currentValue} / ${items[i].targetValue}'
                                            '${items[i].unit.isEmpty ? '' : ' ${items[i].unit}'}',
                                        showPercentage: true,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                        loading: () => const LoadingSkeleton(height: 64),
                        error: (e, _) => Text('Unable to load metrics: $e'),
                      ),
                    );

                    final progressCard = ElevatedCard(
                      padding: const EdgeInsetsDirectional.all(
                        LifeOsTokens.spaceLg,
                      ),
                      child: Row(
                        children: [
                          ProgressRing(
                            value: overallProgress,
                            size: 84,
                            strokeWidth: 7,
                            color: statusColor,
                          ),
                          const SizedBox(width: LifeOsTokens.spaceMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Overall progress',
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  metrics.isEmpty
                                      ? 'Attach metrics to measure completion'
                                      : 'Averaged across ${metrics.length} measurable ${metrics.length == 1 ? 'outcome' : 'outcomes'}',
                                  style: LifeOsTokens.caption(
                                    color: surfaces.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );

                    final versionsCard = DashboardCard(
                      title: 'Version history',
                      subtitle: 'Immutable commitment snapshots',
                      icon: LifeOsIcons.version,
                      iconColor: surfaces.accentSecondary,
                      child: versionsAsync.when(
                        data: (versions) => Column(
                          children: [
                            for (int i = 0; i < versions.length; i++) ...[
                              if (i > 0)
                                const SizedBox(height: LifeOsTokens.spaceSm),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: (versions[i].isEmergency
                                              ? surfaces.error
                                              : surfaces.accentPrimary)
                                          .withValues(alpha: 0.14),
                                      borderRadius: LifeOsTokens.borderRadius(
                                        LifeOsTokens.radiusSm,
                                      ),
                                    ),
                                    child: Text(
                                      'v${versions[i].versionNumber}',
                                      style: LifeOsTokens.caption(
                                        color: versions[i].isEmergency
                                            ? surfaces.error
                                            : surfaces.accentPrimary,
                                        weight: LifeOsTokens.weightBold,
                                        size: 11.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: LifeOsTokens.spaceMdSm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${versions[i].snapshot['title'] ?? goal.title}'
                                          '${versions[i].isEmergency ? ' (Emergency)' : ''}',
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          versions[i].changeReason,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        Text(
                                          'Status: ${versions[i].snapshot['status']} · '
                                          '${formatShortDate(versions[i].effectiveAt)}',
                                          style: LifeOsTokens.caption(
                                            color: surfaces.textMuted,
                                            size: 10.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                        loading: () => const LoadingSkeleton(height: 54),
                        error: (e, _) => Text('Unable to load versions: $e'),
                      ),
                    );

                    final requestsCard = DashboardCard(
                      title: 'Change requests',
                      subtitle: 'Formal review queue for this goal',
                      icon: LifeOsIcons.changeRequest,
                      iconColor: surfaces.warning,
                      child: requestsAsync.when(
                        data: (requests) {
                          if (requests.isEmpty) {
                            return Text(
                              'No change requests submitted for this goal yet.',
                              style: LifeOsTokens.bodySmall(
                                color: surfaces.textMuted,
                              ),
                            );
                          }
                          return Column(
                            children: [
                              for (final request in requests)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    bottom: LifeOsTokens.spaceSm,
                                  ),
                                  child: ChangeRequestCard(
                                    request: request,
                                    goalTitle: goal.title,
                                    onReview: request.status ==
                                            ChangeRequestStatus.pending
                                        ? () => showReviewChangeRequestDialog(
                                              context,
                                              ref,
                                              request,
                                            )
                                        : null,
                                  ),
                                ),
                            ],
                          );
                        },
                        loading: () => const LoadingSkeleton(height: 48),
                        error: (e, _) => Text('Unable to load requests: $e'),
                      ),
                    );

                    final leftCol = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        charterCard,
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        outcomesCard,
                      ],
                    );

                    final rightCol = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        progressCard,
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        versionsCard,
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        requestsCard,
                      ],
                    );

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 3, child: leftCol),
                          const SizedBox(width: LifeOsTokens.spaceMd),
                          Expanded(flex: 2, child: rightCol),
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        progressCard,
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        charterCard,
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        outcomesCard,
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        versionsCard,
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        requestsCard,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Unable to load goal: $e')),
    );
  }
}

class _DetailPill extends StatelessWidget {
  const _DetailPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: LifeOsTokens.caption(
              color: color,
              weight: LifeOsTokens.weightMedium,
              size: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
