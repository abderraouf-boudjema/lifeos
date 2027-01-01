import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_shell.dart';
import '../../features/academic/presentation/academic_screen.dart';
import '../../features/ambient_audio/presentation/ambient_audio_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/goals/presentation/goal_detail_screen.dart';
import '../../features/goals/presentation/goals_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/health/presentation/health_screen.dart';
import '../../features/local_assistant/presentation/local_assistant_screen.dart';
import '../../features/prayer/presentation/prayer_screen.dart';
import '../../features/projects/presentation/projects_screen.dart';
import '../../features/quran/presentation/quran_screen.dart';
import '../../features/reviews/presentation/monthly_review_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/study_center/presentation/study_center_screen.dart';
import '../../features/tasks/presentation/tasks_screen.dart';
import '../theme/design_tokens.dart';
import 'app_route.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Application router powered by GoRouter with stateful shell branches and
/// restrained fade-slide page transitions.
final goRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppDestination.dashboard.path,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          for (final destination in AppDestination.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: destination.path,
                  name: destination.name,
                  pageBuilder: (context, state) => _buildTransitionPage(
                    key: state.pageKey,
                    child: _buildScreenFor(destination),
                  ),
                  routes: [
                    if (destination == AppDestination.goals)
                      GoRoute(
                        path: ':goalId',
                        name: 'goalDetail',
                        pageBuilder: (context, state) => _buildTransitionPage(
                          key: state.pageKey,
                          child: GoalDetailScreen(
                            goalId: state.pathParameters['goalId']!,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

Page<void> _buildTransitionPage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: LifeOsTokens.animPage,
    reverseTransitionDuration: LifeOsTokens.animFast,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: LifeOsTokens.curveStandard,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

Widget _buildScreenFor(AppDestination destination) {
  return switch (destination) {
    AppDestination.dashboard => const DashboardScreen(),
    AppDestination.goals => const GoalsScreen(),
    AppDestination.tasks => const TasksScreen(),
    AppDestination.calendar => const CalendarScreen(),
    AppDestination.habits => const HabitsScreen(),
    AppDestination.projects => const ProjectsScreen(),
    AppDestination.studyCenter => const StudyCenterScreen(),
    AppDestination.ambientAudio => const AmbientAudioScreen(),
    AppDestination.localAssistant => const LocalAssistantScreen(),
    AppDestination.academic => const AcademicScreen(),
    AppDestination.quran => const QuranScreen(),
    AppDestination.prayer => const PrayerScreen(),
    AppDestination.health => const HealthScreen(),
    AppDestination.reviews => const MonthlyReviewScreen(),
    AppDestination.settings => const SettingsScreen(),
  };
}
