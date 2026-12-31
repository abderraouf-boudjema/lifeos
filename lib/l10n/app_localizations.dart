import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'LifeOS'**
  String get appName;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Stability over constant reinvention'**
  String get appTagline;

  /// No description provided for @navGroupCore.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get navGroupCore;

  /// No description provided for @navGroupModules.
  ///
  /// In en, this message translates to:
  /// **'Modules'**
  String get navGroupModules;

  /// No description provided for @navGroupGovernance.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get navGroupGovernance;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get navGoals;

  /// No description provided for @navTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get navTasks;

  /// No description provided for @navCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get navCalendar;

  /// No description provided for @navHabits.
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get navHabits;

  /// No description provided for @navProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get navProjects;

  /// No description provided for @navStudyCenter.
  ///
  /// In en, this message translates to:
  /// **'Study Center'**
  String get navStudyCenter;

  /// No description provided for @navAmbientAudio.
  ///
  /// In en, this message translates to:
  /// **'Ambient Audio'**
  String get navAmbientAudio;

  /// No description provided for @navAcademic.
  ///
  /// In en, this message translates to:
  /// **'Academic'**
  String get navAcademic;

  /// No description provided for @navQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get navQuran;

  /// No description provided for @navPrayer.
  ///
  /// In en, this message translates to:
  /// **'Prayer'**
  String get navPrayer;

  /// No description provided for @navHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get navHealth;

  /// No description provided for @navReviews.
  ///
  /// In en, this message translates to:
  /// **'Monthly Review'**
  String get navReviews;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @dashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboardTitle;

  /// No description provided for @dashboardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Foundation shell active — offline-first local database ready.'**
  String get dashboardSubtitle;

  /// No description provided for @dashboardPhilosophyTitle.
  ///
  /// In en, this message translates to:
  /// **'Core Principle'**
  String get dashboardPhilosophyTitle;

  /// No description provided for @dashboardPhilosophyBody.
  ///
  /// In en, this message translates to:
  /// **'Strategic goals stay locked until reviewed monthly. Daily tasks remain flexible. Emergency health and safety changes always remain accessible.'**
  String get dashboardPhilosophyBody;

  /// No description provided for @dashboardDatabaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Local Database'**
  String get dashboardDatabaseTitle;

  /// No description provided for @dashboardSchemaVersion.
  ///
  /// In en, this message translates to:
  /// **'Schema version {version}'**
  String dashboardSchemaVersion(int version);

  /// No description provided for @dashboardTotalRecords.
  ///
  /// In en, this message translates to:
  /// **'{count} records stored locally'**
  String dashboardTotalRecords(int count);

  /// No description provided for @dashboardDatabaseError.
  ///
  /// In en, this message translates to:
  /// **'Unable to read local database status.'**
  String get dashboardDatabaseError;

  /// No description provided for @dashboardRoadmapTitle.
  ///
  /// In en, this message translates to:
  /// **'Build Roadmap'**
  String get dashboardRoadmapTitle;

  /// No description provided for @phaseStatusActive.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get phaseStatusActive;

  /// No description provided for @phaseStatusPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get phaseStatusPlanned;

  /// No description provided for @plannedModuleBadge.
  ///
  /// In en, this message translates to:
  /// **'Scheduled for Phase {phase}'**
  String plannedModuleBadge(int phase);

  /// No description provided for @plannedModuleNotice.
  ///
  /// In en, this message translates to:
  /// **'This module is intentionally not implemented yet in Phase 1 (Foundation). No placeholder data is shown.'**
  String get plannedModuleNotice;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsAppearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceSection;

  /// No description provided for @settingsThemeMode.
  ///
  /// In en, this message translates to:
  /// **'Theme mode'**
  String get settingsThemeMode;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsPrivacySection.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Storage'**
  String get settingsPrivacySection;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline-first & private by default'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'No mandatory account, no external analytics, and all data — including future health records — stays local on this device.'**
  String get settingsPrivacyBody;

  /// No description provided for @settingsLocalizationSection.
  ///
  /// In en, this message translates to:
  /// **'Language & Layout'**
  String get settingsLocalizationSection;

  /// No description provided for @settingsLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageLabel;

  /// No description provided for @settingsLanguageValue.
  ///
  /// In en, this message translates to:
  /// **'English (LTR) — RTL architecture ready for future Arabic support'**
  String get settingsLanguageValue;

  /// No description provided for @settingsDatabaseSection.
  ///
  /// In en, this message translates to:
  /// **'Database Diagnostics'**
  String get settingsDatabaseSection;

  /// No description provided for @settingsTableCounts.
  ///
  /// In en, this message translates to:
  /// **'Table row counts'**
  String get settingsTableCounts;

  /// No description provided for @settingsBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Back up or restore all your data'**
  String get settingsBackupSubtitle;

  /// No description provided for @settingsRestoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your backup is checked before anything is replaced.'**
  String get settingsRestoreSubtitle;

  /// No description provided for @settingsRemindersTitle.
  ///
  /// In en, this message translates to:
  /// **'Opt-in reminders'**
  String get settingsRemindersTitle;

  /// No description provided for @goalsLedgerEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No history yet'**
  String get goalsLedgerEmptyTitle;

  /// No description provided for @goalsReviewDecisionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly review decision'**
  String get goalsReviewDecisionSubtitle;

  /// No description provided for @habitsHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Daily routines you can adjust without changing your goals.'**
  String get habitsHeroSubtitle;

  /// No description provided for @habitsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track recurring routines over time without streaks or noise.'**
  String get habitsEmptySubtitle;

  /// No description provided for @habitsDialogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Build sustainable daily routines.'**
  String get habitsDialogSubtitle;

  /// No description provided for @prayerHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Private local tracking for the five daily prayers. No streaks or guilt.'**
  String get prayerHeroSubtitle;

  /// No description provided for @quranHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Memorization, revision, daily targets, and reading history · {count} surah records.'**
  String quranHeroSubtitle(int count);

  /// No description provided for @quranProgressEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a surah to track ayahs and review status.'**
  String get quranProgressEmptySubtitle;

  /// No description provided for @quranRevisionEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record your daily review sessions here.'**
  String get quranRevisionEmptySubtitle;

  /// No description provided for @quranTargetsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set a sustainable daily Quran goal.'**
  String get quranTargetsEmptySubtitle;

  /// No description provided for @audioDashboardEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play Lo-fi instrumentals or offline Nature soundscapes while you work.'**
  String get audioDashboardEmptySubtitle;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
