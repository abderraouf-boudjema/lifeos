import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../local_assistant/presentation/widgets/ai_settings_section.dart';
import '../../prayer/data/prayer_providers.dart';
import 'backup_center_section.dart';
import 'linux_desktop_section.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _statusMessage;

  Future<void> _exportBackup() async {
    final now = ref.read(backupNowProvider)();
    final result = await ref
        .read(backupServiceProvider)
        .exportBackup(nowUtc: now);
    await Clipboard.setData(ClipboardData(text: result.json));
    if (mounted) {
      setState(() {
        _statusMessage =
            'Exported ${result.summary.totalRows} records '
            '(schema v${result.summary.schemaVersion}) and copied JSON to clipboard.';
      });
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: result.json,
          subject: 'LifeOS backup (schema v${result.summary.schemaVersion})',
        ),
      );
    } catch (_) {
      // Clipboard copy already succeeded.
    }
  }

  Future<void> _openRestoreDialog() async {
    final restored = await showDialog<BackupSummary?>(
      context: context,
      builder: (_) => const _RestoreBackupDialog(),
    );
    if (restored != null && mounted) {
      ref.invalidate(databaseSummaryProvider);
      setState(() {
        _statusMessage =
            'Restored ${restored.totalRows} records from schema '
            'v${restored.schemaVersion} backup. Goal locking triggers verified.';
      });
    }
  }

  Future<void> _syncReminders() async {
    final settings = await ref
        .read(prayerRepositoryProvider)
        .watchSettings()
        .first;
    final message = await ref
        .read(notificationServiceProvider)
        .syncPrayerReminderPreferences(settings);
    if (mounted) {
      setState(() => _statusMessage = message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final dbSummaryAsync = ref.watch(databaseSummaryProvider);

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
              assetPath: 'assets/images/settings_banner.jpg',
              overline: 'System · Configuration',
              title: l10n.settingsTitle,
              subtitle: 'Build a meaningful life.',
              accentColor: surfaces.accentPrimary,
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: LifeOsTokens.spaceMd),
              ElevatedCard(
                borderColor: surfaces.success.withValues(alpha: 0.35),
                color: surfaces.success.withValues(alpha: 0.08),
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMd),
                child: Row(
                  children: [
                    Icon(
                      LifeOsIcons.completed,
                      size: 16,
                      color: surfaces.success,
                    ),
                    const SizedBox(width: LifeOsTokens.spaceSm),
                    Expanded(child: Text(_statusMessage!)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: LifeOsTokens.spaceLg),
            DashboardCard(
              title: l10n.settingsThemeMode,
              subtitle: l10n.settingsAppearanceSection,
              icon: LifeOsIcons.moon,
              iconColor: surfaces.accentSecondary,
              child: SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    icon: const Icon(LifeOsIcons.monitor, size: 16),
                    label: Text(l10n.settingsThemeSystem),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    icon: const Icon(LifeOsIcons.sun, size: 16),
                    label: Text(l10n.settingsThemeLight),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    icon: const Icon(LifeOsIcons.moon, size: 16),
                    label: Text(l10n.settingsThemeDark),
                  ),
                ],
                selected: <ThemeMode>{themeMode},
                onSelectionChanged: (selection) {
                  ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(selection.first);
                },
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            const BackupCenterSection(),
            const SizedBox(height: LifeOsTokens.spaceMd),
            const LinuxDesktopSection(),
            const SizedBox(height: LifeOsTokens.spaceMd),
            DashboardCard(
              title: 'Plaintext JSON Backup (Legacy)',
              subtitle: 'Export or restore all SQLite tables as unencrypted JSON',
              icon: LifeOsIcons.download,
              iconColor: surfaces.accentPrimary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Encrypted backup archives and SQLCipher storage are planned for future hardening.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: LifeOsTokens.spaceMd),
                  Wrap(
                    spacing: LifeOsTokens.spaceSm,
                    runSpacing: LifeOsTokens.spaceSm,
                    children: [
                      PrimaryButton(
                        onPressed: _exportBackup,
                        icon: LifeOsIcons.upload,
                        child: const Text('Export backup'),
                      ),
                      SecondaryButton(
                        onPressed: _openRestoreDialog,
                        icon: LifeOsIcons.refresh,
                        child: const Text('Restore from JSON'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            DashboardCard(
              title: 'Gentle opt-in reminders',
              subtitle: 'Notifications',
              icon: LifeOsIcons.bell,
              iconColor: LifeOsTokens.accentPrayer,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LifeOS never sends noisy or guilt-based notifications. Sync applies only the prayer reminders you explicitly enabled.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: LifeOsTokens.spaceMd),
                  SecondaryButton(
                    onPressed: _syncReminders,
                    icon: LifeOsIcons.bell,
                    child: const Text('Sync reminder preferences'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            const AiSettingsSection(),
            const SizedBox(height: LifeOsTokens.spaceMd),
            DashboardCard(
              title: l10n.settingsPrivacyTitle,
              subtitle: l10n.settingsPrivacySection,
              icon: LifeOsIcons.shieldCheck,
              iconColor: surfaces.success,
              child: Text(
                l10n.settingsPrivacyBody,
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            DashboardCard(
              title: l10n.settingsLanguageLabel,
              subtitle: l10n.settingsLocalizationSection,
              icon: LifeOsIcons.compass,
              iconColor: surfaces.accentPrimary,
              child: Text(
                l10n.settingsLanguageValue,
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            DashboardCard(
              title: l10n.settingsDatabaseSection,
              subtitle: l10n.settingsTableCounts,
              icon: LifeOsIcons.database,
              iconColor: surfaces.success,
              child: dbSummaryAsync.when(
                data: (summary) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.dashboardSchemaVersion(summary.schemaVersion)} · '
                      '${l10n.dashboardTotalRecords(summary.totalRecords)}',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: LifeOsTokens.spaceMd),
                    Wrap(
                      spacing: LifeOsTokens.spaceSm,
                      runSpacing: LifeOsTokens.spaceSm,
                      children: [
                        for (final entry in summary.tableCounts.entries)
                          Container(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: surfaces.cardElevated,
                              borderRadius: LifeOsTokens.borderRadius(
                                LifeOsTokens.radiusSm,
                              ),
                              border: Border.all(
                                color: surfaces.subtleBorder,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              '${entry.key}: ${entry.value}',
                              style: LifeOsTokens.caption(
                                color: theme.colorScheme.onSurfaceVariant,
                                size: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                loading: () => const LoadingSkeleton(height: 64),
                error: (_, _) => Text(
                  l10n.dashboardDatabaseError,
                  style: LifeOsTokens.bodySmall(color: surfaces.error),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RestoreBackupDialog extends ConsumerStatefulWidget {
  const _RestoreBackupDialog();

  @override
  ConsumerState<_RestoreBackupDialog> createState() =>
      _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends ConsumerState<_RestoreBackupDialog> {
  final _jsonController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: 'Restore from JSON backup',
      subtitle: 'Atomically validates schema version before restoring.',
      icon: LifeOsIcons.refresh,
      maxWidth: 520,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          onPressed: () async {
            try {
              final summary = await ref
                  .read(backupServiceProvider)
                  .restoreBackup(_jsonController.text);
              if (context.mounted) Navigator.of(context).pop(summary);
            } on BackupException catch (e) {
              if (mounted) setState(() => _error = e.message);
            }
          },
          child: const Text('Restore'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _jsonController,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Backup JSON',
              hintText: 'Paste exported LifeOS JSON here...',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(_error!, style: LifeOsTokens.bodySmall(color: surfaces.error)),
          ],
        ],
      ),
    );
  }
}
