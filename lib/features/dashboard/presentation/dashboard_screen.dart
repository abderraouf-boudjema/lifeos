import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../academic/data/academic_repository.dart';
import '../../ambient_audio/presentation/widgets/dashboard_ambient_audio_card.dart';
import '../../calendar/data/calendar_providers.dart';
import '../../goals/data/goals_providers.dart';
import '../../goals/domain/entities/goal_enums.dart';
import '../../goals/domain/entities/strategic_goal.dart';
import '../../habits/data/habits_providers.dart';
import '../../prayer/data/prayer_providers.dart';
import '../../prayer/domain/prayer_models.dart';
import '../../tasks/data/tasks_providers.dart';
import '../../tasks/domain/task_item.dart';
import 'widgets/dashboard_agenda.dart';
import 'widgets/dashboard_customization_bar.dart';
import 'widgets/quick_task_dialog.dart';
import 'widgets/weekly_activity_chart.dart';
import '../data/dashboard_layout_provider.dart';

/// Refined Linear/Raycast-caliber LifeOS Dashboard.
/// Wired strictly to live local Drift streams (health data excluded).
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _customizing = false;

  String _greeting(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    final nowLocal = ref.watch(clockProvider).nowUtc().toLocal();
    final today = dateOnly(nowLocal);
    final todayKey = formatDateKey(today);

    final goals = ref.watch(goalsStreamProvider).value ?? const [];
    final lifeAreas = ref.watch(lifeAreasStreamProvider).value ?? const [];
    final areaNames = {for (final a in lifeAreas) a.id: a.name};
    final activeGoals = goals
        .where((g) => g.status == GoalStatus.active)
        .toList(growable: false);
    final pendingRequests = ref.watch(pendingChangeRequestsCountProvider);

    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final openDueTasks = tasks
        .where((t) {
          if (!t.status.isOpen) return false;
          if (t.dueAt == null) return true;
          return !dateOnly(t.dueAt!.toLocal()).isAfter(today);
        })
        .toList(growable: false);
    final tasksCompletedToday = tasks
        .where(
          (t) =>
              t.status == TaskStatus.completed &&
              t.completedAt != null &&
              formatDateKey(dateOnly(t.completedAt!.toLocal())) == todayKey,
        )
        .length;
    final todayTaskTotal = tasksCompletedToday + openDueTasks.length;

    final events = ref.watch(calendarEventsStreamProvider).value ?? const [];
    final todayEvents = events
        .where((e) => formatDateKey(dateOnly(e.startAt.toLocal())) == todayKey)
        .toList(growable: false);

    final habits = (ref.watch(habitsStreamProvider).value ?? const [])
        .where((h) => h.isActive)
        .toList(growable: false);
    final activeHabitIds = habits.map((h) => h.id).toSet();
    final habitLogs = ref.watch(recentHabitLogsProvider).value ?? const [];
    final doneHabitIdsToday = habitLogs
        .where((l) => l.completed && l.dateKey == todayKey)
        .map((l) => l.habitId)
        .toSet()
        .intersection(activeHabitIds);

    final todayPrayers = ref.watch(todayPrayerLogsProvider).value ?? const [];
    final prayerByName = <PrayerName, PrayerLogEntry>{
      for (final log in todayPrayers) log.prayerName: log,
    };
    final performedPrayers = todayPrayers
        .where((p) => p.status != PrayerStatus.notPerformed)
        .length;
    final mosquePrayers = todayPrayers
        .where((p) => p.status == PrayerStatus.mosqueOnTime)
        .length;

    final studySessions = ref.watch(studySessionsProvider).value ?? const [];
    final todayStudySessions = studySessions
        .where(
          (s) => formatDateKey(dateOnly(s.startedAt.toLocal())) == todayKey,
        )
        .toList(growable: false);
    final studyMinutesToday = todayStudySessions.fold<int>(
      0,
      (sum, s) => sum + s.durationMinutes,
    );
    final studyLabel = studyMinutesToday >= 60
        ? '${(studyMinutesToday / 60).toStringAsFixed(1)}h'
        : '${studyMinutesToday}m';

    // Real 7-day activity points.
    final weeklyPoints = <DailyActivityPoint>[];
    for (int offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final key = formatDateKey(day);
      final completedCount = tasks
          .where(
            (t) =>
                t.status == TaskStatus.completed &&
                t.completedAt != null &&
                formatDateKey(dateOnly(t.completedAt!.toLocal())) == key,
          )
          .length;
      final studyMin = studySessions
          .where((s) => formatDateKey(dateOnly(s.startedAt.toLocal())) == key)
          .fold<int>(0, (sum, s) => sum + s.durationMinutes);
      weeklyPoints.add(
        DailyActivityPoint(
          date: day,
          tasksCompleted: completedCount,
          studyMinutes: studyMin,
        ),
      );
    }

    // Real recent activity feed (strictly excludes Health).
    final recentActivity = <_ActivityItem>[];
    for (final t in tasks.where(
      (t) => t.status == TaskStatus.completed && t.completedAt != null,
    )) {
      recentActivity.add(
        _ActivityItem(
          title: t.title,
          meta: 'Task completed',
          time: t.completedAt!.toLocal(),
          icon: LifeOsIcons.completed,
          color: surfaces.success,
        ),
      );
    }
    for (final s in studySessions) {
      recentActivity.add(
        _ActivityItem(
          title: s.topic.isEmpty ? s.subject : '${s.subject} — ${s.topic}',
          meta: 'Study · ${s.durationMinutes}m',
          time: s.startedAt.toLocal(),
          icon: LifeOsIcons.academic,
          color: surfaces.highlightCyan,
        ),
      );
    }
    for (final p in todayPrayers) {
      recentActivity.add(
        _ActivityItem(
          title: '${p.prayerName.label} logged',
          meta: p.status.label,
          time: p.recordedAt.toLocal(),
          icon: LifeOsIcons.prayer,
          color: surfaces.accentSecondary,
        ),
      );
    }
    recentActivity.sort((a, b) => b.time.compareTo(a.time));

    final agendaEntries = buildTodayAgenda(
      todayEvents: todayEvents,
      priorityTasks: openDueTasks.take(5).toList(growable: false),
      todayStudySessions: todayStudySessions,
      onOpenCalendar: () => context.go('/calendar'),
      onOpenAcademic: () => context.go('/academic'),
    );

    final dbSummaryAsync = ref.watch(databaseSummaryProvider);
    final layoutState = ref.watch(dashboardLayoutProvider).value;
    final visibleIds = layoutState == null
        ? DashboardWidgetId.values.toSet()
        : layoutState.widgets
            .where((w) => w.visible)
            .map((w) => w.id)
            .toSet();

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LifeOsTokens.maxContentWidth,
        ),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(28, 28, 28, 36),
          children: [
            DashboardCustomizationBar(
              editing: _customizing,
              onToggleEdit: () => setState(() => _customizing = !_customizing),
            ),
            const SizedBox(height: 14),
            if (visibleIds.contains(DashboardWidgetId.greetingAndStats)) ...[
              // ── 1. Refined Welcome Header ────────────────────────────────
              _EntranceFade(
                delayMs: 0,
                child: _WelcomeHeader(
                  greeting: _greeting(nowLocal.hour),
                  dateLabel: DateFormat('EEEE, MMMM d').format(nowLocal),
                  summary:
                      '${openDueTasks.length} open ${openDueTasks.length == 1 ? 'task' : 'tasks'} · '
                      '${activeGoals.length} active ${activeGoals.length == 1 ? 'goal' : 'goals'} · '
                      '$performedPrayers/5 prayers logged',
                  onAddTask: () => showQuickTaskDialog(context),
                  onStartStudy: () => context.go('/study-center'),
                  onLogPrayer: () => context.go('/prayer'),
                  onRecordHabit: () => context.go('/habits'),
                  onOpenReview: () => context.go('/reviews'),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ── Pending Change Request Banner ──────────────────────────────
            if (pendingRequests > 0) ...[
              const SizedBox(height: 16),
              ElevatedCard(
                onTap: () => context.go('/reviews'),
                borderColor: surfaces.accentPrimary.withValues(alpha: 0.35),
                color: surfaces.accentPrimary.withValues(alpha: 0.06),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      LifeOsIcons.changeRequest,
                      size: 15,
                      color: surfaces.accentPrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$pendingRequests pending goal change '
                        '${pendingRequests == 1 ? 'request' : 'requests'} awaiting monthly review.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    GhostButton(
                      onPressed: () => context.go('/reviews'),
                      color: surfaces.accentPrimary,
                      trailingIcon: LifeOsIcons.chevronRight,
                      child: const Text('Review'),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),

            // ── 2. Unified Equal-Height Overview Strip ─────────────────────
            _EntranceFade(
              delayMs: 35,
              child: _OverviewStrip(
                tasksCompletedToday: tasksCompletedToday,
                todayTaskTotal: todayTaskTotal,
                openDueCount: openDueTasks.length,
                activeGoalsCount: activeGoals.length,
                habitsDone: doneHabitIdsToday.length,
                habitsTotal: habits.length,
                studyLabel: studyLabel,
                studySessionsToday: todayStudySessions.length,
                prayersLogged: performedPrayers,
                mosquePrayers: mosquePrayers,
              ),
            ),

            const SizedBox(height: 20),
            DashboardEcosystemStrip(visibleIds: visibleIds),
            const SizedBox(height: 20),

            // ── 3. Asymmetric Main Layout (62% / 38%) ──────────────────────
            _EntranceFade(
              delayMs: 70,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 860;

                  final primaryColumn = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      WeeklyActivityChart(points: weeklyPoints),
                      const SizedBox(height: 16),
                      _StrategicGoalsPanel(
                        goals: activeGoals,
                        areaNames: areaNames,
                        onOpenGoals: () => context.go('/goals'),
                        onOpenGoal: (id) => context.push('/goals/$id'),
                      ),
                      const SizedBox(height: 16),
                      DashboardCard(
                        title: 'Habit overview',
                        subtitle: habits.isEmpty
                            ? 'Quiet daily consistency'
                            : '${doneHabitIdsToday.length} of ${habits.length} completed today',
                        actionLabel: 'Habits',
                        onAction: () => context.go('/habits'),
                        child: habits.isEmpty
                            ? Text(
                                'No active habits yet.',
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                  size: 12.5,
                                ),
                              )
                            : Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final habit in habits.take(6))
                                    LifeOsFilterChip(
                                      label: habit.name,
                                      icon: doneHabitIdsToday.contains(habit.id)
                                          ? LifeOsIcons.completed
                                          : LifeOsIcons.circle,
                                      selected:
                                          doneHabitIdsToday.contains(habit.id),
                                      onSelected: (checked) async {
                                        await ref
                                            .read(habitsRepositoryProvider)
                                            .setHabitCompletion(
                                              logId: ref
                                                  .read(idGeneratorProvider)
                                                  .nextId(),
                                              habitId: habit.id,
                                              dateLocal: today,
                                              completed: checked,
                                              now: ref
                                                  .read(clockProvider)
                                                  .nowUtc(),
                                            );
                                      },
                                    ),
                                ],
                              ),
                      ),
                    ],
                  );

                  final secondaryColumn = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DashboardAmbientAudioCard(
                        onOpenLibrary: () => context.go('/ambient-audio'),
                      ),
                      const SizedBox(height: 16),
                      DashboardCard(
                        title: "Today's agenda",
                        subtitle: '${agendaEntries.length} scheduled',
                        actionLabel: 'Calendar',
                        onAction: () => context.go('/calendar'),
                        child: TodayAgendaTimeline(
                          entries: agendaEntries,
                          onCompleteTask: (task) async {
                            await ref
                                .read(tasksRepositoryProvider)
                                .toggleCompleted(
                                  task: task,
                                  completed: true,
                                  nextRecurringId: ref
                                      .read(idGeneratorProvider)
                                      .nextId(),
                                  now: ref.read(clockProvider).nowUtc(),
                                );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Flat hairline-separated prayers (no nested boxes!)
                      DashboardCard(
                        title: "Today's prayers",
                        subtitle: '$performedPrayers of 5 recorded',
                        actionLabel: 'Prayer',
                        onAction: () => context.go('/prayer'),
                        child: Column(
                          children: [
                            for (int i = 0;
                                i < PrayerName.values.length;
                                i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  color: surfaces.subtleBorder,
                                ),
                              _buildPrayerRow(
                                prayer: PrayerName.values[i],
                                entry: prayerByName[PrayerName.values[i]],
                                onTap: () => context.go('/prayer'),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      DashboardCard(
                        title: 'Recent activity',
                        subtitle: 'Latest local records',
                        child: recentActivity.isEmpty
                            ? Text(
                                'Completed tasks, study sessions, and logged prayers appear here.',
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                  size: 12,
                                ),
                              )
                            : Column(
                                children: [
                                  for (int i = 0;
                                      i < recentActivity.take(5).length;
                                      i++) ...[
                                    if (i > 0)
                                      Divider(
                                        height: 1,
                                        color: surfaces.subtleBorder,
                                      ),
                                    Padding(
                                      padding:
                                          const EdgeInsetsDirectional.symmetric(
                                        vertical: 9,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            recentActivity[i].icon,
                                            size: 13.5,
                                            color: recentActivity[i].color,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              recentActivity[i].title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color:
                                                    theme.colorScheme.onSurface,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            recentActivity[i].meta,
                                            style: LifeOsTokens.caption(
                                              color: surfaces.textMuted,
                                              size: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                      ),
                    ],
                  );

                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 62, child: primaryColumn),
                        const SizedBox(width: 16),
                        Expanded(flex: 38, child: secondaryColumn),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      primaryColumn,
                      const SizedBox(height: 16),
                      secondaryColumn,
                    ],
                  );
                },
              ),
            ),

            // ── 4. Quiet Local Database Footer ─────────────────────────────
            const SizedBox(height: 24),
            Divider(height: 1, color: surfaces.subtleBorder),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  LifeOsIcons.database,
                  size: 13,
                  color: surfaces.success,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: dbSummaryAsync.when(
                    data: (summary) => Text(
                      '${l10n.dashboardDatabaseTitle}: '
                      '${l10n.dashboardSchemaVersion(summary.schemaVersion)} · '
                      '${summary.tableCounts.length} tables · '
                      '${l10n.dashboardTotalRecords(summary.totalRecords)}',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11.5,
                      ),
                    ),
                    loading: () => const LoadingSkeleton(height: 12, width: 200),
                    error: (_, _) => Text(
                      l10n.dashboardDatabaseError,
                      style: LifeOsTokens.caption(color: surfaces.error),
                    ),
                  ),
                ),
                Text(
                  'Build a meaningful life.',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted.withValues(alpha: 0.7),
                    size: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrayerRow({
    required PrayerName prayer,
    required PrayerLogEntry? entry,
    required VoidCallback onTap,
  }) {
    final status = entry?.status;
    final label = status == null
        ? 'Pending'
        : switch (status) {
            PrayerStatus.mosqueOnTime => 'Mosque',
            PrayerStatus.homeOnTime => 'Home',
            PrayerStatus.late => 'Late',
            PrayerStatus.notPerformed => 'Missed',
          };

    return PrayerStatusCard(
      name: prayer.label,
      timeLabel: prayer.defaultLocalTime,
      statusLabel: label,
      isCompleted: status == PrayerStatus.mosqueOnTime ||
          status == PrayerStatus.homeOnTime ||
          status == PrayerStatus.late,
      inMosque: status == PrayerStatus.mosqueOnTime,
      isMissed: status == PrayerStatus.notPerformed,
      flat: true,
      onTap: onTap,
    );
  }
}

class _ActivityItem {
  const _ActivityItem({
    required this.title,
    required this.meta,
    required this.time,
    required this.icon,
    required this.color,
  });

  final String title;
  final String meta;
  final DateTime time;
  final IconData icon;
  final Color color;
}

class _OverviewStrip extends StatelessWidget {
  const _OverviewStrip({
    required this.tasksCompletedToday,
    required this.todayTaskTotal,
    required this.openDueCount,
    required this.activeGoalsCount,
    required this.habitsDone,
    required this.habitsTotal,
    required this.studyLabel,
    required this.studySessionsToday,
    required this.prayersLogged,
    required this.mosquePrayers,
  });

  final int tasksCompletedToday;
  final int todayTaskTotal;
  final int openDueCount;
  final int activeGoalsCount;
  final int habitsDone;
  final int habitsTotal;
  final String studyLabel;
  final int studySessionsToday;
  final int prayersLogged;
  final int mosquePrayers;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    final metrics = [
      (
        value: '$tasksCompletedToday/$todayTaskTotal',
        label: 'Tasks completed',
        subtitle: '$openDueCount remaining',
        icon: LifeOsIcons.tasks,
        color: surfaces.accentPrimary,
        progress: todayTaskTotal == 0 ? 0.0 : tasksCompletedToday / todayTaskTotal,
        route: '/tasks',
      ),
      (
        value: '$activeGoalsCount',
        label: 'Active goals',
        subtitle: 'Locked commitments',
        icon: LifeOsIcons.goals,
        color: surfaces.accentSecondary,
        progress: null as double?,
        route: '/goals',
      ),
      (
        value: '$habitsDone/$habitsTotal',
        label: 'Habits today',
        subtitle: habitsTotal == 0 ? 'None configured' : 'Checked in',
        icon: LifeOsIcons.habits,
        color: surfaces.success,
        progress: habitsTotal == 0 ? 0.0 : habitsDone / habitsTotal,
        route: '/habits',
      ),
      (
        value: studyLabel,
        label: 'Study time',
        subtitle:
            '$studySessionsToday ${studySessionsToday == 1 ? 'session' : 'sessions'}',
        icon: LifeOsIcons.academic,
        color: surfaces.highlightCyan,
        progress: null as double?,
        route: '/academic',
      ),
      (
        value: '$prayersLogged/5',
        label: 'Prayers',
        subtitle: mosquePrayers > 0 ? '$mosquePrayers at mosque' : 'Logged today',
        icon: LifeOsIcons.prayer,
        color: surfaces.accentSecondary,
        progress: prayersLogged / 5,
        route: '/prayer',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 820) {
          // Unified single architectural strip with equal-height cells & hairline dividers.
          return ElevatedCard(
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < metrics.length; i++) ...[
                    if (i > 0)
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: surfaces.subtleBorder,
                      ),
                    Expanded(
                      child: StatisticCard(
                        embedded: true,
                        value: metrics[i].value,
                        label: metrics[i].label,
                        subtitle: metrics[i].subtitle,
                        icon: metrics[i].icon,
                        iconColor: metrics[i].color,
                        progress: metrics[i].progress,
                        onTap: () => context.go(metrics[i].route),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        const gap = 10.0;
        final cols = constraints.maxWidth >= 560 ? 3 : 2;
        final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final m in metrics)
              SizedBox(
                width: width,
                child: StatisticCard(
                  value: m.value,
                  label: m.label,
                  subtitle: m.subtitle,
                  icon: m.icon,
                  iconColor: m.color,
                  progress: m.progress,
                  onTap: () => context.go(m.route),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader({
    required this.greeting,
    required this.dateLabel,
    required this.summary,
    required this.onAddTask,
    required this.onStartStudy,
    required this.onLogPrayer,
    required this.onRecordHabit,
    required this.onOpenReview,
  });

  final String greeting;
  final String dateLabel;
  final String summary;
  final VoidCallback onAddTask;
  final VoidCallback onStartStudy;
  final VoidCallback onLogPrayer;
  final VoidCallback onRecordHabit;
  final VoidCallback onOpenReview;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateLabel,
                  style: LifeOsTokens.caption(
                    color: isDark
                        ? LifeOsTokens.textSecondary
                        : surfaces.textMuted,
                    size: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  greeting,
                  style: LifeOsTokens.displayLarge(
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summary,
                  style: LifeOsTokens.bodySmall(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            PrimaryButton(
              icon: LifeOsIcons.add,
              onPressed: onAddTask,
              child: const Text('New task'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            GhostButton(
              icon: LifeOsIcons.studySession,
              onPressed: onStartStudy,
              child: const Text('Study timer'),
            ),
            GhostButton(
              icon: LifeOsIcons.prayer,
              onPressed: onLogPrayer,
              child: const Text('Log prayer'),
            ),
            GhostButton(
              icon: LifeOsIcons.habits,
              onPressed: onRecordHabit,
              child: const Text('Record habit'),
            ),
            GhostButton(
              icon: LifeOsIcons.reviews,
              onPressed: onOpenReview,
              child: const Text('Monthly review'),
            ),
          ],
        ),
      ],
    );

    if (!isDark) {
      return inner;
    }

    return ClipRRect(
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0C0D12),
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
          border: Border.all(color: surfaces.subtleBorder, width: 1),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0.92,
                child: Image.asset(
                  'assets/images/hero_atmosphere.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    stops: [0.0, 0.52, 1.0],
                    colors: [
                      Color(0xE8090A0E),
                      Color(0x99090A0E),
                      Color(0x22090A0E),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 22, 24, 16),
              child: inner,
            ),
          ],
        ),
      ),
    );
  }
}

class _StrategicGoalsPanel extends ConsumerWidget {
  const _StrategicGoalsPanel({
    required this.goals,
    required this.areaNames,
    required this.onOpenGoals,
    required this.onOpenGoal,
  });

  final List<StrategicGoal> goals;
  final Map<String, String> areaNames;
  final VoidCallback onOpenGoals;
  final ValueChanged<String> onOpenGoal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return DashboardCard(
      title: 'Strategic goals',
      subtitle: 'Locked strategic commitments',
      actionLabel: 'View all',
      onAction: onOpenGoals,
      child: goals.isEmpty
          ? Row(
              children: [
                Icon(
                  LifeOsIcons.locked,
                  size: 16,
                  color: surfaces.textMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No active strategic goals',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Commitments stay locked until reviewed monthly.',
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SecondaryButton(
                  icon: LifeOsIcons.add,
                  onPressed: onOpenGoals,
                  child: const Text('Create goal'),
                ),
              ],
            )
          : Column(
              children: [
                for (int i = 0; i < goals.take(4).length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: surfaces.subtleBorder),
                  _GoalProgressItem(
                    goalId: goals[i].id,
                    title: goals[i].title,
                    lifeArea: goals[i].lifeAreaId != null
                        ? areaNames[goals[i].lifeAreaId]
                        : null,
                    version: goals[i].currentVersion,
                    isLocked: goals[i].isLocked,
                    targetDate: goals[i].targetDate,
                    onTap: () => onOpenGoal(goals[i].id),
                  ),
                ],
              ],
            ),
    );
  }
}

class _GoalProgressItem extends ConsumerWidget {
  const _GoalProgressItem({
    required this.goalId,
    required this.title,
    this.lifeArea,
    required this.version,
    required this.isLocked,
    this.targetDate,
    required this.onTap,
  });

  final String goalId;
  final String title;
  final String? lifeArea;
  final int version;
  final bool isLocked;
  final DateTime? targetDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics =
        ref.watch(goalMetricsStreamProvider(goalId)).value ?? const [];
    final progress = metrics.isEmpty
        ? 0.0
        : metrics.fold<double>(0, (sum, m) => sum + m.progressFraction) /
            metrics.length;
    final targetLabel = targetDate != null
        ? 'Target ${DateFormat('MMM d, y').format(targetDate!.toLocal())}'
        : (metrics.isEmpty ? 'No metrics attached' : '${metrics.length} metrics');

    return GoalCard(
      flat: true,
      title: title,
      lifeArea: lifeArea,
      progress: progress,
      targetDateLabel: targetLabel,
      version: version,
      isLocked: isLocked,
      onTap: onTap,
    );
  }
}

class _EntranceFade extends StatelessWidget {
  const _EntranceFade({
    required this.delayMs,
    required this.child,
  });

  final int delayMs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 240 + delayMs),
      curve: LifeOsTokens.curveStandard,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 6),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
