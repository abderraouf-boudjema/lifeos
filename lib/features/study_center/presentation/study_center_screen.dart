import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_route.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/study_center_providers.dart';
import '../domain/study_models.dart';
import '../domain/study_timer_math.dart';
import '../../learning_engine/presentation/achievements_view.dart';
import '../../learning_engine/presentation/knowledge_world_view.dart';
import '../../learning_engine/presentation/study_analytics_view.dart';
import '../../learning_engine/presentation/study_space_view.dart';
import 'widgets/focus_forest_prep_view.dart';
import 'widgets/study_dashboard_view.dart';
import 'widgets/study_journal_view.dart';
import 'widgets/study_subjects_view.dart';
import 'widgets/study_timer_view.dart';

/// Top-level Study Center screen uniting Dashboard, Timer Engine, Journal,
/// Subjects, Statistics, and the decoupled Focus Forest Phase 4 preview.
class StudyCenterScreen extends ConsumerStatefulWidget {
  const StudyCenterScreen({super.key});

  @override
  ConsumerState<StudyCenterScreen> createState() => _StudyCenterScreenState();
}

class _StudyCenterScreenState extends ConsumerState<StudyCenterScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 9, vsync: this);
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        if (mounted) {
          ref.read(studyTimerControllerProvider.notifier).onAppResumed();
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _goToTab(int index) {
    if (index >= 0 && index < _tabController.length) {
      _tabController.animateTo(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final timerState = ref.watch(studyTimerControllerProvider);
    final stats = ref.watch(studyStatsProvider);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LifeOsTokens.maxContentWidth,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Clean atmospheric header row
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                LifeOsTokens.spaceLg,
                LifeOsTokens.spaceLg,
                LifeOsTokens.spaceLg,
                LifeOsTokens.spaceSm,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 520;
                  return Wrap(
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
                                LifeOsIcons.timer,
                                size: 13,
                                color: LifeOsTokens.highlightCyan,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'DEEP FOCUS WORKSPACE',
                                style: LifeOsTokens.sectionOverline(
                                  color: LifeOsTokens.highlightCyan,
                                  size: 10,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Study Center',
                            style: LifeOsTokens.displayLarge(
                              color: Theme.of(context).colorScheme.onSurface,
                              size: isCompact ? 22 : 26,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            stats.completedSessionsCount == 0
                                ? 'Timestamp-reliable study tracking · Local-first'
                                : '${StudyTimerMath.formatCompact(stats.todaySeconds)} today · '
                                    '${StudyTimerMath.formatCompact(stats.totalSeconds)} total across '
                                    '${stats.completedSessionsCount} sessions',
                            style: LifeOsTokens.bodySmall(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (timerState.hasActiveSession)
                            _ActiveSessionPill(
                              timerState: timerState,
                              onTap: () => _goToTab(1),
                            ),
                          SecondaryButton(
                            height: 34,
                            icon: LifeOsIcons.sparkles,
                            borderColor: LifeOsTokens.secondary
                                .withValues(alpha: 0.45),
                            foregroundColor: LifeOsTokens.secondary,
                            onPressed: () =>
                                context.go(AppDestination.ambientAudio.path),
                            child: const Text('Ambient Audio'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),

            // Navigation tabs
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: LifeOsTokens.spaceLg,
              ),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: surfaces.subtleBorder, width: 1),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: LifeOsTokens.highlightCyan,
                labelColor: Theme.of(context).colorScheme.onSurface,
                unselectedLabelColor: surfaces.textMuted,
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: 'Overview'),
                  Tab(text: 'Focus Room'),
                  Tab(text: 'Study Garden'),
                  Tab(text: 'Knowledge World'),
                  Tab(text: 'Analytics'),
                  Tab(text: 'Achievements'),
                  Tab(text: 'Study Space'),
                  Tab(text: 'Journal'),
                  Tab(text: 'Subjects'),
                ],
              ),
            ),

            // Active view body
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  StudyDashboardView(
                    onOpenTimer: () => _goToTab(1),
                    onOpenJournal: () => _goToTab(7),
                    onOpenSubjects: () => _goToTab(8),
                    onOpenStats: () => _goToTab(4),
                    onOpenForest: () => _goToTab(2),
                    onInspectSession: (session) =>
                        showStudySessionDetailDialog(context, ref, session),
                  ),
                  StudyTimerView(
                    onOpenSubjects: () => _goToTab(8),
                  ),
                  FocusForestPrepView(
                    onStartStudy: () => _goToTab(1),
                  ),
                  const KnowledgeWorldView(),
                  const StudyAnalyticsView(),
                  const AchievementsView(),
                  const StudySpaceView(),
                  const StudyJournalView(),
                  const StudySubjectsView(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveSessionPill extends StatelessWidget {
  const _ActiveSessionPill({
    required this.timerState,
    required this.onTap,
  });

  final StudyTimerState timerState;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final session = timerState.session!;
    final isPaused = session.status == StudySessionStatus.paused;
    final color = isPaused ? LifeOsTokens.warning : LifeOsTokens.highlightCyan;
    final timeStr = session.timerMode == StudyTimerMode.pomodoro
        ? StudyTimerMath.formatDuration(timerState.remainingPhaseSeconds)
        : StudyTimerMath.formatDuration(
            timerState.liveStudySeconds,
            forceHours: true,
          );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                '$timeStr · ${session.subject}',
                style: LifeOsTokens.numeric(
                  color: color,
                  size: 12.5,
                  weight: LifeOsTokens.weightMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
