import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/prayer_providers.dart';
import '../domain/prayer_models.dart';

/// Calm, respectful, private prayer tracker for the five daily Islamic prayers.
class PrayerScreen extends ConsumerStatefulWidget {
  const PrayerScreen({super.key});

  @override
  ConsumerState<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends ConsumerState<PrayerScreen> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = dateOnly(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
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
              const Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceMd,
                ),
                child: ModuleHeroBanner(
                  assetPath: 'assets/images/prayer_banner.jpg',
                  overline: 'Module · Devotion',
                  title: 'Prayer',
                  subtitle:
                      'Calm, private local tracking for the five daily prayers. No streaks or guilt.',
                  accentColor: LifeOsTokens.accentPrayer,
                ),
              ),
              const Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: LifeOsTokens.spaceLg,
                ),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: 'Daily & history'),
                    Tab(text: 'Statistics'),
                    Tab(text: 'Times & reminders'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _DailyPrayerTab(
                      selectedDate: _selectedDate,
                      onChangeDate: (date) =>
                          setState(() => _selectedDate = dateOnly(date)),
                    ),
                    const _PrayerStatsTab(),
                    const _PrayerTimesTab(),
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

class _DailyPrayerTab extends ConsumerWidget {
  const _DailyPrayerTab({
    required this.selectedDate,
    required this.onChangeDate,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onChangeDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final dateKey = formatDateKey(selectedDate);
    final logsAsync = ref.watch(prayerLogsForDateProvider(dateKey));
    final settings = ref.watch(prayerSettingsProvider).value ?? const [];
    final timeByPrayer = <PrayerName, String>{
      for (final s in settings) s.prayerName: s.scheduledTime,
    };
    final recentAsync = ref.watch(prayerRecentLogsProvider);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        ElevatedCard(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: LifeOsTokens.spaceSm,
            vertical: 6,
          ),
          child: Row(
            children: [
              LifeOsIconButton(
                icon: LifeOsIcons.chevronLeft,
                tooltip: 'Previous day',
                showBorder: false,
                backgroundColor: Colors.transparent,
                onPressed: () =>
                    onChangeDate(selectedDate.subtract(const Duration(days: 1))),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    isSameCalendarDay(selectedDate, DateTime.now())
                        ? 'Today · $dateKey'
                        : dateKey,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              LifeOsIconButton(
                icon: LifeOsIcons.chevronRight,
                tooltip: 'Next day',
                showBorder: false,
                backgroundColor: Colors.transparent,
                onPressed: () =>
                    onChangeDate(selectedDate.add(const Duration(days: 1))),
              ),
              GhostButton(
                color: LifeOsTokens.accentPrayer,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) onChangeDate(picked);
                },
                child: const Text('Pick date'),
              ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        logsAsync.when(
          data: (logs) {
            final logByPrayer = <PrayerName, PrayerLogEntry>{
              for (final log in logs) log.prayerName: log,
            };

            return ElevatedCard(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              child: Column(
                children: [
                  for (int i = 0; i < PrayerName.values.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: surfaces.subtleBorder),
                    Builder(
                      builder: (context) {
                        final prayer = PrayerName.values[i];
                        final entry = logByPrayer[prayer];
                        final scheduled =
                            timeByPrayer[prayer] ?? prayer.defaultLocalTime;
                        final status = entry?.status;
                        final label = status == null
                            ? 'Log'
                            : switch (status) {
                                PrayerStatus.mosqueOnTime => 'Mosque · On time',
                                PrayerStatus.homeOnTime => 'Home · On time',
                                PrayerStatus.late => 'Late',
                                PrayerStatus.notPerformed => 'Missed',
                              };
                        return PrayerStatusCard(
                          flat: true,
                          name: prayer.label,
                          timeLabel:
                              entry?.note != null && entry!.note!.isNotEmpty
                                  ? '$scheduled · ${entry.note}'
                                  : scheduled,
                          statusLabel: label,
                          isCompleted: status == PrayerStatus.mosqueOnTime ||
                              status == PrayerStatus.homeOnTime ||
                              status == PrayerStatus.late,
                          inMosque: status == PrayerStatus.mosqueOnTime,
                          isMissed: status == PrayerStatus.notPerformed,
                          onTap: () => _showPrayerLogDialog(
                            context,
                            dateKey: dateKey,
                            prayer: prayer,
                            existing: entry,
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            );
          },
          loading: () => const LoadingSkeleton(height: 180),
          error: (e, _) => Text('Unable to load prayer logs: $e'),
        ),
        const SizedBox(height: LifeOsTokens.spaceXl),
        const SectionHeader(
          title: 'Recent history',
          subtitle: 'Private records stored locally on this device',
          icon: LifeOsIcons.history,
          iconColor: LifeOsTokens.accentPrayer,
        ),
        const SizedBox(height: LifeOsTokens.spaceMdSm),
        recentAsync.when(
          data: (logs) {
            if (logs.isEmpty) {
              return ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
                child: Text(
                  'No prayer records stored yet.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < logs.length && i < 20; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  ElevatedCard(
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: LifeOsTokens.spaceMd,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${logs[i].prayerName.label} · ${logs[i].prayerDate}',
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                '${logs[i].status.label}'
                                '${logs[i].note != null ? ' — ${logs[i].note}' : ''}',
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GhostButton(
                          color: LifeOsTokens.accentPrayer,
                          onPressed: () => _showPrayerLogDialog(
                            context,
                            dateKey: logs[i].prayerDate,
                            prayer: logs[i].prayerName,
                            existing: logs[i],
                          ),
                          child: const Text('Correct'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 64),
          error: (e, _) => Text('Unable to load history: $e'),
        ),
      ],
    );
  }
}

class _PrayerStatsTab extends ConsumerWidget {
  const _PrayerStatsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dateOnly(ref.watch(clockProvider).nowUtc().toLocal());
    final weekStart = formatDateKey(today.subtract(const Duration(days: 6)));
    final monthStart = formatDateKey(DateTime(today.year, today.month, 1));
    final endKey = formatDateKey(today);
    final daysInMonth = today.day;

    final weekAsync = ref.watch(
      prayerLogsRangeProvider((start: weekStart, end: endKey)),
    );
    final monthAsync = ref.watch(
      prayerLogsRangeProvider((start: monthStart, end: endKey)),
    );

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        weekAsync.when(
          data: (logs) => _StatsCard(
            title: 'Last 7 days ($weekStart to $endKey)',
            stats: PrayerPeriodStats.fromLogs(logs, daysInPeriod: 7),
          ),
          loading: () => const LoadingSkeleton(height: 180),
          error: (e, _) => Text('Unable to load weekly statistics: $e'),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        monthAsync.when(
          data: (logs) => _StatsCard(
            title: 'This month ($monthStart to $endKey)',
            stats: PrayerPeriodStats.fromLogs(logs, daysInPeriod: daysInMonth),
          ),
          loading: () => const LoadingSkeleton(height: 180),
          error: (e, _) => Text('Unable to load monthly statistics: $e'),
        ),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.title, required this.stats});

  final String title;
  final PrayerPeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final onTimeRatio = stats.totalExpected <= 0
        ? 0.0
        : (stats.onTimeCount / stats.totalExpected).clamp(0.0, 1.0);

    return ElevatedCard(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProgressRing(
                value: onTimeRatio,
                size: 72,
                strokeWidth: 6,
                color: LifeOsTokens.accentPrayer,
                label: 'on time',
              ),
              const SizedBox(width: LifeOsTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      '${stats.totalLogged} of ${stats.totalExpected} prayers logged · ${stats.onTimeCount} on time',
                      style: LifeOsTokens.caption(color: surfaces.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceLg),
          _StatRow(
            label: PrayerStatus.mosqueOnTime.label,
            count: stats.mosqueOnTime,
            total: stats.totalExpected,
            color: surfaces.success,
          ),
          _StatRow(
            label: PrayerStatus.homeOnTime.label,
            count: stats.homeOnTime,
            total: stats.totalExpected,
            color: surfaces.accentPrimary,
          ),
          _StatRow(
            label: PrayerStatus.late.label,
            count: stats.late,
            total: stats.totalExpected,
            color: surfaces.warning,
          ),
          _StatRow(
            label: PrayerStatus.notPerformed.label,
            count: stats.notPerformed,
            total: stats.totalExpected,
            color: surfaces.error,
          ),
          _StatRow(
            label: 'Not logged yet',
            count: stats.unlogged,
            total: stats.totalExpected,
            color: surfaces.textMuted,
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fraction = total <= 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: LifeOsTokens.spaceSm),
      child: ProgressBar(
        value: fraction,
        height: 5,
        color: color,
        label: '$label ($count)',
        showPercentage: true,
      ),
    );
  }
}

class _PrayerTimesTab extends ConsumerWidget {
  const _PrayerTimesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(prayerSettingsProvider);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        ElevatedCard(
          borderColor: surfaces.warning.withValues(alpha: 0.35),
          color: surfaces.warning.withValues(alpha: 0.08),
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMd),
          child: Row(
            children: [
              Icon(
                LifeOsIcons.info,
                size: 16,
                color: surfaces.warning,
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: Text(
                  'Scheduled prayer-time reminders are not active yet. '
                  'Reminder toggles save your preferences locally only.',
                  style: LifeOsTokens.bodySmall(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        settingsAsync.when(
          data: (settings) => Column(
            children: [
              for (int i = 0; i < settings.length; i++) ...[
                if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                ElevatedCard(
                  borderRadius:
                      LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: LifeOsTokens.spaceMd,
                    vertical: LifeOsTokens.spaceMdSm,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LifeOsIcons.pending,
                        size: 16,
                        color: LifeOsTokens.accentPrayer,
                      ),
                      const SizedBox(width: LifeOsTokens.spaceMdSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              settings[i].prayerName.label,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              '${settings[i].scheduledTime}'
                              '${settings[i].reminderEnabled ? ' · Reminder ${settings[i].reminderOffsetMinutes} min before' : ' · No reminder'}',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SecondaryButton(
                        height: 36,
                        onPressed: () =>
                            _showPrayerTimeDialog(context, settings[i]),
                        child: const Text('Configure'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          loading: () => const LoadingSkeleton(height: 160),
          error: (e, _) => Text('Unable to load prayer times: $e'),
        ),
      ],
    );
  }
}

Future<void> _showPrayerLogDialog(
  BuildContext context, {
  required String dateKey,
  required PrayerName prayer,
  PrayerLogEntry? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _PrayerLogDialog(dateKey: dateKey, prayer: prayer, existing: existing),
  );
}

class _PrayerLogDialog extends ConsumerStatefulWidget {
  const _PrayerLogDialog({
    required this.dateKey,
    required this.prayer,
    this.existing,
  });

  final String dateKey;
  final PrayerName prayer;
  final PrayerLogEntry? existing;

  @override
  ConsumerState<_PrayerLogDialog> createState() => _PrayerLogDialogState();
}

class _PrayerLogDialogState extends ConsumerState<_PrayerLogDialog> {
  late PrayerStatus _status;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _status = widget.existing?.status ?? PrayerStatus.mosqueOnTime;
    _noteController = TextEditingController(text: widget.existing?.note ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: '${widget.prayer.label} · ${widget.dateKey}',
      icon: LifeOsIcons.prayer,
      maxWidth: 440,
      actions: [
        if (widget.existing != null)
          GhostButton(
            color: surfaces.error,
            onPressed: () async {
              await ref.read(prayerRepositoryProvider).clearPrayerLog(
                    dateKey: widget.dateKey,
                    prayerName: widget.prayer,
                    now: ref.read(clockProvider).nowUtc(),
                  );
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('Clear'),
          ),
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentPrayer,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            await ref.read(prayerRepositoryProvider).upsertPrayerLog(
                  id: ref.read(idGeneratorProvider).nextId(),
                  dateKey: widget.dateKey,
                  prayerName: widget.prayer,
                  status: _status,
                  note: _noteController.text,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RadioGroup<PrayerStatus>(
            groupValue: _status,
            onChanged: (value) {
              if (value != null) setState(() => _status = value);
            },
            child: Column(
              children: [
                for (final status in PrayerStatus.values)
                  RadioListTile<PrayerStatus>(
                    contentPadding: EdgeInsetsDirectional.zero,
                    value: status,
                    title: Text(status.label),
                  ),
              ],
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          TextField(
            controller: _noteController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Private note (optional)',
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _showPrayerTimeDialog(
  BuildContext context,
  PrayerTimeSetting setting,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PrayerTimeDialog(setting: setting),
  );
}

class _PrayerTimeDialog extends ConsumerStatefulWidget {
  const _PrayerTimeDialog({required this.setting});

  final PrayerTimeSetting setting;

  @override
  ConsumerState<_PrayerTimeDialog> createState() => _PrayerTimeDialogState();
}

class _PrayerTimeDialogState extends ConsumerState<_PrayerTimeDialog> {
  late TimeOfDay _time;
  late bool _reminderEnabled;
  late int _offsetMinutes;

  @override
  void initState() {
    super.initState();
    final parts = widget.setting.scheduledTime.split(':');
    _time = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 5,
      minute: int.tryParse(parts[1]) ?? 0,
    );
    _reminderEnabled = widget.setting.reminderEnabled;
    _offsetMinutes = widget.setting.reminderOffsetMinutes;
  }

  @override
  Widget build(BuildContext context) {
    final formatted =
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

    return CustomDialog(
      title: '${widget.setting.prayerName.label} time',
      icon: LifeOsIcons.pending,
      maxWidth: 400,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentPrayer,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            await ref.read(prayerRepositoryProvider).upsertPrayerSetting(
                  id: ref.read(idGeneratorProvider).nextId(),
                  prayerName: widget.setting.prayerName,
                  scheduledTime: formatted,
                  reminderEnabled: _reminderEnabled,
                  reminderOffsetMinutes: _offsetMinutes,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Scheduled time: $formatted')),
              SecondaryButton(
                height: 36,
                onPressed: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _time,
                  );
                  if (picked != null && mounted) {
                    setState(() => _time = picked);
                  }
                },
                child: const Text('Pick time'),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: const Text('Reminder preference'),
            subtitle: const Text(
              'Not active yet — saved locally only.',
            ),
            value: _reminderEnabled,
            onChanged: (value) => setState(() => _reminderEnabled = value),
          ),
          if (_reminderEnabled) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            DropdownButtonFormField<int>(
              initialValue: _offsetMinutes,
              decoration: const InputDecoration(labelText: 'Reminder timing'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('At prayer time')),
                DropdownMenuItem(value: 5, child: Text('5 minutes before')),
                DropdownMenuItem(value: 10, child: Text('10 minutes before')),
                DropdownMenuItem(value: 15, child: Text('15 minutes before')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _offsetMinutes = value);
              },
            ),
          ],
        ],
      ),
    );
  }
}
