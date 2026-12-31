import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_key.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../projects/data/projects_repository.dart';
import '../../data/study_center_providers.dart';
import '../../data/study_export_service.dart';
import '../../domain/study_models.dart';
import '../../domain/study_timer_math.dart';

enum _JournalDateFilter { all, today, week, month, custom }

/// Complete historical Study Journal with search, filters, details, editing,
/// confirmed soft-deletion, and CSV/JSON export.
class StudyJournalView extends ConsumerStatefulWidget {
  const StudyJournalView({super.key});

  @override
  ConsumerState<StudyJournalView> createState() => _StudyJournalViewState();
}

class _StudyJournalViewState extends ConsumerState<StudyJournalView> {
  final _searchController = TextEditingController();
  String _query = '';
  _JournalDateFilter _dateFilter = _JournalDateFilter.all;
  DateTimeRange? _customRange;
  String? _subjectFilter; // null = all
  String? _projectFilter; // null = all

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final sessionsAsync = ref.watch(studySessionsStreamProvider);
    final subjects = ref.watch(studySubjectsStreamProvider).value ?? const [];
    final projects = ref.watch(projectsStreamProvider).value ?? const [];
    final projectNames = ref.watch(studyProjectNamesProvider);
    final subjectById = {for (final s in subjects) s.id: s};

    final allSessions = (sessionsAsync.value ?? const <StudyCenterSession>[])
        .where((s) => !s.status.isInProgress)
        .toList(growable: false);
    final filtered = _applyFilters(allSessions, projectNames);

    // Group chronologically by local calendar day.
    final grouped = <DateTime, List<StudyCenterSession>>{};
    for (final s in filtered) {
      final day = dateOnly(s.startedAt.toLocal());
      grouped.putIfAbsent(day, () => <StudyCenterSession>[]).add(s);
    }
    final days = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final totalFilteredSeconds = filtered
        .where((s) => s.status == StudySessionStatus.completed)
        .fold<int>(0, (sum, s) => sum + s.effectiveStudySeconds);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 520;
        final hPad = isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg;

        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            hPad,
            LifeOsTokens.spaceMd,
            hPad,
            LifeOsTokens.spaceXl,
          ),
          children: [
            // Search & export toolbar
            Wrap(
              spacing: LifeOsTokens.spaceSm,
              runSpacing: LifeOsTokens.spaceSm,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isCompact ? double.infinity : 360,
                  ),
                  child: SearchField(
                    controller: _searchController,
                    hintText: 'Search subject, topic, notes, project...',
                    onChanged: (v) => setState(() => _query = v),
                    trailing: _query.isNotEmpty
                        ? LifeOsIconButton(
                            icon: LifeOsIcons.close,
                            tooltip: 'Clear search',
                            size: 26,
                            iconSize: 13,
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                ),
                Wrap(
                  spacing: LifeOsTokens.spaceSm,
                  children: [
                    SecondaryButton(
                      icon: LifeOsIcons.download,
                      onPressed: filtered.isEmpty
                          ? null
                          : () => _openExportDialog(
                                context,
                                filtered,
                                projectNames,
                                StudyExportFormat.csv,
                              ),
                      child: const Text('Export CSV'),
                    ),
                    SecondaryButton(
                      icon: LifeOsIcons.fileText,
                      onPressed: filtered.isEmpty
                          ? null
                          : () => _openExportDialog(
                                context,
                                filtered,
                                projectNames,
                                StudyExportFormat.json,
                              ),
                      child: const Text('Export JSON'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceSm),

            // Filter chips + Subject/Project dropdowns
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                LifeOsFilterChip(
                  label: 'All time',
                  selected: _dateFilter == _JournalDateFilter.all,
                  onSelected: (_) =>
                      setState(() => _dateFilter = _JournalDateFilter.all),
                ),
                LifeOsFilterChip(
                  label: 'Today',
                  selected: _dateFilter == _JournalDateFilter.today,
                  onSelected: (_) =>
                      setState(() => _dateFilter = _JournalDateFilter.today),
                ),
                LifeOsFilterChip(
                  label: '7 days',
                  selected: _dateFilter == _JournalDateFilter.week,
                  onSelected: (_) =>
                      setState(() => _dateFilter = _JournalDateFilter.week),
                ),
                LifeOsFilterChip(
                  label: '30 days',
                  selected: _dateFilter == _JournalDateFilter.month,
                  onSelected: (_) =>
                      setState(() => _dateFilter = _JournalDateFilter.month),
                ),
                LifeOsFilterChip(
                  label: _dateFilter == _JournalDateFilter.custom &&
                          _customRange != null
                      ? '${DateFormat('MMM d').format(_customRange!.start)} – ${DateFormat('MMM d').format(_customRange!.end)}'
                      : 'Date range',
                  icon: LifeOsIcons.calendar,
                  selected: _dateFilter == _JournalDateFilter.custom,
                  onSelected: (_) => _pickDateRange(context),
                ),
                if (subjects.isNotEmpty)
                  _CompactFilterDropdown(
                    value: _subjectFilter,
                    hint: 'All subjects',
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All subjects'),
                      ),
                      for (final s in subjects)
                        DropdownMenuItem<String?>(
                          value: s.id,
                          child: Text(
                            s.isArchived ? '${s.name} (Archived)' : s.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _subjectFilter = v),
                  ),
                if (projects.isNotEmpty)
                  _CompactFilterDropdown(
                    value: _projectFilter,
                    hint: 'All projects',
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All projects'),
                      ),
                      for (final p in projects)
                        DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => setState(() => _projectFilter = v),
                  ),
                if (_hasActiveFilters)
                  GhostButton(
                    icon: LifeOsIcons.close,
                    onPressed: _clearFilters,
                    child: const Text('Reset'),
                  ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),

            // Summary strip
            Row(
              children: [
                Text(
                  '${filtered.length} ${filtered.length == 1 ? 'session' : 'sessions'}',
                  style: LifeOsTokens.caption(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    weight: LifeOsTokens.weightMedium,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '·',
                    style: LifeOsTokens.caption(color: surfaces.textMuted),
                  ),
                ),
                Text(
                  '${StudyTimerMath.formatCompact(totalFilteredSeconds)} completed study time',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),

            if (sessionsAsync.isLoading)
              const LoadingSkeleton(height: 120)
            else if (filtered.isEmpty)
              ElevatedCard(
                padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.fileText,
                  iconColor: LifeOsTokens.highlightCyan,
                  title: _hasActiveFilters
                      ? 'No sessions match these filters'
                      : 'Your Study Journal is empty',
                  subtitle: _hasActiveFilters
                      ? 'Adjust your search or date filters to view earlier records.'
                      : 'Completed sessions are archived here permanently with full pause intervals.',
                ),
              )
            else
              for (final day in days) ...[
                _DayGroupHeader(
                  day: day,
                  sessions: grouped[day]!,
                ),
                const SizedBox(height: 8),
                ElevatedCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (int i = 0; i < grouped[day]!.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: surfaces.subtleBorder),
                        _JournalSessionRow(
                          session: grouped[day]![i],
                          subject: grouped[day]![i].subjectId != null
                              ? subjectById[grouped[day]![i].subjectId!]
                              : null,
                          projectName: grouped[day]![i].projectId != null
                              ? projectNames[grouped[day]![i].projectId!]
                              : null,
                          onTap: () => showStudySessionDetailDialog(
                            context,
                            ref,
                            grouped[day]![i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: LifeOsTokens.spaceLg),
              ],
          ],
        );
      },
    );
  }

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty ||
      _dateFilter != _JournalDateFilter.all ||
      _subjectFilter != null ||
      _projectFilter != null;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _dateFilter = _JournalDateFilter.all;
      _customRange = null;
      _subjectFilter = null;
      _projectFilter = null;
    });
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 6)),
            end: now,
          ),
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _dateFilter = _JournalDateFilter.custom;
      });
    }
  }

  List<StudyCenterSession> _applyFilters(
    List<StudyCenterSession> sessions,
    Map<String, String> projectNames,
  ) {
    final q = _query.trim().toLowerCase();
    final today = dateOnly(DateTime.now());

    return sessions.where((s) {
      final day = dateOnly(s.startedAt.toLocal());
      switch (_dateFilter) {
        case _JournalDateFilter.all:
          break;
        case _JournalDateFilter.today:
          if (day != today) return false;
        case _JournalDateFilter.week:
          if (day.isBefore(today.subtract(const Duration(days: 6)))) {
            return false;
          }
        case _JournalDateFilter.month:
          if (day.isBefore(today.subtract(const Duration(days: 29)))) {
            return false;
          }
        case _JournalDateFilter.custom:
          if (_customRange != null) {
            final start = dateOnly(_customRange!.start);
            final end = dateOnly(_customRange!.end);
            if (day.isBefore(start) || day.isAfter(end)) return false;
          }
      }

      if (_subjectFilter != null && s.subjectId != _subjectFilter) {
        return false;
      }
      if (_projectFilter != null && s.projectId != _projectFilter) {
        return false;
      }

      if (q.isNotEmpty) {
        final project =
            s.projectId != null ? (projectNames[s.projectId!] ?? '') : '';
        final haystack =
            '${s.subject} ${s.topic} ${s.notes} $project'.toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> _openExportDialog(
    BuildContext context,
    List<StudyCenterSession> sessions,
    Map<String, String> projectNames,
    StudyExportFormat format,
  ) async {
    final service = StudyExportService(ref.read(studyCenterRepositoryProvider));
    final result = await service.buildExport(
      sessions: sessions,
      projectNames: projectNames,
      format: format,
      nowUtc: DateTime.now().toUtc(),
    );
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: 'Export Study Journal (${format.label})',
        subtitle:
            '${sessions.length} ${sessions.length == 1 ? 'record' : 'records'} · ${result.filename}',
        icon: LifeOsIcons.download,
        maxWidth: 560,
        actions: [
          SecondaryButton(
            icon: LifeOsIcons.copy,
            onPressed: () async {
              await service.copyToClipboard(result);
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Copied ${format.label} export to clipboard.'),
                  ),
                );
              }
            },
            child: const Text('Copy'),
          ),
          PrimaryButton(
            icon: LifeOsIcons.share,
            onPressed: () async {
              final path = await service.saveAndShare(result, format);
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      path != null
                          ? 'Saved export to $path'
                          : '${format.label} export ready to share.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Save & Share'),
          ),
        ],
        child: Container(
          constraints: const BoxConstraints(maxHeight: 240),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: LifeOsSurfaceColors.of(ctx).canvasBackground,
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
            border: Border.all(
              color: LifeOsSurfaceColors.of(ctx).subtleBorder,
            ),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              result.content.length > 4000
                  ? '${result.content.substring(0, 4000)}\n\n... (preview truncated; full file will be exported)'
                  : result.content,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayGroupHeader extends StatelessWidget {
  const _DayGroupHeader({required this.day, required this.sessions});

  final DateTime day;
  final List<StudyCenterSession> sessions;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final today = dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final label = day == today
        ? 'Today · ${DateFormat('MMM d').format(day)}'
        : (day == yesterday
            ? 'Yesterday · ${DateFormat('MMM d').format(day)}'
            : DateFormat('EEEE, MMM d, y').format(day));

    final dayTotal = sessions
        .where((s) => s.status == StudySessionStatus.completed)
        .fold<int>(0, (sum, s) => sum + s.effectiveStudySeconds);

    return Row(
      children: [
        Text(
          label.toUpperCase(),
          style: LifeOsTokens.sectionOverline(
            color: surfaces.textMuted,
            size: 10.5,
          ),
        ),
        const Spacer(),
        Text(
          StudyTimerMath.formatCompact(dayTotal),
          style: LifeOsTokens.caption(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            weight: LifeOsTokens.weightMedium,
          ),
        ),
      ],
    );
  }
}

class _JournalSessionRow extends StatelessWidget {
  const _JournalSessionRow({
    required this.session,
    required this.subject,
    required this.projectName,
    required this.onTap,
  });

  final StudyCenterSession session;
  final StudySubjectItem? subject;
  final String? projectName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final timeFmt = DateFormat('HH:mm');
    final startStr = timeFmt.format(session.startedAt.toLocal());
    final endStr = session.endedAt != null
        ? timeFmt.format(session.endedAt!.toLocal())
        : null;
    final color = subject?.color ?? LifeOsTokens.primary;
    final isCancelled = session.status == StudySessionStatus.cancelled;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: LifeOsTokens.spaceMd,
          vertical: 13,
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 36,
              decoration: BoxDecoration(
                color: isCancelled ? surfaces.textMuted : color,
                borderRadius: LifeOsTokens.borderRadius(4),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          session.topic.isEmpty
                              ? session.subject
                              : '${session.subject} · ${session.topic}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: isCancelled ? surfaces.textMuted : null,
                              ),
                        ),
                      ),
                      if (subject?.isArchived == true) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Archived',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 10,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      Text(
                        endStr != null ? '$startStr – $endStr' : startStr,
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                          size: 11.5,
                        ),
                      ),
                      Text(
                        session.timerMode.label,
                        style: LifeOsTokens.caption(
                          color: session.timerMode == StudyTimerMode.pomodoro
                              ? LifeOsTokens.secondary
                              : surfaces.textMuted,
                          size: 11.5,
                        ),
                      ),
                      if (projectName != null)
                        Text(
                          projectName!,
                          style: LifeOsTokens.caption(
                            color: LifeOsTokens.highlightCyan,
                            size: 11.5,
                          ),
                        ),
                      if (session.breakSeconds > 0)
                        Text(
                          '${StudyTimerMath.formatCompact(session.breakSeconds)} break',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 11.5,
                          ),
                        ),
                      if (isCancelled)
                        Text(
                          'Cancelled',
                          style: LifeOsTokens.caption(
                            color: LifeOsTokens.error,
                            size: 11.5,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              StudyTimerMath.formatCompact(session.effectiveStudySeconds),
              style: LifeOsTokens.numeric(
                color: isCancelled
                    ? surfaces.textMuted
                    : Theme.of(context).colorScheme.onSurface,
                size: 14,
                weight: LifeOsTokens.weightMedium,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              LifeOsIcons.chevronRight,
              size: 14,
              color: surfaces.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactFilterDropdown extends StatelessWidget {
  const _CompactFilterDropdown({
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  final String? value;
  final String hint;
  final List<DropdownMenuItem<String?>> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        border: Border.all(
          color: value != null ? surfaces.softBorder : surfaces.subtleBorder,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          hint: Text(
            hint,
            style: LifeOsTokens.caption(color: surfaces.textMuted, size: 12),
          ),
          style: LifeOsTokens.caption(
            color: Theme.of(context).colorScheme.onSurface,
            size: 12,
          ),
          icon: Icon(
            LifeOsIcons.chevronDown,
            size: 13,
            color: surfaces.textMuted,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Shared detail modal showing complete session metadata, pause intervals,
/// edit trigger, and confirmed soft-delete trigger.
Future<void> showStudySessionDetailDialog(
  BuildContext context,
  WidgetRef ref,
  StudyCenterSession session,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _SessionDetailDialog(session: session),
  );
}

class _SessionDetailDialog extends ConsumerWidget {
  const _SessionDetailDialog({required this.session});

  final StudyCenterSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final pausesAsync = ref.watch(studyPausesBySessionProvider(session.id));
    final projectNames = ref.watch(studyProjectNamesProvider);
    final dtFmt = DateFormat('MMM d, y · HH:mm:ss');
    final timeFmt = DateFormat('HH:mm:ss');

    final projectName =
        session.projectId != null ? projectNames[session.projectId!] : null;

    return CustomDialog(
      title: session.subject,
      subtitle: session.topic.isEmpty
          ? '${session.timerMode.label} · ${session.status.label}'
          : session.topic,
      icon: LifeOsIcons.timer,
      maxWidth: 540,
      actions: [
        GhostButton(
          icon: LifeOsIcons.delete,
          color: LifeOsTokens.error,
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (confirmCtx) => CustomDialog(
                title: 'Delete study session?',
                icon: LifeOsIcons.alertTriangle,
                maxWidth: 400,
                actions: [
                  SecondaryButton(
                    onPressed: () => Navigator.of(confirmCtx).pop(false),
                    child: const Text('Cancel'),
                  ),
                  PrimaryButton(
                    color: LifeOsTokens.error,
                    foregroundColor: Colors.white,
                    onPressed: () => Navigator.of(confirmCtx).pop(true),
                    child: const Text('Delete'),
                  ),
                ],
                child: const Text(
                  'This record will be removed from your journal and statistics. Soft-deleted records remain protected in the local database.',
                ),
              ),
            );
            if (confirm == true && context.mounted) {
              await ref.read(studyCenterRepositoryProvider).softDeleteSession(
                    id: session.id,
                    nowUtc: DateTime.now().toUtc(),
                  );
              if (context.mounted) Navigator.of(context).pop();
            }
          },
          child: const Text('Delete'),
        ),
        SecondaryButton(
          icon: LifeOsIcons.edit,
          onPressed: () {
            Navigator.of(context).pop();
            showDialog<void>(
              context: context,
              builder: (_) => _EditSessionDialog(session: session),
            );
          },
          child: const Text('Edit'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _DetailRow('Status', session.status.label),
          _DetailRow('Timer Mode', session.timerMode.label),
          if (projectName != null) _DetailRow('Project', projectName),
          _DetailRow(
            'Actual Study',
            StudyTimerMath.formatDuration(
              session.effectiveStudySeconds,
              forceHours: true,
            ),
          ),
          _DetailRow(
            'Break Time',
            StudyTimerMath.formatDuration(
              session.breakSeconds,
              forceHours: true,
            ),
          ),
          if (session.timerMode == StudyTimerMode.pomodoro)
            _DetailRow('Completed Rounds', '${session.completedRounds}'),
          _DetailRow('Started', dtFmt.format(session.startedAt.toLocal())),
          _DetailRow(
            'Ended',
            session.endedAt != null
                ? dtFmt.format(session.endedAt!.toLocal())
                : '—',
          ),
          _DetailRow('UUID', session.id, monospace: true),
          _DetailRow('Created', dtFmt.format(session.createdAt.toLocal())),
          _DetailRow('Modified', dtFmt.format(session.updatedAt.toLocal())),
          if (session.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'NOTES',
              style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: surfaces.canvasBackground,
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                border: Border.all(color: surfaces.subtleBorder),
              ),
              child: Text(
                session.notes,
                style: LifeOsTokens.bodySmall(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'PAUSE & BREAK INTERVALS',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: 6),
          pausesAsync.when(
            data: (pauses) {
              if (pauses.isEmpty) {
                return Text(
                  'Uninterrupted session — no pauses recorded.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                );
              }
              return Column(
                children: [
                  for (final p in pauses)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(
                            p.pauseKind == StudyPauseKind.manual
                                ? LifeOsIcons.pause
                                : LifeOsIcons.hourglass,
                            size: 13,
                            color: p.pauseKind == StudyPauseKind.manual
                                ? LifeOsTokens.warning
                                : LifeOsTokens.secondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${p.pauseKind.label}: ${timeFmt.format(p.pausedAt.toLocal())}'
                              '${p.resumedAt != null ? ' – ${timeFmt.format(p.resumedAt!.toLocal())}' : ' (open)'}',
                              style: LifeOsTokens.caption(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Text(
                            StudyTimerMath.formatCompact(
                              p.durationSecondsAt(DateTime.now().toUtc()),
                            ),
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
            loading: () => const LoadingSkeleton(height: 24),
            error: (e, _) => Text('Unable to load pauses: $e'),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.monospace = false});

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: LifeOsTokens.caption(color: surfaces.textMuted),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: monospace
                  ? TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    )
                  : LifeOsTokens.bodySmall(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditSessionDialog extends ConsumerStatefulWidget {
  const _EditSessionDialog({required this.session});

  final StudyCenterSession session;

  @override
  ConsumerState<_EditSessionDialog> createState() => _EditSessionDialogState();
}

class _EditSessionDialogState extends ConsumerState<_EditSessionDialog> {
  late final TextEditingController _subjectCtrl;
  late final TextEditingController _topicCtrl;
  late final TextEditingController _studyMinCtrl;
  late final TextEditingController _breakMinCtrl;
  late final TextEditingController _notesCtrl;
  late String? _subjectId;
  late String? _projectId;
  late DateTime _startedAtLocal;
  late StudySessionStatus _status;

  @override
  void initState() {
    super.initState();
    final s = widget.session;
    _subjectCtrl = TextEditingController(text: s.subject);
    _topicCtrl = TextEditingController(text: s.topic);
    _studyMinCtrl = TextEditingController(
      text: (s.effectiveStudySeconds / 60).round().toString(),
    );
    _breakMinCtrl = TextEditingController(
      text: (s.breakSeconds / 60).round().toString(),
    );
    _notesCtrl = TextEditingController(text: s.notes);
    _subjectId = s.subjectId;
    _projectId = s.projectId;
    _startedAtLocal = s.startedAt.toLocal();
    _status = s.status == StudySessionStatus.cancelled
        ? StudySessionStatus.cancelled
        : StudySessionStatus.completed;
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _topicCtrl.dispose();
    _studyMinCtrl.dispose();
    _breakMinCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(studySubjectsStreamProvider).value ?? const [];
    final projects = ref.watch(projectsStreamProvider).value ?? const [];

    return CustomDialog(
      title: 'Edit Session Record',
      icon: LifeOsIcons.edit,
      maxWidth: 480,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          onPressed: () async {
            final studyMin = int.tryParse(_studyMinCtrl.text.trim()) ?? 0;
            final breakMin = int.tryParse(_breakMinCtrl.text.trim()) ?? 0;
            final subjectName = _subjectCtrl.text.trim().isEmpty
                ? 'General'
                : _subjectCtrl.text.trim();
            await ref
                .read(studyCenterRepositoryProvider)
                .updateHistoricalSession(
                  id: widget.session.id,
                  subjectId: _subjectId,
                  subjectName: subjectName,
                  projectId: _projectId,
                  topic: _topicCtrl.text,
                  startedAtUtc: _startedAtLocal.toUtc(),
                  actualStudySeconds: studyMin * 60,
                  breakSeconds: breakMin * 60,
                  status: _status,
                  notes: _notesCtrl.text,
                  nowUtc: DateTime.now().toUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save changes'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (subjects.isNotEmpty) ...[
            DropdownButtonFormField<String?>(
              initialValue: subjects.any((s) => s.id == _subjectId)
                  ? _subjectId
                  : null,
              decoration: const InputDecoration(labelText: 'Subject'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Custom / Unlinked'),
                ),
                for (final s in subjects)
                  DropdownMenuItem<String?>(
                    value: s.id,
                    child: Text(s.isArchived ? '${s.name} (Archived)' : s.name),
                  ),
              ],
              onChanged: (id) {
                setState(() {
                  _subjectId = id;
                  if (id != null) {
                    _subjectCtrl.text =
                        subjects.firstWhere((s) => s.id == id).name;
                  }
                });
              },
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
          ],
          TextField(
            controller: _subjectCtrl,
            decoration: const InputDecoration(labelText: 'Subject name'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _topicCtrl,
            decoration: const InputDecoration(labelText: 'Topic'),
          ),
          if (projects.isNotEmpty) ...[
            const SizedBox(height: LifeOsTokens.spaceMd),
            DropdownButtonFormField<String?>(
              initialValue: projects.any((p) => p.id == _projectId)
                  ? _projectId
                  : null,
              decoration: const InputDecoration(labelText: 'Project'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No project'),
                ),
                for (final p in projects)
                  DropdownMenuItem<String?>(
                    value: p.id,
                    child: Text(p.name),
                  ),
              ],
              onChanged: (id) => setState(() => _projectId = id),
            ),
          ],
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _studyMinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Study (min)'),
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceMd),
              Expanded(
                child: TextField(
                  controller: _breakMinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Break (min)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(LifeOsIcons.calendar, size: 14),
                  label: Text(
                    DateFormat('MMM d, y HH:mm').format(_startedAtLocal),
                  ),
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _startedAtLocal,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (date == null || !context.mounted) return;
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(_startedAtLocal),
                    );
                    if (time == null) return;
                    setState(() {
                      _startedAtLocal = DateTime(
                        date.year,
                        date.month,
                        date.day,
                        time.hour,
                        time.minute,
                      );
                    });
                  },
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              DropdownButton<StudySessionStatus>(
                value: _status,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(
                    value: StudySessionStatus.completed,
                    child: Text('Completed'),
                  ),
                  DropdownMenuItem(
                    value: StudySessionStatus.cancelled,
                    child: Text('Cancelled'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _status = v);
                },
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _notesCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
        ],
      ),
    );
  }
}
