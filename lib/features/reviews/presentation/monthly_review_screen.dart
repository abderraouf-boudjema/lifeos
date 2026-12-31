import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../goals/data/goals_providers.dart';
import '../../goals/domain/entities/goal_enums.dart';
import '../../goals/domain/entities/strategic_goal.dart';
import '../../goals/domain/exceptions/goal_locking_exception.dart';
import '../data/monthly_reviews_repository.dart';
import '../domain/monthly_review_item.dart';

/// Structured monthly governance review console.
class MonthlyReviewScreen extends ConsumerStatefulWidget {
  const MonthlyReviewScreen({super.key});

  @override
  ConsumerState<MonthlyReviewScreen> createState() =>
      _MonthlyReviewScreenState();
}

class _MonthlyReviewScreenState extends ConsumerState<MonthlyReviewScreen> {
  MonthlyReviewItem? _activeReview;
  final _summaryController = TextEditingController();
  final _priorityController = TextEditingController();
  final List<String> _priorities = <String>[];
  String? _statusMessage;

  @override
  void dispose() {
    _summaryController.dispose();
    _priorityController.dispose();
    super.dispose();
  }

  Future<void> _openCurrentMonthReview() async {
    final now = ref.read(clockProvider).nowUtc().toLocal();
    final review = await ref
        .read(monthlyReviewsRepositoryProvider)
        .openOrCreateReview(
          id: ref.read(idGeneratorProvider).nextId(),
          year: now.year,
          month: now.month,
          now: ref.read(clockProvider).nowUtc(),
        );
    setState(() {
      _activeReview = review;
      _summaryController.text = review.summary;
      _priorities
        ..clear()
        ..addAll(review.nextMonthPriorities);
      _statusMessage =
          'Active review session opened for ${review.periodLabel}.';
    });
  }

  Future<void> _saveReview({required MonthlyReviewStatus status}) async {
    final review = _activeReview;
    if (review == null) return;
    await ref.read(monthlyReviewsRepositoryProvider).saveReview(
          id: review.id,
          summary: _summaryController.text,
          nextMonthPriorities: _priorities,
          status: status,
          now: ref.read(clockProvider).nowUtc(),
        );
    setState(() {
      _activeReview = MonthlyReviewItem(
        id: review.id,
        reviewYear: review.reviewYear,
        reviewMonth: review.reviewMonth,
        status: status,
        summary: _summaryController.text.trim(),
        nextMonthPriorities: List<String>.unmodifiable(_priorities),
        conductedAt: ref.read(clockProvider).nowUtc(),
      );
      _statusMessage = status == MonthlyReviewStatus.completed
          ? 'Monthly review ${review.periodLabel} completed.'
          : 'Draft saved for ${review.periodLabel}.';
    });
  }

  Future<void> _decideRequest(
    GoalChangeRequest request, {
    required bool approve,
  }) async {
    final review = _activeReview;
    if (review == null) return;
    try {
      await ref.read(goalLockingEngineProvider).reviewChangeRequest(
            requestId: request.id,
            approve: approve,
            reviewNote:
                '${approve ? 'Approved' : 'Rejected'} during ${review.periodLabel} monthly review.',
            isMonthlyReviewSession: true,
            monthlyReviewId: review.id,
          );
      if (mounted) {
        setState(() {
          _statusMessage = approve
              ? 'Change request approved and new goal version recorded.'
              : 'Change request rejected and kept in audit history.';
        });
      }
    } on GoalLockingException catch (e) {
      if (mounted) setState(() => _statusMessage = e.message);
    }
  }

  Future<void> _archiveCompletedGoal(StrategicGoal goal) async {
    final review = _activeReview;
    if (review == null) return;
    final engine = ref.read(goalLockingEngineProvider);
    try {
      final request = await engine.submitChangeRequest(
        goalId: goal.id,
        patch: const GoalChangePatch(status: GoalStatus.archived),
        reason: 'Archiving completed goal during ${review.periodLabel} review.',
      );
      await engine.reviewChangeRequest(
        requestId: request.id,
        approve: true,
        reviewNote: 'Archived during ${review.periodLabel} monthly review.',
        isMonthlyReviewSession: true,
        monthlyReviewId: review.id,
      );
      if (mounted) {
        setState(
          () => _statusMessage = 'Archived "${goal.title}" with audit trail.',
        );
      }
    } on GoalLockingException catch (e) {
      if (mounted) setState(() => _statusMessage = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final goals = ref.watch(goalsStreamProvider).value ?? const [];
    final allRequests =
        ref.watch(allChangeRequestsStreamProvider).value ?? const [];
    final pendingRequests = allRequests
        .where((r) => r.status == ChangeRequestStatus.pending)
        .toList(growable: false);
    final pastReviewsAsync = ref.watch(monthlyReviewsStreamProvider);
    final goalById = <String, StrategicGoal>{for (final g in goals) g.id: g};
    final activeGoals = goals
        .where((g) => g.status == GoalStatus.active)
        .toList(growable: false);
    final completedGoals = goals
        .where((g) => g.status == GoalStatus.completed)
        .toList(growable: false);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LifeOsTokens.maxContentWidth,
        ),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceXl,
          ),
          children: [
            ModuleHeroBanner(
              assetPath: 'assets/images/reviews_banner.jpg',
              overline: 'Governance · Monthly Cadence',
              title: 'Monthly Review',
              subtitle:
                  'Evaluate locked goals, adjudicate change requests, and set next month priorities.',
              accentColor: surfaces.accentSecondary,
              actions: PrimaryButton(
                color: surfaces.accentSecondary,
                onPressed: _openCurrentMonthReview,
                icon: LifeOsIcons.reviews,
                child: Text(
                  _activeReview == null
                      ? "Start this month's review"
                      : 'Session ${_activeReview!.periodLabel}',
                ),
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: LifeOsTokens.spaceMd),
              ElevatedCard(
                borderColor: surfaces.accentPrimary.withValues(alpha: 0.35),
                color: surfaces.accentPrimary.withValues(alpha: 0.08),
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMd),
                child: Row(
                  children: [
                    Icon(
                      LifeOsIcons.info,
                      size: 16,
                      color: surfaces.accentPrimary,
                    ),
                    const SizedBox(width: LifeOsTokens.spaceSm),
                    Expanded(child: Text(_statusMessage!)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: LifeOsTokens.spaceLg),
            DashboardCard(
              title: 'Pending change requests (${pendingRequests.length})',
              subtitle: 'Open a review session to approve or reject',
              icon: LifeOsIcons.changeRequest,
              iconColor: surfaces.warning,
              child: pendingRequests.isEmpty
                  ? Text(
                      'No pending goal change requests waiting for review.',
                      style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                    )
                  : Column(
                      children: [
                        for (int i = 0; i < pendingRequests.length; i++) ...[
                          if (i > 0)
                            const SizedBox(height: LifeOsTokens.spaceSm),
                          Builder(
                            builder: (context) {
                              final req = pendingRequests[i];
                              return Container(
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
                                    color: surfaces.warning
                                        .withValues(alpha: 0.3),
                                    width: 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      goalById[req.goalId]?.title ??
                                          'Unknown goal',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 6),
                                    for (final line
                                        in req.patch.describeChanges())
                                      Text(
                                        '• $line',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  theme.colorScheme.onSurface,
                                            ),
                                      ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Reason: ${req.reason}',
                                      style: LifeOsTokens.caption(
                                        color: surfaces.textMuted,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: LifeOsTokens.spaceMdSm,
                                    ),
                                    if (_activeReview == null)
                                      Text(
                                        "Start this month's review session above to approve or reject.",
                                        style: LifeOsTokens.caption(
                                          color: surfaces.warning,
                                        ),
                                      )
                                    else
                                      Wrap(
                                        spacing: LifeOsTokens.spaceSm,
                                        children: [
                                          SecondaryButton(
                                            height: 36,
                                            borderColor: surfaces.error
                                                .withValues(alpha: 0.4),
                                            foregroundColor: surfaces.error,
                                            onPressed: () => _decideRequest(
                                              req,
                                              approve: false,
                                            ),
                                            child: const Text('Reject'),
                                          ),
                                          PrimaryButton(
                                            height: 36,
                                            icon: LifeOsIcons.check,
                                            onPressed: () => _decideRequest(
                                              req,
                                              approve: true,
                                            ),
                                            child: const Text('Approve'),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            DashboardCard(
              title: 'Active strategic goals (${activeGoals.length})',
              subtitle: 'Locked commitments under evaluation',
              icon: LifeOsIcons.locked,
              iconColor: surfaces.accentPrimary,
              child: activeGoals.isEmpty
                  ? Text(
                      'No active strategic goals.',
                      style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                    )
                  : Column(
                      children: [
                        for (int i = 0; i < activeGoals.length; i++) ...[
                          if (i > 0) const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: LifeOsTokens.spaceMd,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  surfaces.cardElevated.withValues(alpha: 0.5),
                              borderRadius: LifeOsTokens.borderRadius(
                                LifeOsTokens.radiusMd,
                              ),
                              border: Border.all(
                                color: surfaces.subtleBorder,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    activeGoals[i].title,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                                Text(
                                  'v${activeGoals[i].currentVersion}',
                                  style: LifeOsTokens.caption(
                                    color: surfaces.accentPrimary,
                                    weight: LifeOsTokens.weightSemibold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            if (completedGoals.isNotEmpty) ...[
              const SizedBox(height: LifeOsTokens.spaceMd),
              DashboardCard(
                title: 'Ready to archive (${completedGoals.length})',
                icon: LifeOsIcons.archive,
                iconColor: surfaces.success,
                child: Column(
                  children: [
                    for (int i = 0; i < completedGoals.length; i++) ...[
                      if (i > 0) const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(child: Text(completedGoals[i].title)),
                          if (_activeReview != null)
                            SecondaryButton(
                              height: 34,
                              onPressed: () =>
                                  _archiveCompletedGoal(completedGoals[i]),
                              child: const Text('Archive'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (_activeReview != null) ...[
              const SizedBox(height: LifeOsTokens.spaceMd),
              DashboardCard(
                title: 'Review summary & next month priorities',
                subtitle: 'Session ${_activeReview!.periodLabel}',
                icon: LifeOsIcons.edit,
                iconColor: surfaces.accentSecondary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _summaryController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Reflection & progress summary',
                      ),
                    ),
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _priorityController,
                            decoration: const InputDecoration(
                              labelText: 'Add next month priority',
                            ),
                          ),
                        ),
                        const SizedBox(width: LifeOsTokens.spaceSm),
                        SecondaryButton(
                          icon: LifeOsIcons.add,
                          onPressed: () {
                            final text = _priorityController.text.trim();
                            if (text.isEmpty) return;
                            setState(() {
                              _priorities.add(text);
                              _priorityController.clear();
                            });
                          },
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                    if (_priorities.isNotEmpty) ...[
                      const SizedBox(height: LifeOsTokens.spaceSm),
                      for (var i = 0; i < _priorities.length; i++)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(child: Text('• ${_priorities[i]}')),
                              LifeOsIconButton(
                                icon: LifeOsIcons.close,
                                tooltip: 'Remove priority',
                                size: 28,
                                iconSize: 14,
                                showBorder: false,
                                backgroundColor: Colors.transparent,
                                onPressed: () =>
                                    setState(() => _priorities.removeAt(i)),
                              ),
                            ],
                          ),
                        ),
                    ],
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    Wrap(
                      spacing: LifeOsTokens.spaceSm,
                      alignment: WrapAlignment.end,
                      children: [
                        SecondaryButton(
                          onPressed: () => _saveReview(
                            status: MonthlyReviewStatus.inProgress,
                          ),
                          child: const Text('Save draft'),
                        ),
                        PrimaryButton(
                          icon: LifeOsIcons.completed,
                          onPressed: () => _saveReview(
                            status: MonthlyReviewStatus.completed,
                          ),
                          child: const Text('Complete review'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: LifeOsTokens.spaceMd),
            DashboardCard(
              title: 'Past reviews',
              icon: LifeOsIcons.history,
              iconColor: surfaces.textMuted,
              child: pastReviewsAsync.when(
                data: (reviews) {
                  if (reviews.isEmpty) {
                    return Text(
                      'No monthly reviews recorded yet.',
                      style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                    );
                  }
                  return Column(
                    children: [
                      for (int i = 0; i < reviews.length; i++) ...[
                        if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                        Container(
                          padding: const EdgeInsetsDirectional.all(
                            LifeOsTokens.spaceMdSm,
                          ),
                          decoration: BoxDecoration(
                            color:
                                surfaces.cardElevated.withValues(alpha: 0.45),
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
                              Text(
                                '${reviews[i].periodLabel} · ${reviews[i].status.label}',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                reviews[i].summary.isEmpty
                                    ? '${reviews[i].nextMonthPriorities.length} priorities saved'
                                    : reviews[i].summary,
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
                loading: () => const LoadingSkeleton(height: 56),
                error: (e, _) => Text('Unable to load reviews: $e'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
