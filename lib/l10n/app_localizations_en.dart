// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'LifeOS';

  @override
  String get appTagline => 'Stability over constant reinvention';

  @override
  String get navGroupCore => 'Core';

  @override
  String get navGroupModules => 'Modules';

  @override
  String get navGroupGovernance => 'Review';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navGoals => 'Goals';

  @override
  String get navTasks => 'Tasks';

  @override
  String get navCalendar => 'Calendar';

  @override
  String get navHabits => 'Habits';

  @override
  String get navProjects => 'Projects';

  @override
  String get navStudyCenter => 'Study Center';

  @override
  String get navAmbientAudio => 'Ambient Audio';

  @override
  String get navAcademic => 'Academic';

  @override
  String get navQuran => 'Quran';

  @override
  String get navPrayer => 'Prayer';

  @override
  String get navHealth => 'Health';

  @override
  String get navReviews => 'Monthly Review';

  @override
  String get navSettings => 'Settings';

  @override
  String get navMore => 'More';

  @override
  String get dashboardTitle => 'Dashboard';

  @override
  String get dashboardSubtitle =>
      'Foundation shell active — offline-first local database ready.';

  @override
  String get dashboardPhilosophyTitle => 'Core Principle';

  @override
  String get dashboardPhilosophyBody =>
      'Strategic goals stay locked until reviewed monthly. Daily tasks remain flexible. Emergency health and safety changes always remain accessible.';

  @override
  String get dashboardDatabaseTitle => 'Local Database';

  @override
  String dashboardSchemaVersion(int version) {
    return 'Schema version $version';
  }

  @override
  String dashboardTotalRecords(int count) {
    return '$count records stored locally';
  }

  @override
  String get dashboardDatabaseError => 'Unable to read local database status.';

  @override
  String get dashboardRoadmapTitle => 'Build Roadmap';

  @override
  String get phaseStatusActive => 'In Progress';

  @override
  String get phaseStatusPlanned => 'Planned';

  @override
  String plannedModuleBadge(int phase) {
    return 'Scheduled for Phase $phase';
  }

  @override
  String get plannedModuleNotice =>
      'This module is intentionally not implemented yet in Phase 1 (Foundation). No placeholder data is shown.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearanceSection => 'Appearance';

  @override
  String get settingsThemeMode => 'Theme mode';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsPrivacySection => 'Privacy & Storage';

  @override
  String get settingsPrivacyTitle => 'Offline-first & private by default';

  @override
  String get settingsPrivacyBody =>
      'No mandatory account, no external analytics, and all data — including future health records — stays local on this device.';

  @override
  String get settingsLocalizationSection => 'Language & Layout';

  @override
  String get settingsLanguageLabel => 'Language';

  @override
  String get settingsLanguageValue =>
      'English (LTR) — RTL architecture ready for future Arabic support';

  @override
  String get settingsDatabaseSection => 'Database Diagnostics';

  @override
  String get settingsTableCounts => 'Table row counts';

  @override
  String get settingsBackupSubtitle => 'Back up or restore all your data';

  @override
  String get settingsRestoreSubtitle =>
      'Your backup is checked before anything is replaced.';

  @override
  String get settingsRemindersTitle => 'Opt-in reminders';

  @override
  String get goalsLedgerEmptyTitle => 'No history yet';

  @override
  String get goalsReviewDecisionSubtitle => 'Monthly review decision';

  @override
  String get habitsHeroSubtitle =>
      'Daily routines you can adjust without changing your goals.';

  @override
  String get habitsEmptySubtitle =>
      'Track recurring routines over time without streaks or noise.';

  @override
  String get habitsDialogSubtitle => 'Build sustainable daily routines.';

  @override
  String get prayerHeroSubtitle =>
      'Private local tracking for the five daily prayers. No streaks or guilt.';

  @override
  String quranHeroSubtitle(int count) {
    return 'Memorization, revision, daily targets, and reading history · $count surah records.';
  }

  @override
  String get quranProgressEmptySubtitle =>
      'Add a surah to track ayahs and review status.';

  @override
  String get quranRevisionEmptySubtitle =>
      'Record your daily review sessions here.';

  @override
  String get quranTargetsEmptySubtitle => 'Set a sustainable daily Quran goal.';

  @override
  String get audioDashboardEmptySubtitle =>
      'Play Lo-fi instrumentals or offline Nature soundscapes while you work.';

  @override
  String get retry => 'Retry';
}
