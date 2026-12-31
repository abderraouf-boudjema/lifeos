import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/routing/app_route.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../ambient_audio/data/ambient_audio_controller.dart';
import '../../../ambient_audio/presentation/widgets/dashboard_ambient_audio_card.dart';
import '../../data/study_center_providers.dart';
import '../../domain/study_models.dart';
import '../../domain/study_timer_math.dart';

/// Polished Study Center overview dashboard connected strictly to Drift data.
class StudyDashboardView extends ConsumerWidget {
  const StudyDashboardView({
    super.key,
    required this.onOpenTimer,
    required this.onOpenJournal,
    required this.onOpenSubjects,
    required this.onOpenStats,
    required this.onOpenForest,
    required this.onInspectSession,
  });

  final VoidCallback onOpenTimer;
  final VoidCallback onOpenJournal;
  final VoidCallback onOpenSubjects;
  final VoidCallback onOpenStats;
  final VoidCallback onOpenForest;
  final ValueChanged<StudyCenterSession> onInspectSession;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final stats = ref.watch(studyStatsProvider);
    final timerState = ref.watch(studyTimerControllerProvider);
    final subjects = ref.watch(studySubjectsStreamProvider).value ?? const [];
    final activeSubjects =
        subjects.where((s) => !s.isArchived).toList(growable: false);
    final prefs = ref.watch(studyPreferencesStreamProvider).value;
    final sessions = ref.watch(studySessionsStreamProvider).value ?? const [];
    final recentSessions = sessions
        .where((s) => !s.status.isInProgress)
        .take(6)
        .toList(growable: false);
    final forest = ref.watch(focusForestStateProvider);

    final selectedSubject = _resolveSelectedSubject(
      activeSubjects: activeSubjects,
      lastSubjectId: timerState.session?.subjectId ?? prefs?.lastSelectedSubjectId,
    );

    final subjectById = {for (final s in subjects) s.id: s};

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        final isCompact = constraints.maxWidth < 520;

        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg,
            LifeOsTokens.spaceMd,
            isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg,
            LifeOsTokens.spaceXl,
          ),
          children: [
            // Hero focus action strip
            _FocusLaunchBanner(
              selectedSubject: selectedSubject,
              activeSubjects: activeSubjects,
              timerState: timerState,
              todaySeconds: stats.todaySeconds,
              onSelectSubject: (subject) async {
                await ref.read(studyCenterRepositoryProvider).savePreferences(
                      lastSelectedSubjectId: subject?.id,
                      clearLastSelectedSubject: subject == null,
                      nowUtc: DateTime.now().toUtc(),
                    );
              },
              onStartOrResume: onOpenTimer,
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),

            // Unified KPI metrics strip
            _KpiStrip(
              stats: stats,
              isCompact: isCompact,
              onTapStats: onOpenStats,
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),

            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 6,
                    child: _RecentSessionsPanel(
                      sessions: recentSessions,
                      subjectById: subjectById,
                      onOpenJournal: onOpenJournal,
                      onInspectSession: onInspectSession,
                      onStartStudy: onOpenTimer,
                    ),
                  ),
                  const SizedBox(width: LifeOsTokens.spaceMd),
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _MiniMomentumCard(
                          stats: stats,
                          onOpenStats: onOpenStats,
                        ),
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        _ModuleLinksGrid(
                          subjectCount: activeSubjects.length,
                          treeCount: forest.totalTrees,
                          onOpenJournal: onOpenJournal,
                          onOpenSubjects: onOpenSubjects,
                          onOpenForest: onOpenForest,
                          onOpenAudio: () =>
                              context.go(AppDestination.ambientAudio.path),
                        ),
                        const SizedBox(height: LifeOsTokens.spaceMd),
                        DashboardAmbientAudioCard(
                          onOpenLibrary: () =>
                              context.go(AppDestination.ambientAudio.path),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              _MiniMomentumCard(stats: stats, onOpenStats: onOpenStats),
              const SizedBox(height: LifeOsTokens.spaceMd),
              _RecentSessionsPanel(
                sessions: recentSessions,
                subjectById: subjectById,
                onOpenJournal: onOpenJournal,
                onInspectSession: onInspectSession,
                onStartStudy: onOpenTimer,
              ),
              const SizedBox(height: LifeOsTokens.spaceMd),
              _ModuleLinksGrid(
                subjectCount: activeSubjects.length,
                treeCount: forest.totalTrees,
                onOpenJournal: onOpenJournal,
                onOpenSubjects: onOpenSubjects,
                onOpenForest: onOpenForest,
                onOpenAudio: () =>
                    context.go(AppDestination.ambientAudio.path),
              ),
              const SizedBox(height: LifeOsTokens.spaceMd),
              DashboardAmbientAudioCard(
                onOpenLibrary: () =>
                    context.go(AppDestination.ambientAudio.path),
              ),
            ],
            const SizedBox(height: LifeOsTokens.spaceSm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                'All metrics computed locally from stored sessions',
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted.withValues(alpha: 0.7),
                  size: 11,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  StudySubjectItem? _resolveSelectedSubject({
    required List<StudySubjectItem> activeSubjects,
    required String? lastSubjectId,
  }) {
    if (lastSubjectId != null) {
      for (final s in activeSubjects) {
        if (s.id == lastSubjectId) return s;
      }
    }
    return activeSubjects.isNotEmpty ? activeSubjects.first : null;
  }
}

class _FocusLaunchBanner extends StatelessWidget {
  const _FocusLaunchBanner({
    required this.selectedSubject,
    required this.activeSubjects,
    required this.timerState,
    required this.todaySeconds,
    required this.onSelectSubject,
    required this.onStartOrResume,
  });

  final StudySubjectItem? selectedSubject;
  final List<StudySubjectItem> activeSubjects;
  final StudyTimerState timerState;
  final int todaySeconds;
  final ValueChanged<StudySubjectItem?> onSelectSubject;
  final VoidCallback onStartOrResume;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasActive = timerState.hasActiveSession;
    final session = timerState.session;
    final accent = selectedSubject?.color ?? LifeOsTokens.primary;

    return Container(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      decoration: BoxDecoration(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXl),
        border: Border.all(
          color: hasActive
              ? LifeOsTokens.highlightCyan.withValues(alpha: 0.45)
              : surfaces.subtleBorder,
        ),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: isDark
              ? [
                  accent.withValues(alpha: 0.14),
                  LifeOsTokens.surface,
                  LifeOsTokens.highlightCyan.withValues(alpha: 0.06),
                ]
              : [
                  accent.withValues(alpha: 0.08),
                  surfaces.cardBackground,
                  LifeOsTokens.highlightCyan.withValues(alpha: 0.05),
                ],
        ),
      ),
      child: Wrap(
        spacing: LifeOsTokens.spaceLg,
        runSpacing: LifeOsTokens.spaceMd,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hasActive
                          ? (session!.status == StudySessionStatus.paused
                              ? LifeOsTokens.warning
                              : LifeOsTokens.highlightCyan)
                          : accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    hasActive
                        ? 'SESSION IN PROGRESS · ${session!.status.label.toUpperCase()}'
                        : 'READY TO FOCUS',
                    style: LifeOsTokens.sectionOverline(
                      color: hasActive
                          ? LifeOsTokens.highlightCyan
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 10.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (hasActive)
                Text(
                  session!.timerMode == StudyTimerMode.pomodoro
                      ? StudyTimerMath.formatDuration(
                          timerState.remainingPhaseSeconds,
                        )
                      : StudyTimerMath.formatDuration(
                          timerState.liveStudySeconds,
                          forceHours: true,
                        ),
                  style: LifeOsTokens.numeric(
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 38,
                    weight: LifeOsTokens.weightSemibold,
                  ),
                )
              else
                Text(
                  StudyTimerMath.formatCompact(todaySeconds),
                  style: LifeOsTokens.numeric(
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 38,
                    weight: LifeOsTokens.weightSemibold,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                hasActive
                    ? '${session!.subject} · ${session.timerMode.label} mode'
                    : 'Focused today · Select a subject to begin',
                style: LifeOsTokens.bodySmall(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: LifeOsTokens.spaceSm,
            runSpacing: LifeOsTokens.spaceSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!hasActive && activeSubjects.isNotEmpty)
                Container(
                  height: 38,
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: surfaces.cardBackground.withValues(alpha: 0.7),
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                    border: Border.all(color: surfaces.softBorder),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      value: selectedSubject?.id,
                      icon: Icon(
                        LifeOsIcons.chevronDown,
                        size: 14,
                        color: surfaces.textMuted,
                      ),
                      items: [
                        for (final sub in activeSubjects)
                          DropdownMenuItem<String?>(
                            value: sub.id,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: sub.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  sub.name,
                                  style: LifeOsTokens.bodySmall(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      onChanged: (id) {
                        final match = activeSubjects
                            .where((s) => s.id == id)
                            .firstOrNull;
                        onSelectSubject(match);
                      },
                    ),
                  ),
                ),
              PrimaryButton(
                height: 38,
                color: hasActive
                    ? LifeOsTokens.highlightCyan
                    : LifeOsTokens.primary,
                foregroundColor:
                    hasActive ? LifeOsTokens.bgPrimary : Colors.white,
                icon: hasActive ? LifeOsIcons.timer : LifeOsIcons.play,
                onPressed: onStartOrResume,
                child: Text(hasActive ? 'Open timer' : 'Start Study'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiStrip extends StatelessWidget {
  const _KpiStrip({
    required this.stats,
    required this.isCompact,
    required this.onTapStats,
  });

  final StudyStatsSnapshot stats;
  final bool isCompact;
  final VoidCallback onTapStats;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final items = [
      (
        label: 'Today',
        value: StudyTimerMath.formatCompact(stats.todaySeconds),
        subtitle: 'Active study time',
        icon: LifeOsIcons.timer,
        color: LifeOsTokens.highlightCyan,
      ),
      (
        label: 'This week',
        value: StudyTimerMath.formatCompact(stats.weekSeconds),
        subtitle: 'Rolling 7 days',
        icon: LifeOsIcons.calendar,
        color: LifeOsTokens.primary,
      ),
      (
        label: 'Total logged',
        value: StudyTimerMath.formatCompact(stats.totalSeconds),
        subtitle: 'All completed sessions',
        icon: LifeOsIcons.hourglass,
        color: LifeOsTokens.secondary,
      ),
      (
        label: 'Sessions',
        value: '${stats.completedSessionsCount}',
        subtitle: stats.completedSessionsCount == 0
            ? 'No sessions yet'
            : 'Avg ${StudyTimerMath.formatCompact(stats.averageSessionSeconds)}',
        icon: LifeOsIcons.completed,
        color: LifeOsTokens.success,
      ),
    ];

    if (isCompact) {
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: LifeOsTokens.spaceSm,
        crossAxisSpacing: LifeOsTokens.spaceSm,
        childAspectRatio: 1.55,
        children: [
          for (final item in items)
            StatisticCard(
              label: item.label,
              value: item.value,
              subtitle: item.subtitle,
              icon: item.icon,
              iconColor: item.color,
              onTap: onTapStats,
            ),
        ],
      );
    }

    return ElevatedCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0)
                VerticalDivider(width: 1, color: surfaces.subtleBorder),
              Expanded(
                child: StatisticCard(
                  embedded: true,
                  label: items[i].label,
                  value: items[i].value,
                  subtitle: items[i].subtitle,
                  icon: items[i].icon,
                  iconColor: items[i].color,
                  onTap: onTapStats,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecentSessionsPanel extends StatelessWidget {
  const _RecentSessionsPanel({
    required this.sessions,
    required this.subjectById,
    required this.onOpenJournal,
    required this.onInspectSession,
    required this.onStartStudy,
  });

  final List<StudyCenterSession> sessions;
  final Map<String, StudySubjectItem> subjectById;
  final VoidCallback onOpenJournal;
  final ValueChanged<StudyCenterSession> onInspectSession;
  final VoidCallback onStartStudy;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final dateFmt = DateFormat('MMM d · HH:mm');

    return DashboardCard(
      title: 'Recent Sessions',
      subtitle: 'Chronological study log',
      icon: LifeOsIcons.history,
      iconColor: LifeOsTokens.highlightCyan,
      actionLabel: 'Journal',
      onAction: onOpenJournal,
      child: sessions.isEmpty
          ? EmptyState(
              icon: LifeOsIcons.timer,
              iconColor: LifeOsTokens.primary,
              title: 'No study sessions recorded yet',
              subtitle:
                  'Start a Free or Pomodoro session to build your verified study history.',
              actionLabel: 'Start Study',
              onAction: onStartStudy,
            )
          : Column(
              children: [
                for (int i = 0; i < sessions.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: surfaces.subtleBorder),
                  Builder(
                    builder: (context) {
                      final s = sessions[i];
                      final subject =
                          s.subjectId != null ? subjectById[s.subjectId!] : null;
                      final dotColor = subject?.color ?? LifeOsTokens.primary;
                      return InkWell(
                        onTap: () => onInspectSession(s),
                        borderRadius:
                            LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            vertical: 11,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: dotColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.topic.isEmpty
                                          ? s.subject
                                          : '${s.subject} · ${s.topic}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${dateFmt.format(s.startedAt.toLocal())} · '
                                      '${s.timerMode.label}'
                                      '${s.status == StudySessionStatus.cancelled ? ' · Cancelled' : ''}',
                                      style: LifeOsTokens.caption(
                                        color: surfaces.textMuted,
                                        size: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                StudyTimerMath.formatCompact(
                                  s.effectiveStudySeconds,
                                ),
                                style: LifeOsTokens.numeric(
                                  color: s.status == StudySessionStatus.cancelled
                                      ? surfaces.textMuted
                                      : Theme.of(context).colorScheme.onSurface,
                                  size: 13.5,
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
    );
  }
}

class _MiniMomentumCard extends StatelessWidget {
  const _MiniMomentumCard({
    required this.stats,
    required this.onOpenStats,
  });

  final StudyStatsSnapshot stats;
  final VoidCallback onOpenStats;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final last7 = stats.last14Days.length >= 7
        ? stats.last14Days.sublist(stats.last14Days.length - 7)
        : stats.last14Days;
    final maxSec = last7.fold<int>(
      1,
      (prev, b) => math.max(prev, b.studySeconds),
    );
    final dayFmt = DateFormat('E');

    return DashboardCard(
      title: '7-Day Rhythm',
      subtitle: stats.weekSeconds > 0
          ? '${StudyTimerMath.formatCompact(stats.weekSeconds)} focused this week'
          : 'Complete a session to light up your rhythm',
      icon: LifeOsIcons.barChart,
      iconColor: LifeOsTokens.secondary,
      actionLabel: 'Statistics',
      onAction: onOpenStats,
      child: SizedBox(
        height: 118,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (int i = 0; i < last7.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: last7[i].studySeconds == 0
                                ? 0.06
                                : (last7[i].studySeconds / maxSec)
                                    .clamp(0.12, 1.0),
                            widthFactor: 0.72,
                            child: Tooltip(
                              message:
                                  '${DateFormat('MMM d').format(last7[i].date)}: ${StudyTimerMath.formatCompact(last7[i].studySeconds)}',
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: LifeOsTokens.borderRadius(4),
                                  gradient: last7[i].studySeconds == 0
                                      ? null
                                      : const LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: [
                                            LifeOsTokens.primary,
                                            LifeOsTokens.highlightCyan,
                                          ],
                                        ),
                                  color: last7[i].studySeconds == 0
                                      ? surfaces.subtleBorder
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dayFmt.format(last7[i].date).substring(0, 1),
                        style: LifeOsTokens.caption(
                          color: i == last7.length - 1
                              ? Theme.of(context).colorScheme.onSurface
                              : surfaces.textMuted,
                          size: 11,
                          weight: i == last7.length - 1
                              ? LifeOsTokens.weightSemibold
                              : LifeOsTokens.weightRegular,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModuleLinksGrid extends ConsumerWidget {
  const _ModuleLinksGrid({
    required this.subjectCount,
    required this.treeCount,
    required this.onOpenJournal,
    required this.onOpenSubjects,
    required this.onOpenForest,
    required this.onOpenAudio,
  });

  final int subjectCount;
  final int treeCount;
  final VoidCallback onOpenJournal;
  final VoidCallback onOpenSubjects;
  final VoidCallback onOpenForest;
  final VoidCallback onOpenAudio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(ambientAudioControllerProvider);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _QuickNavCard(
                icon: LifeOsIcons.fileText,
                color: LifeOsTokens.highlightCyan,
                title: 'Study Journal',
                subtitle: 'Search, edit & export',
                onTap: onOpenJournal,
              ),
            ),
            const SizedBox(width: LifeOsTokens.spaceSm),
            Expanded(
              child: _QuickNavCard(
                icon: LifeOsIcons.subject,
                color: LifeOsTokens.primary,
                title: 'Subjects',
                subtitle: '$subjectCount active',
                onTap: onOpenSubjects,
              ),
            ),
          ],
        ),
        const SizedBox(height: LifeOsTokens.spaceSm),
        Row(
          children: [
            Expanded(
              child: _QuickNavCard(
                icon: LifeOsIcons.sparkles,
                color: LifeOsTokens.success,
                title: 'Focus Forest',
                subtitle: '$treeCount 3D ${treeCount == 1 ? 'tree' : 'trees'} grown',
                onTap: onOpenForest,
              ),
            ),
            const SizedBox(width: LifeOsTokens.spaceSm),
            Expanded(
              child: _QuickNavCard(
                icon: LifeOsIcons.sparkles,
                color: LifeOsTokens.secondary,
                title: 'Ambient Audio',
                subtitle: player.currentTrack == null
                    ? 'Browse Lo-fi & Nature'
                    : (player.isPlaying
                        ? 'Playing · ${player.currentTrack!.title}'
                        : 'Paused · ${player.currentTrack!.title}'),
                onTap: onOpenAudio,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickNavCard extends StatelessWidget {
  const _QuickNavCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return ElevatedCard(
      onTap: onTap,
      padding: const EdgeInsetsDirectional.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const Spacer(),
              if (onTap != null)
                Icon(
                  LifeOsIcons.chevronRight,
                  size: 13.5,
                  color: surfaces.textMuted,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: LifeOsTokens.caption(color: surfaces.textMuted, size: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
