import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_icons.dart';
import '../theme/design_tokens.dart';

enum NavGroup { core, modules, governance, system }

/// Single source of truth for top-level routes and navigation destinations.
/// Uses Lucide Icons exclusively for consistent stroke weight and clarity.
enum AppDestination {
  dashboard(
    path: '/dashboard',
    group: NavGroup.core,
    icon: LifeOsIcons.dashboard,
    selectedIcon: LifeOsIcons.dashboard,
    inBottomBar: true,
    phase: 1,
    summary:
        'Calm overview of today\'s priorities, active strategic goals, '
        'upcoming events, habits, and study sessions.',
  ),
  goals(
    path: '/goals',
    group: NavGroup.core,
    icon: LifeOsIcons.goals,
    selectedIcon: LifeOsIcons.goals,
    inBottomBar: true,
    phase: 2,
    summary:
        'Locked strategic goals, life areas, measurable outcomes, version '
        'history, formal change requests, and emergency override log.',
  ),
  tasks(
    path: '/tasks',
    group: NavGroup.core,
    icon: LifeOsIcons.tasks,
    selectedIcon: LifeOsIcons.tasks,
    inBottomBar: true,
    phase: 3,
    summary:
        'Flexible operational tasks with priorities, deadlines, goal links, '
        'postponement tracking, and recurrence.',
  ),
  calendar(
    path: '/calendar',
    group: NavGroup.core,
    icon: LifeOsIcons.calendar,
    selectedIcon: LifeOsIcons.calendar,
    inBottomBar: true,
    phase: 3,
    summary:
        'Daily, weekly, and monthly views integrating scheduled events and '
        'operational tasks.',
  ),
  habits(
    path: '/habits',
    group: NavGroup.core,
    icon: LifeOsIcons.habits,
    selectedIcon: LifeOsIcons.habits,
    inBottomBar: true,
    phase: 3,
    summary:
        'Adjustable habits with completion logging, consistency tracking, and '
        'history.',
  ),
  projects(
    path: '/projects',
    group: NavGroup.modules,
    icon: LifeOsIcons.projects,
    selectedIcon: LifeOsIcons.projects,
    inBottomBar: false,
    phase: 4,
    summary:
        'Projects connected to strategic goals, tracking status and related '
        'tasks.',
  ),
  studyCenter(
    path: '/study-center',
    group: NavGroup.modules,
    icon: LifeOsIcons.timer,
    selectedIcon: LifeOsIcons.timer,
    inBottomBar: false,
    phase: 1,
    summary:
        'Timestamp-reliable focus timer (Free & Pomodoro), Study Journal, '
        'subject management, statistics, and Focus Forest.',
  ),
  ambientAudio(
    path: '/ambient-audio',
    group: NavGroup.modules,
    icon: LifeOsIcons.sparkles,
    selectedIcon: LifeOsIcons.sparkles,
    inBottomBar: false,
    phase: 1,
    summary:
        'Offline Ambient Audio library with Lo-fi, Nature soundscapes, and '
        'Quran recitation support shared across LifeOS.',
  ),
  localAssistant(
    path: '/assistant',
    group: NavGroup.modules,
    icon: LifeOsIcons.assistant,
    selectedIcon: LifeOsIcons.assistant,
    inBottomBar: false,
    phase: 4,
    summary:
        'On-device Qwen 2.5 1.5B assistant that turns natural-language '
        'requests into reviewable edits across your local LifeOS data.',
  ),
  academic(
    path: '/academic',
    group: NavGroup.modules,
    icon: LifeOsIcons.academic,
    selectedIcon: LifeOsIcons.academic,
    inBottomBar: false,
    phase: 4,
    summary:
        'Subjects, study sessions, study plans, learning resources, and '
        'progress tracking.',
  ),
  quran(
    path: '/quran',
    group: NavGroup.modules,
    icon: LifeOsIcons.quran,
    selectedIcon: LifeOsIcons.quran,
    inBottomBar: false,
    phase: 4,
    summary:
        'Quran memorization progress, revision records, daily targets, and '
        'reading history.',
  ),
  prayer(
    path: '/prayer',
    group: NavGroup.modules,
    icon: LifeOsIcons.prayer,
    selectedIcon: LifeOsIcons.prayer,
    inBottomBar: false,
    phase: 3,
    summary:
        'Calm, private tracking for the five daily Islamic prayers with '
        'weekly and monthly statistics and local prayer times.',
  ),
  health(
    path: '/health',
    group: NavGroup.modules,
    icon: LifeOsIcons.health,
    selectedIcon: LifeOsIcons.health,
    inBottomBar: false,
    phase: 4,
    summary:
        'Private local-only appointments, medication reminders, health tasks, '
        'and personal records. Never sent to analytics.',
  ),
  reviews(
    path: '/reviews',
    group: NavGroup.governance,
    icon: LifeOsIcons.reviews,
    selectedIcon: LifeOsIcons.reviews,
    inBottomBar: false,
    phase: 5,
    summary:
        'Structured monthly review to evaluate goals, approve or reject '
        'pending change requests, archive completed goals, and set priorities.',
  ),
  settings(
    path: '/settings',
    group: NavGroup.system,
    icon: LifeOsIcons.settings,
    selectedIcon: LifeOsIcons.settings,
    inBottomBar: false,
    phase: 1,
    summary:
        'Theme mode, offline-first privacy status, localization readiness, and '
        'local database diagnostics.',
  );

  const AppDestination({
    required this.path,
    required this.group,
    required this.icon,
    required this.selectedIcon,
    required this.inBottomBar,
    required this.phase,
    required this.summary,
  });

  final String path;
  final NavGroup group;
  final IconData icon;
  final IconData selectedIcon;
  final bool inBottomBar;
  final int phase;
  final String summary;

  String label(AppLocalizations l10n) => switch (this) {
        AppDestination.dashboard => l10n.navDashboard,
        AppDestination.goals => l10n.navGoals,
        AppDestination.tasks => l10n.navTasks,
        AppDestination.calendar => l10n.navCalendar,
        AppDestination.habits => l10n.navHabits,
        AppDestination.projects => l10n.navProjects,
        AppDestination.studyCenter => l10n.navStudyCenter,
        AppDestination.ambientAudio => l10n.navAmbientAudio,
        AppDestination.localAssistant => 'Local Assistant',
        AppDestination.academic => l10n.navAcademic,
        AppDestination.quran => l10n.navQuran,
        AppDestination.prayer => l10n.navPrayer,
        AppDestination.health => l10n.navHealth,
        AppDestination.reviews => l10n.navReviews,
        AppDestination.settings => l10n.navSettings,
      };

  String groupLabel(AppLocalizations l10n) => switch (group) {
        NavGroup.core => l10n.navGroupCore,
        NavGroup.modules => l10n.navGroupModules,
        NavGroup.governance => l10n.navGroupGovernance,
        NavGroup.system => 'System',
      };

  /// Subtle module accent color when active; defaults to electric cyan.
  Color accentColor(Color fallback) => switch (this) {
        AppDestination.studyCenter => LifeOsTokens.highlightCyan,
        AppDestination.ambientAudio => LifeOsTokens.secondary,
        AppDestination.academic => LifeOsTokens.accentAcademic,
        AppDestination.quran => LifeOsTokens.accentQuran,
        AppDestination.prayer => LifeOsTokens.accentPrayer,
        AppDestination.health => LifeOsTokens.accentHealth,
        AppDestination.reviews => LifeOsTokens.secondary,
        _ => fallback,
      };

  static List<AppDestination> get bottomBarDestinations => values
      .where((destination) => destination.inBottomBar)
      .toList(growable: false);

  static List<AppDestination> get secondaryDestinations => values
      .where((destination) => !destination.inBottomBar)
      .toList(growable: false);
}
