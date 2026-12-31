import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/goals_providers.dart';
import '../domain/entities/goal_enums.dart';
import '../domain/entities/life_area.dart';
import '../domain/entities/strategic_goal.dart';
import 'goals_dialogs.dart';

class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  String? _selectedAreaId;
  GoalStatus? _selectedStatus;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final pendingCount = ref.watch(pendingChangeRequestsCountProvider);
    final lifeAreas = ref.watch(lifeAreasStreamProvider).value ?? const [];
    final goals = ref.watch(goalsStreamProvider).value ?? const [];
    final auditCount = ref.watch(auditLogsStreamProvider).value?.length ?? 0;
    final activeCount =
        goals.where((g) => g.status == GoalStatus.active).length;

    return DefaultTabController(
      length: 3,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsTokens.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header ───────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ModuleHeroBanner(
                      assetPath: 'assets/images/goals_banner.jpg',
                      overline: 'Governance · Commitments',
                      title: 'Goals',
                      subtitle:
                          'Strategic commitments stay locked until reviewed monthly.',
                      accentColor: surfaces.accentSecondary,
                      actions: Wrap(
                        spacing: LifeOsTokens.spaceSm,
                        runSpacing: LifeOsTokens.spaceSm,
                        children: [
                          SecondaryButton(
                            onPressed: () =>
                                showManageLifeAreasSheet(context),
                            icon: LifeOsIcons.lifeArea,
                            child: const Text('Life areas'),
                          ),
                          PrimaryButton(
                            onPressed: () => showCreateGoalDialog(
                              context,
                              ref,
                              lifeAreas,
                            ),
                            icon: LifeOsIcons.add,
                            child: const Text('New goal'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    // Unified hairline-divided summary strip
                    ElevatedCard(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 600;
                          final items = [
                            (
                              icon: LifeOsIcons.locked,
                              color: surfaces.accentPrimary,
                              label: 'Active locked',
                              value: '$activeCount',
                            ),
                            (
                              icon: LifeOsIcons.lifeArea,
                              color: surfaces.accentSecondary,
                              label: 'Life areas',
                              value: '${lifeAreas.length}',
                            ),
                            (
                              icon: LifeOsIcons.changeRequest,
                              color: pendingCount > 0
                                  ? surfaces.warning
                                  : surfaces.textMuted,
                              label: 'Pending requests',
                              value: '$pendingCount',
                            ),
                            (
                              icon: LifeOsIcons.history,
                              color: surfaces.success,
                              label: 'Audit entries',
                              value: '$auditCount',
                            ),
                          ];

                          if (wide) {
                            return IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (int i = 0; i < items.length; i++) ...[
                                    if (i > 0)
                                      VerticalDivider(
                                        width: 1,
                                        thickness: 1,
                                        color: surfaces.subtleBorder,
                                      ),
                                    Expanded(
                                      child: _CompactMetricChip(
                                        icon: items[i].icon,
                                        color: items[i].color,
                                        label: items[i].label,
                                        value: items[i].value,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }

                          return Wrap(
                            children: [
                              for (final item in items)
                                SizedBox(
                                  width: constraints.maxWidth / 2,
                                  child: _CompactMetricChip(
                                    icon: item.icon,
                                    color: item.color,
                                    label: item.label,
                                    value: item.value,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: LifeOsTokens.spaceLg,
                ),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const Tab(text: 'Strategic goals'),
                    Tab(
                      text: pendingCount > 0
                          ? 'Change requests ($pendingCount)'
                          : 'Change requests',
                    ),
                    const Tab(text: 'Audit history'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _GoalsListTab(
                      selectedAreaId: _selectedAreaId,
                      selectedStatus: _selectedStatus,
                      onSelectArea: (id) =>
                          setState(() => _selectedAreaId = id),
                      onSelectStatus: (status) =>
                          setState(() => _selectedStatus = status),
                    ),
                    const _ChangeRequestsTab(),
                    const _AuditHistoryTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactMetricChip extends StatelessWidget {
  const _CompactMetricChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: LifeOsTokens.numeric(
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 16,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalsListTab extends ConsumerWidget {
  const _GoalsListTab({
    required this.selectedAreaId,
    required this.selectedStatus,
    required this.onSelectArea,
    required this.onSelectStatus,
  });

  final String? selectedAreaId;
  final GoalStatus? selectedStatus;
  final ValueChanged<String?> onSelectArea;
  final ValueChanged<GoalStatus?> onSelectStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsStreamProvider);
    final areas = ref.watch(lifeAreasStreamProvider).value ?? const [];
    final areaById = <String, LifeArea>{for (final a in areas) a.id: a};

    return goalsAsync.when(
      data: (goals) {
        final filtered = goals
            .where((goal) {
              if (selectedAreaId != null && goal.lifeAreaId != selectedAreaId) {
                return false;
              }
              if (selectedStatus != null && goal.status != selectedStatus) {
                return false;
              }
              return true;
            })
            .toList(growable: false);

        return ListView(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          children: [
            if (areas.isNotEmpty || goals.isNotEmpty) ...[
              if (areas.isNotEmpty) ...[
                Wrap(
                  spacing: LifeOsTokens.spaceSm,
                  runSpacing: LifeOsTokens.spaceSm,
                  children: [
                    LifeOsFilterChip(
                      label: 'All areas',
                      selected: selectedAreaId == null,
                      onSelected: (_) => onSelectArea(null),
                    ),
                    for (final area in areas)
                      LifeOsFilterChip(
                        label: area.name,
                        selected: selectedAreaId == area.id,
                        onSelected: (_) => onSelectArea(
                          selectedAreaId == area.id ? null : area.id,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: LifeOsTokens.spaceSm),
              ],
              Wrap(
                spacing: LifeOsTokens.spaceSm,
                runSpacing: LifeOsTokens.spaceSm,
                children: [
                  LifeOsFilterChip(
                    label: 'All statuses',
                    selected: selectedStatus == null,
                    onSelected: (_) => onSelectStatus(null),
                  ),
                  for (final status in GoalStatus.values)
                    LifeOsFilterChip(
                      label: status.label,
                      selected: selectedStatus == status,
                      onSelected: (_) => onSelectStatus(
                        selectedStatus == status ? null : status,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: LifeOsTokens.spaceLg),
            ],
            if (filtered.isEmpty)
              ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.goals,
                  title: goals.isEmpty
                      ? 'Define your direction'
                      : 'No matching goals',
                  subtitle: goals.isEmpty
                      ? 'Once created, strategic goals are locked at v1 and '
                            'protected by formal change requests and immutable '
                            'version history.'
                      : 'Adjust your life area or status filter to see more commitments.',
                  actionLabel: goals.isEmpty ? 'Create first goal' : null,
                  onAction: goals.isEmpty
                      ? () => showCreateGoalDialog(context, ref, areas)
                      : null,
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 780;
                  if (wide) {
                    const gap = LifeOsTokens.spaceMd;
                    final w = (constraints.maxWidth - gap) / 2;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final goal in filtered)
                          SizedBox(
                            width: w,
                            child: _GoalCommitmentCard(
                              goal: goal,
                              areaName: goal.lifeAreaId == null
                                  ? null
                                  : areaById[goal.lifeAreaId!]?.name,
                              onTap: () => context.push('/goals/${goal.id}'),
                            ),
                          ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (final goal in filtered)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: LifeOsTokens.spaceMd,
                          ),
                          child: _GoalCommitmentCard(
                            goal: goal,
                            areaName: goal.lifeAreaId == null
                                ? null
                                : areaById[goal.lifeAreaId!]?.name,
                            onTap: () => context.push('/goals/${goal.id}'),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
        child: Column(
          children: [
            LoadingSkeleton(height: 120),
            SizedBox(height: LifeOsTokens.spaceMd),
            LoadingSkeleton(height: 120),
          ],
        ),
      ),
      error: (e, _) => Center(child: Text('Unable to load goals: $e')),
    );
  }
}

class _GoalCommitmentCard extends ConsumerWidget {
  const _GoalCommitmentCard({
    required this.goal,
    required this.onTap,
    this.areaName,
  });

  final StrategicGoal goal;
  final String? areaName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final metrics =
        ref.watch(goalMetricsStreamProvider(goal.id)).value ?? const [];
    final progress = metrics.isEmpty
        ? 0.0
        : metrics.fold<double>(0, (sum, m) => sum + m.progressFraction) /
            metrics.length;

    final statusColor = switch (goal.status) {
      GoalStatus.active => surfaces.accentPrimary,
      GoalStatus.completed => surfaces.success,
      GoalStatus.paused => surfaces.warning,
      GoalStatus.archived => surfaces.textMuted,
    };

    return ElevatedCard(
      onTap: onTap,
      isLocked: goal.isLocked,
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.cardContentPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (areaName != null) ...[
                      Text(
                        areaName!.toUpperCase(),
                        style: LifeOsTokens.sectionOverline(
                          color: surfaces.accentSecondary,
                          size: 10,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      goal.title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: surfaces.accentPrimary.withValues(alpha: 0.10),
                  borderRadius:
                      LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
                  border: Border.all(
                    color: surfaces.accentPrimary.withValues(alpha: 0.28),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LifeOsIcons.locked,
                      size: 12,
                      color: surfaces.accentPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'v${goal.currentVersion}',
                      style: LifeOsTokens.caption(
                        color: surfaces.accentPrimary,
                        weight: LifeOsTokens.weightSemibold,
                        size: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (goal.description.isNotEmpty) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(
              goal.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: LifeOsTokens.spaceMd),
          ProgressBar(
            value: progress,
            height: 5,
            color: statusColor,
            label: metrics.isEmpty
                ? 'No metrics attached yet'
                : '${metrics.length} measurable ${metrics.length == 1 ? 'outcome' : 'outcomes'}',
            showPercentage: metrics.isNotEmpty,
          ),
          const SizedBox(height: LifeOsTokens.spaceMdSm),
          Wrap(
            spacing: LifeOsTokens.spaceSm,
            runSpacing: LifeOsTokens.spaceXs,
            children: [
              _MetaPill(label: goal.status.label, color: statusColor),
              if (goal.targetDate != null)
                _MetaPill(
                  label: 'Target ${formatShortDate(goal.targetDate!)}',
                  icon: LifeOsIcons.calendar,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChangeRequestsTab extends ConsumerWidget {
  const _ChangeRequestsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(allChangeRequestsStreamProvider);
    final goals = ref.watch(goalsStreamProvider).value ?? const [];
    final goalById = <String, StrategicGoal>{for (final g in goals) g.id: g};

    return requestsAsync.when(
      data: (requests) {
        if (requests.isEmpty) {
          return ListView(
            padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
            children: const [
              ElevatedCard(
                padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.changeRequest,
                  title: 'No change requests',
                  subtitle:
                      'Open a strategic goal to submit a formal change request '
                      'for monthly review, or record an emergency exception.',
                ),
              ),
            ],
          );
        }

        return ListView.separated(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          itemCount: requests.length,
          separatorBuilder: (_, _) =>
              const SizedBox(height: LifeOsTokens.spaceMd),
          itemBuilder: (context, index) {
            final request = requests[index];
            final goalTitle = goalById[request.goalId]?.title ?? 'Unknown goal';
            return ChangeRequestCard(
              request: request,
              goalTitle: goalTitle,
              onReview: request.status == ChangeRequestStatus.pending
                  ? () => showReviewChangeRequestDialog(context, ref, request)
                  : null,
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Unable to load requests: $e')),
    );
  }
}

/// Formal governance card displaying a submitted or reviewed goal change request.
class ChangeRequestCard extends StatelessWidget {
  const ChangeRequestCard({
    super.key,
    required this.request,
    required this.goalTitle,
    this.onReview,
  });

  final GoalChangeRequest request;
  final String goalTitle;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final changes = request.patch.describeChanges();

    final Color badgeColor;
    if (request.isEmergency) {
      badgeColor = surfaces.error;
    } else {
      badgeColor = switch (request.status) {
        ChangeRequestStatus.pending => surfaces.warning,
        ChangeRequestStatus.approved => surfaces.success,
        ChangeRequestStatus.rejected => surfaces.error,
        ChangeRequestStatus.emergencyApplied => surfaces.error,
      };
    }

    return ElevatedCard(
      borderColor: request.isEmergency
          ? surfaces.error.withValues(alpha: 0.35)
          : (request.status == ChangeRequestStatus.pending
              ? surfaces.warning.withValues(alpha: 0.32)
              : surfaces.subtleBorder),
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.cardContentPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius:
                      LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                ),
                child: Icon(
                  request.isEmergency
                      ? LifeOsIcons.emergency
                      : LifeOsIcons.changeRequest,
                  size: 16,
                  color: badgeColor,
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceMdSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goalTitle, style: theme.textTheme.titleMedium),
                    if (request.emergencyCategory != null)
                      Text(
                        request.emergencyCategory!.label,
                        style: LifeOsTokens.caption(
                          color: surfaces.error,
                          size: 11,
                        ),
                      ),
                  ],
                ),
              ),
              _MetaPill(
                label: request.isEmergency ? 'Emergency' : request.status.label,
                color: badgeColor,
              ),
            ],
          ),
          if (changes.isNotEmpty) ...[
            const SizedBox(height: LifeOsTokens.spaceMd),
            Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMdSm),
              decoration: BoxDecoration(
                color: surfaces.cardElevated.withValues(alpha: 0.65),
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                border: Border.all(color: surfaces.subtleBorder, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PROPOSED CHANGES',
                    style: LifeOsTokens.sectionOverline(
                      color: surfaces.textMuted,
                      size: 9.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final change in changes)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 2),
                      child: Text(
                        '• $change',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: LifeOsTokens.spaceMdSm),
          Text(
            'Reason: ${request.reason}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Submitted ${formatShortDate(request.submittedAt)}'
            '${request.reviewedAt != null ? ' · Reviewed ${formatShortDate(request.reviewedAt!)}' : ''}',
            style: LifeOsTokens.caption(color: surfaces.textMuted, size: 11),
          ),
          if (request.reviewNote != null && request.reviewNote!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Review note: ${request.reviewNote}',
              style: LifeOsTokens.caption(
                color: theme.colorScheme.onSurfaceVariant,
                size: 11.5,
              ),
            ),
          ],
          if (onReview != null) ...[
            const SizedBox(height: LifeOsTokens.spaceMd),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: SecondaryButton(
                onPressed: onReview,
                icon: LifeOsIcons.check,
                child: const Text('Review decision'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AuditHistoryTab extends ConsumerWidget {
  const _AuditHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(auditLogsStreamProvider);
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    return logsAsync.when(
      data: (logs) {
        if (logs.isEmpty) {
          final l10n = AppLocalizations.of(context);
          return ListView(
            padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
            children: [
              ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.audit,
                  title: l10n.goalsLedgerEmptyTitle,
                  subtitle:
                      'Goal creations, change requests, rejections, version '
                      'snapshots, and emergency overrides are recorded here permanently.',
                ),
              ),
            ],
          );
        }

        return ListView.separated(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          itemCount: logs.length,
          separatorBuilder: (_, _) =>
              const SizedBox(height: LifeOsTokens.spaceSm),
          itemBuilder: (context, index) {
            final entry = logs[index];
            final color =
                entry.isEmergency ? surfaces.error : surfaces.accentPrimary;

            return ElevatedCard(
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: LifeOsTokens.spaceMd,
                vertical: LifeOsTokens.spaceMdSm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                    ),
                    child: Icon(
                      entry.isEmergency
                          ? LifeOsIcons.emergency
                          : LifeOsIcons.history,
                      size: 15,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: LifeOsTokens.spaceMdSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.action.replaceAll('_', ' ').toUpperCase(),
                          style: LifeOsTokens.label(
                            color: theme.colorScheme.onSurface,
                            weight: LifeOsTokens.weightSemibold,
                            size: 11.5,
                          ),
                        ),
                        if (entry.reason != null &&
                            entry.reason!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(entry.reason!, style: theme.textTheme.bodySmall),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          '${entry.entityType} · ${formatShortDate(entry.occurredAt)}',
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
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Unable to load audit log: $e')),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    this.color,
    this.icon,
  });

  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = color ?? surfaces.textMuted;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 8,
        vertical: 3.5,
      ),
      decoration: BoxDecoration(
        color: color != null
            ? accent.withValues(alpha: 0.12)
            : surfaces.cardElevated,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
        border: Border.all(
          color: color != null
              ? accent.withValues(alpha: 0.25)
              : surfaces.subtleBorder,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: accent),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: LifeOsTokens.caption(
              color: color != null
                  ? accent
                  : Theme.of(context).colorScheme.onSurfaceVariant,
              weight: LifeOsTokens.weightMedium,
              size: 11,
            ),
          ),
        ],
      ),
    );
  }
}
