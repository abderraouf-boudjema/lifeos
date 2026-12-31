import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../goals/data/goals_providers.dart';
import '../../goals/domain/entities/strategic_goal.dart';
import '../../tasks/data/tasks_providers.dart';
import '../../tasks/domain/task_item.dart';
import '../../tasks/presentation/tasks_screen.dart';
import '../data/calendar_providers.dart';
import '../domain/calendar_event_item.dart';

enum _CalendarViewMode { day, week, month }

const double _hourHeight = 56;
const double _timeGutterWidth = 56;
const double _snapMinutes = 15;
const List<String> _eventCategories = [
  'work',
  'study',
  'personal',
  'health',
  'quran',
  'general',
];

String _categoryLabel(String category) => switch (category) {
      'work' => 'Work',
      'study' => 'Study',
      'personal' => 'Personal',
      'health' => 'Health',
      'quran' => 'Quran',
      _ => 'General',
    };

Color _categoryColor(String category, LifeOsSurfaceColors surfaces) =>
    switch (category) {
      'work' => surfaces.highlightCyan,
      'study' => surfaces.accentPrimary,
      'personal' => surfaces.accentSecondary,
      'health' => surfaces.success,
      'quran' => LifeOsTokens.accentQuran,
      _ => surfaces.warning,
    };

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  _CalendarViewMode _viewMode = _CalendarViewMode.week;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = dateOnly(DateTime.now());
  }

  void _shift(int direction) {
    setState(() {
      _selectedDate = switch (_viewMode) {
        _CalendarViewMode.day => _selectedDate.add(Duration(days: direction)),
        _CalendarViewMode.week => _selectedDate.add(
            Duration(days: 7 * direction),
          ),
        _CalendarViewMode.month => DateTime(
            _selectedDate.year,
            _selectedDate.month + direction,
            1,
          ),
      };
    });
  }

  String _periodLabel() {
    return switch (_viewMode) {
      _CalendarViewMode.day =>
        DateFormat('EEE, MMM d, y').format(_selectedDate),
      _CalendarViewMode.week => () {
          final monday =
              _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
          final sunday = monday.add(const Duration(days: 6));
          return '${DateFormat('MMM d').format(monday)} – '
              '${DateFormat('MMM d, y').format(sunday)}';
        }(),
      _CalendarViewMode.month =>
        DateFormat('MMMM y').format(_selectedDate),
    };
  }

  Future<void> _openCreateDialog({
    required List<StrategicGoal> goals,
    DateTime? date,
    TimeOfDay? start,
    TimeOfDay? end,
    String category = 'work',
  }) {
    return showCreateOrEditEventDialog(
      context,
      goals: goals,
      initialDate: date ?? _selectedDate,
      initialStart: start ?? const TimeOfDay(hour: 9, minute: 0),
      initialEnd: end,
      initialCategory: category,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final eventsAsync = ref.watch(calendarEventsStreamProvider);
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final goals = ref.watch(goalsStreamProvider).value ?? const [];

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
              assetPath: 'assets/images/calendar_banner.jpg',
              overline: 'Time & Schedule',
              title: 'Calendar',
              subtitle:
                  'Plan your hours with time blocks alongside due operational tasks.',
              accentColor: surfaces.highlightCyan,
              actions: PrimaryButton(
                onPressed: () => _openCreateDialog(goals: goals),
                icon: LifeOsIcons.add,
                child: const Text('New event'),
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),
            Wrap(
              spacing: LifeOsTokens.spaceMd,
              runSpacing: LifeOsTokens.spaceSm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<_CalendarViewMode>(
                  segments: const [
                    ButtonSegment(
                      value: _CalendarViewMode.day,
                      label: Text('Day'),
                    ),
                    ButtonSegment(
                      value: _CalendarViewMode.week,
                      label: Text('Week'),
                    ),
                    ButtonSegment(
                      value: _CalendarViewMode.month,
                      label: Text('Month'),
                    ),
                  ],
                  selected: <_CalendarViewMode>{_viewMode},
                  onSelectionChanged: (sel) =>
                      setState(() => _viewMode = sel.first),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LifeOsIconButton(
                      icon: LifeOsIcons.chevronLeft,
                      tooltip: 'Previous period',
                      size: 34,
                      iconSize: 16,
                      onPressed: () => _shift(-1),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: LifeOsTokens.spaceMdSm,
                      ),
                      child: Text(
                        _periodLabel(),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    LifeOsIconButton(
                      icon: LifeOsIcons.chevronRight,
                      tooltip: 'Next period',
                      size: 34,
                      iconSize: 16,
                      onPressed: () => _shift(1),
                    ),
                    const SizedBox(width: LifeOsTokens.spaceSm),
                    GhostButton(
                      color: surfaces.accentPrimary,
                      onPressed: () => setState(
                        () => _selectedDate = dateOnly(DateTime.now()),
                      ),
                      child: const Text('Today'),
                    ),
                    const SizedBox(width: LifeOsTokens.spaceSm),
                    GhostButton(
                      icon: LifeOsIcons.add,
                      color: surfaces.highlightCyan,
                      onPressed: () => _openCreateDialog(goals: goals),
                      child: const Text('Time block'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            eventsAsync.when(
              data: (events) => switch (_viewMode) {
                _CalendarViewMode.day => _DaySchedule(
                    date: _selectedDate,
                    events: events,
                    tasks: tasks,
                    goals: goals,
                    onCreateBlock: (date, start, end) => _openCreateDialog(
                      goals: goals,
                      date: date,
                      start: start,
                      end: end,
                    ),
                  ),
                _CalendarViewMode.week => _TimeGrid(
                    days: _weekDays(_selectedDate),
                    events: events,
                    tasks: tasks,
                    goals: goals,
                    onSelectDay: (d) => setState(() {
                      _selectedDate = d;
                      _viewMode = _CalendarViewMode.day;
                    }),
                    onCreateBlock: (date, start, end) => _openCreateDialog(
                      goals: goals,
                      date: date,
                      start: start,
                      end: end,
                    ),
                    onEditEvent: (event) => showCreateOrEditEventDialog(
                      context,
                      goals: goals,
                      existing: event,
                    ),
                  ),
                _CalendarViewMode.month => _MonthGrid(
                    monthAnchor: _selectedDate,
                    events: events,
                    tasks: tasks,
                    onSelectDay: (d) => setState(() {
                      _selectedDate = d;
                      _viewMode = _CalendarViewMode.day;
                    }),
                  ),
              },
              loading: () => const LoadingSkeleton(height: 280),
              error: (e, _) => Text('Unable to load calendar: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

List<DateTime> _weekDays(DateTime anchor) {
  final monday = anchor.subtract(Duration(days: anchor.weekday - 1));
  return List<DateTime>.generate(
    7,
    (i) => monday.add(Duration(days: i)),
    growable: false,
  );
}

class _DaySchedule extends ConsumerWidget {
  const _DaySchedule({
    required this.date,
    required this.events,
    required this.tasks,
    required this.goals,
    required this.onCreateBlock,
  });

  final DateTime date;
  final List<CalendarEventItem> events;
  final List<TaskItem> tasks;
  final List<StrategicGoal> goals;
  final void Function(DateTime day, TimeOfDay start, TimeOfDay? end)
      onCreateBlock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final dayTasks = tasks
        .where(
          (t) => t.dueAt != null && isSameCalendarDay(t.dueAt!.toLocal(), date),
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TimeGrid(
          days: [date],
          events: events,
          tasks: tasks,
          goals: goals,
          onSelectDay: (_) {},
          onCreateBlock: onCreateBlock,
          onEditEvent: (event) => showCreateOrEditEventDialog(
            context,
            goals: goals,
            existing: event,
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        DashboardCard(
          title: 'Tasks due',
          subtitle: '${dayTasks.length} due',
          icon: LifeOsIcons.tasks,
          iconColor: surfaces.warning,
          action: GhostButton(
            icon: LifeOsIcons.add,
            color: surfaces.accentPrimary,
            onPressed: () => showCreateOrEditTaskDialog(
              context,
              goals: goals,
              initialDueDate: date,
            ),
            child: const Text('Add task'),
          ),
          child: dayTasks.isEmpty
              ? Text(
                  'No tasks due on ${formatDateKey(date)}.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                )
              : Column(
                  children: [
                    for (int i = 0; i < dayTasks.length; i++) ...[
                      if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                      TaskTile(
                        title: dayTasks[i].title,
                        priority: dayTasks[i].priority.label,
                        isCompleted:
                            dayTasks[i].status == TaskStatus.completed,
                        onToggle: (value) async {
                          await ref
                              .read(tasksRepositoryProvider)
                              .toggleCompleted(
                                task: dayTasks[i],
                                completed: value ?? false,
                                nextRecurringId:
                                    ref.read(idGeneratorProvider).nextId(),
                                now: ref.read(clockProvider).nowUtc(),
                              );
                        },
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _Selection {
  const _Selection(this.dayIndex, this.startMin, this.endMin);

  final int dayIndex;
  final double startMin;
  final double endMin;
}

class _TimedBlock {
  _TimedBlock({
    required this.event,
    required this.startMin,
    required this.endMin,
  });

  final CalendarEventItem event;
  final double startMin;
  final double endMin;
  int column = 0;
  int columns = 1;
}

/// Greedy interval column packing so overlapping work blocks sit side by side
/// instead of hiding one another.
List<_TimedBlock> _layoutDayEvents(
  List<CalendarEventItem> events,
  DateTime day,
) {
  final dayStart = DateTime(day.year, day.month, day.day);
  final nextDay = dayStart.add(const Duration(days: 1));
  final blocks = <_TimedBlock>[];

  for (final event in events) {
    if (event.isAllDay) continue;
    final start = event.startAt.toLocal();
    final end = event.endAt.toLocal();
    if (!end.isAfter(dayStart) || !start.isBefore(nextDay)) continue;
    final startMin = start.isBefore(dayStart)
        ? 0.0
        : start.difference(dayStart).inMinutes.toDouble();
    final endMin = end.isAfter(nextDay)
        ? 1440.0
        : end.difference(dayStart).inMinutes.clamp(0, 1440).toDouble();
    if (endMin <= startMin) continue;
    blocks.add(_TimedBlock(event: event, startMin: startMin, endMin: endMin));
  }
  blocks.sort((a, b) {
    final c = a.startMin.compareTo(b.startMin);
    return c != 0
        ? c
        : (b.endMin - b.startMin).compareTo(a.endMin - a.startMin);
  });

  var cluster = <_TimedBlock>[];
  var clusterEnd = 0.0;

  void flushCluster() {
    if (cluster.isEmpty) return;
    final columnEnds = <double>[];
    for (final block in cluster) {
      var placed = -1;
      for (var i = 0; i < columnEnds.length; i++) {
        if (columnEnds[i] <= block.startMin) {
          placed = i;
          break;
        }
      }
      if (placed == -1) {
        placed = columnEnds.length;
        columnEnds.add(block.endMin);
      } else {
        columnEnds[placed] = block.endMin;
      }
      block.column = placed;
    }
    for (final block in cluster) {
      block.columns = columnEnds.length;
    }
    cluster = <_TimedBlock>[];
    clusterEnd = 0;
  }

  for (final block in blocks) {
    if (cluster.isNotEmpty && block.startMin >= clusterEnd) flushCluster();
    cluster.add(block);
    clusterEnd = math.max(clusterEnd, block.endMin);
  }
  flushCluster();
  return blocks;
}

TimeOfDay _timeFromMinutes(int minutes) =>
    TimeOfDay(hour: (minutes ~/ 60).clamp(0, 23), minute: minutes % 60);

class _TimeGrid extends StatefulWidget {
  const _TimeGrid({
    required this.days,
    required this.events,
    required this.tasks,
    required this.goals,
    required this.onSelectDay,
    required this.onCreateBlock,
    required this.onEditEvent,
  });

  final List<DateTime> days;
  final List<CalendarEventItem> events;
  final List<TaskItem> tasks;
  final List<StrategicGoal> goals;
  final ValueChanged<DateTime> onSelectDay;
  final void Function(DateTime day, TimeOfDay start, TimeOfDay? end)
      onCreateBlock;
  final ValueChanged<CalendarEventItem> onEditEvent;

  @override
  State<_TimeGrid> createState() => _TimeGridState();
}

class _TimeGridState extends State<_TimeGrid> {
  _Selection? _selection;

  double _snappedMinutes(double y) =>
      ((y / _hourHeight * (60 / _snapMinutes)).round() * _snapMinutes)
          .clamp(0.0, 1440.0)
          .toDouble();

  void _beginSelection(int dayIndex, double y) {
    final snapped = _snappedMinutes(y);
    final start = math.min(snapped, 1440 - _snapMinutes);
    var end = start + 60;
    if (end > 1440) end = 1440;
    setState(() => _selection = _Selection(dayIndex, start, end));
  }

  void _updateSelection(int dayIndex, double y) {
    final current = _selection;
    if (current == null || current.dayIndex != dayIndex) return;
    final snapped = _snappedMinutes(y);
    final start = math.min(current.startMin, snapped);
    var end = math.max(current.startMin + _snapMinutes, snapped);
    if (end - start < _snapMinutes) end = start + _snapMinutes;
    end = math.min(end, 1440.0);
    if (current.startMin == start && current.endMin == end) return;
    setState(() => _selection = _Selection(dayIndex, start, end));
  }

  void _finishSelection() {
    final selection = _selection;
    if (selection == null) return;
    setState(() => _selection = null);
    final day = widget.days[selection.dayIndex];
    widget.onCreateBlock(
      day,
      _timeFromMinutes(selection.startMin.round()),
      _timeFromMinutes(selection.endMin.round()),
    );
  }

  List<CalendarEventItem> _allDayEvents(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final nextDay = dayStart.add(const Duration(days: 1));
    return widget.events.where((e) {
      if (!e.isAllDay) return false;
      final start = e.startAt.toLocal();
      final end = e.endAt.toLocal().add(const Duration(minutes: 1));
      return start.isBefore(nextDay) && end.isAfter(dayStart);
    }).toList(growable: false);
  }

  int _dueTaskCount(DateTime day) => widget.tasks
      .where(
        (t) => t.dueAt != null && isSameCalendarDay(t.dueAt!.toLocal(), day),
      )
      .length;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final today = dateOnly(DateTime.now());
    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;
    final isSingleDay = widget.days.length == 1;

    return Container(
      decoration: BoxDecoration(
        color: surfaces.cardBackground,
        borderRadius:
            LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Day headers
          Row(
            children: [
              SizedBox(
                width: _timeGutterWidth,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    'GMT${now.timeZoneOffset.isNegative ? '-' : '+'}${now.timeZoneOffset.inHours.abs()}',
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 9.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              for (final day in widget.days) ...[
                Expanded(
                  child: InkWell(
                    onTap: isSingleDay ? null : () => widget.onSelectDay(day),
                    child: Container(
                      height: 54,
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: surfaces.subtleBorder),
                          bottom: BorderSide(color: surfaces.subtleBorder),
                        ),
                      ),
                      child: isSingleDay
                          ? Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        DateFormat('EEEE').format(day),
                                        style: LifeOsTokens.caption(
                                          color: isSameCalendarDay(day, today)
                                              ? surfaces.highlightCyan
                                              : surfaces.textMuted,
                                          size: 10.5,
                                        ),
                                      ),
                                      Text(
                                        DateFormat('MMMM d, y').format(day),
                                        style: theme.textTheme.titleSmall,
                                      ),
                                    ],
                                  ),
                                ),
                                if (_dueTaskCount(day) > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: surfaces.warning.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: LifeOsTokens.borderRadius(
                                        LifeOsTokens.radiusFull,
                                      ),
                                    ),
                                    child: Text(
                                      '${_dueTaskCount(day)} due',
                                      style: LifeOsTokens.caption(
                                        color: surfaces.warning,
                                        size: 10,
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  DateFormat('E').format(day).toUpperCase(),
                                  style: LifeOsTokens.sectionOverline(
                                    color: isSameCalendarDay(day, today)
                                        ? surfaces.highlightCyan
                                        : surfaces.textMuted,
                                    size: 9.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: isSameCalendarDay(day, today)
                                      ? BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: surfaces.highlightCyan,
                                        )
                                      : null,
                                  child: Text(
                                    '${day.day}',
                                    style: LifeOsTokens.numeric(
                                      color: isSameCalendarDay(day, today)
                                          ? LifeOsTokens.bgPrimary
                                          : theme.colorScheme.onSurface,
                                      size: 13.5,
                                      weight: isSameCalendarDay(day, today)
                                          ? LifeOsTokens.weightBold
                                          : LifeOsTokens.weightMedium,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          // All-day row
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: _timeGutterWidth,
                  child: Center(
                    child: Text(
                      'all-day',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 9.5,
                      ),
                    ),
                  ),
                ),
                for (final day in widget.days) ...[
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 36),
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: surfaces.subtleBorder),
                          bottom: BorderSide(color: surfaces.softBorder),
                        ),
                      ),
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 3,
                        children: [
                          for (final event in _allDayEvents(day))
                            _AllDayChip(
                              event: event,
                              color: _categoryColor(
                                event.category,
                                surfaces,
                              ),
                              onTap: () => widget.onEditEvent(event),
                            ),
                          InkWell(
                            borderRadius:
                                LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
                            onTap: () => widget.onCreateBlock(
                              day,
                              const TimeOfDay(hour: 9, minute: 0),
                              null,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Text(
                                '+',
                                style: LifeOsTokens.bodySmall(
                                  color: surfaces.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Scrollable hour grid
          Expanded(
            child: SingleChildScrollView(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _timeGutterWidth,
                    height: 24 * _hourHeight,
                    child: Stack(
                      children: [
                        for (int h = 0; h < 24; h++)
                          Positioned(
                            top: h * _hourHeight - 7,
                            right: 6,
                            child: Text(
                              '${h.toString().padLeft(2, '0')}:00',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                                size: 9.5,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (var dayIndex = 0;
                      dayIndex < widget.days.length;
                      dayIndex++) ...[
                    Expanded(
                      child: _DayHourColumn(
                        day: widget.days[dayIndex],
                        dayIndex: dayIndex,
                        events: widget.events,
                        isToday: isSameCalendarDay(
                          widget.days[dayIndex],
                          today,
                        ),
                        nowMinutes: nowMinutes.toDouble(),
                        selection: _selection?.dayIndex == dayIndex
                            ? _selection
                            : null,
                        onBeginSelection: _beginSelection,
                        onUpdateSelection: _updateSelection,
                        onFinishSelection: _finishSelection,
                        onCancelSelection: () =>
                            setState(() => _selection = null),
                        onEditEvent: widget.onEditEvent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({
    required this.event,
    required this.color,
    required this.onTap,
  });

  final CalendarEventItem event;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 160),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Text(
          event.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: LifeOsTokens.caption(color: color, size: 10),
        ),
      ),
    );
  }
}

class _DayHourColumn extends StatelessWidget {
  const _DayHourColumn({
    required this.day,
    required this.dayIndex,
    required this.events,
    required this.isToday,
    required this.nowMinutes,
    required this.selection,
    required this.onBeginSelection,
    required this.onUpdateSelection,
    required this.onFinishSelection,
    required this.onCancelSelection,
    required this.onEditEvent,
  });

  final DateTime day;
  final int dayIndex;
  final List<CalendarEventItem> events;
  final bool isToday;
  final double nowMinutes;
  final _Selection? selection;
  final void Function(int dayIndex, double y) onBeginSelection;
  final void Function(int dayIndex, double y) onUpdateSelection;
  final VoidCallback onFinishSelection;
  final VoidCallback onCancelSelection;
  final ValueChanged<CalendarEventItem> onEditEvent;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final blocks = _layoutDayEvents(events, day);

    return SizedBox(
      height: 24 * _hourHeight,
      child: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerDown: (e) => onBeginSelection(dayIndex, e.localPosition.dy),
              onPointerMove: (e) => onUpdateSelection(dayIndex, e.localPosition.dy),
              onPointerUp: (_) => onFinishSelection(),
              onPointerCancel: (_) => onCancelSelection(),
              child: CustomPaint(
                painter: _HourGridPainter(
                  lineColor: surfaces.subtleBorder,
                  halfLineColor: LifeOsTokens.borderSubtle,
                  selectionTop: selection?.startMin != null
                      ? selection!.startMin / 60 * _hourHeight
                      : null,
                  selectionBottom: selection?.endMin != null
                      ? selection!.endMin / 60 * _hourHeight
                      : null,
                  selectionColor: surfaces.highlightCyan,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          if (selection != null)
            Positioned(
              left: 4,
              right: 4,
              top: selection!.startMin / 60 * _hourHeight + 2,
              child: IgnorePointer(
                child: Text(
                  '${_formatMinutes(selection!.startMin.round())}–'
                  '${_formatMinutes(selection!.endMin.round())}',
                  style: LifeOsTokens.caption(
                    color: surfaces.highlightCyan,
                    size: 10,
                    weight: LifeOsTokens.weightSemibold,
                  ),
                ),
              ),
            ),
          for (final block in blocks)
            Positioned(
              left: block.column / block.columns * 100 + 1,
              right: (block.columns - 1 - block.column) /
                      block.columns *
                      100 +
                  1,
              top: block.startMin / 60 * _hourHeight + 1,
              height: math.max(
                (block.endMin - block.startMin) / 60 * _hourHeight - 2,
                22,
              ),
              child: _EventBlock(
                event: block.event,
                color: _categoryColor(block.event.category, surfaces),
                onTap: () => onEditEvent(block.event),
              ),
            ),
          if (isToday)
            Positioned(
              left: 0,
              right: 0,
              top: nowMinutes / 60 * _hourHeight - 1,
              child: IgnorePointer(
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: surfaces.error,
                      ),
                    ),
                    Expanded(
                      child: Container(height: 1.5, color: surfaces.error),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EventBlock extends StatelessWidget {
  const _EventBlock({
    required this.event,
    required this.color,
    required this.onTap,
  });

  final CalendarEventItem event;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final start = event.startAt.toLocal();
    final end = event.endAt.toLocal();
    final dense = event.endAt.difference(event.startAt).inMinutes <= 45;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(7, 4, 5, 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: dense ? 18 : double.infinity,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: LifeOsTokens.borderRadius(
                    LifeOsTokens.radiusFull,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      maxLines: dense ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTokens.label(
                        color: LifeOsTokens.textPrimary,
                        size: 11.5,
                        weight: LifeOsTokens.weightSemibold,
                      ),
                    ),
                    if (!dense) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${_formatTime(start)}–${_formatTime(end)}'
                        '${event.location != null ? ' · ${event.location}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LifeOsTokens.caption(
                          color: color.withValues(alpha: 0.95),
                          size: 10,
                        ),
                      ),
                    ],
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

class _HourGridPainter extends CustomPainter {
  const _HourGridPainter({
    required this.lineColor,
    required this.halfLineColor,
    this.selectionTop,
    this.selectionBottom,
    required this.selectionColor,
  });

  final Color lineColor;
  final Color halfLineColor;
  final double? selectionTop;
  final double? selectionBottom;
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (selectionTop != null && selectionBottom != null) {
      canvas.drawRect(
        Rect.fromLTRB(
          0,
          selectionTop!,
          size.width,
          selectionBottom!,
        ),
        Paint()..color = selectionColor.withValues(alpha: 0.14),
      );
    }
    final hourPaint = Paint()..color = lineColor;
    final halfPaint = Paint()..color = halfLineColor;
    for (int h = 0; h <= 24; h++) {
      final y = h * _hourHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), hourPaint);
      if (h < 24) {
        final halfY = y + _hourHeight / 2;
        canvas.drawLine(Offset(0, halfY), Offset(size.width, halfY), halfPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HourGridPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.halfLineColor != halfLineColor ||
      oldDelegate.selectionTop != selectionTop ||
      oldDelegate.selectionBottom != selectionBottom ||
      oldDelegate.selectionColor != selectionColor;
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.monthAnchor,
    required this.events,
    required this.tasks,
    required this.onSelectDay,
  });

  final DateTime monthAnchor;
  final List<CalendarEventItem> events;
  final List<TaskItem> tasks;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final firstDay = DateTime(monthAnchor.year, monthAnchor.month, 1);
    final daysInMonth = DateTime(
      monthAnchor.year,
      monthAnchor.month + 1,
      0,
    ).day;
    final leadingEmpty = firstDay.weekday - 1;
    final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;
    const headers = <String>['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

    return Container(
      decoration: BoxDecoration(
        color: surfaces.cardBackground,
        borderRadius:
            LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMd),
      child: Column(
        children: [
          Row(
            children: [
              for (final h in headers)
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: LifeOsTokens.spaceSm,
                      ),
                      child: Text(
                        h,
                        style: LifeOsTokens.sectionOverline(
                          color: surfaces.textMuted,
                          size: 10,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.05,
            ),
            itemCount: totalCells,
            itemBuilder: (context, index) {
              final dayNum = index - leadingEmpty + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const SizedBox.shrink();
              }
              final day = DateTime(
                monthAnchor.year,
                monthAnchor.month,
                dayNum,
              );
              final dayEvents = events
                  .where((e) => isSameCalendarDay(e.startAt.toLocal(), day))
                  .toList(growable: false);
              final hasTask = tasks.any(
                (t) =>
                    t.dueAt != null &&
                    isSameCalendarDay(t.dueAt!.toLocal(), day),
              );
              final isToday = isSameCalendarDay(day, DateTime.now());
              return InkWell(
                borderRadius:
                    LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                onTap: () => onSelectDay(day),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: isToday
                        ? surfaces.highlightCyan.withValues(alpha: 0.12)
                        : surfaces.cardElevated.withValues(alpha: 0.4),
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                    border: Border.all(
                      color: isToday
                          ? surfaces.highlightCyan.withValues(alpha: 0.6)
                          : surfaces.subtleBorder,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '$dayNum',
                            style: LifeOsTokens.numeric(
                              color: isToday
                                  ? surfaces.highlightCyan
                                  : theme.colorScheme.onSurface,
                              size: 12.5,
                              weight: isToday
                                  ? LifeOsTokens.weightBold
                                  : LifeOsTokens.weightMedium,
                            ),
                          ),
                          if (hasTask) ...[
                            const SizedBox(width: 4),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: surfaces.warning,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      for (final event in dayEvents.take(2))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: _categoryColor(
                                event.category,
                                surfaces,
                              ).withValues(alpha: 0.2),
                              borderRadius: LifeOsTokens.borderRadius(
                                LifeOsTokens.radiusXs,
                              ),
                            ),
                            child: Text(
                              event.isAllDay
                                  ? event.title
                                  : '${_formatTime(event.startAt.toLocal())} ${event.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTokens.caption(
                                color: _categoryColor(
                                  event.category,
                                  surfaces,
                                ),
                                size: 9.5,
                              ),
                            ),
                          ),
                        ),
                      if (dayEvents.length > 2)
                        Text(
                          '+${dayEvents.length - 2} more',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 9,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

Future<void> showCreateOrEditEventDialog(
  BuildContext context, {
  required List<StrategicGoal> goals,
  CalendarEventItem? existing,
  DateTime? initialDate,
  TimeOfDay? initialStart,
  TimeOfDay? initialEnd,
  String initialCategory = 'work',
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CalendarEventDialog(
      goals: goals,
      existing: existing,
      initialDate: initialDate,
      initialStart: initialStart,
      initialEnd: initialEnd,
      initialCategory: initialCategory,
    ),
  );
}

class _CalendarEventDialog extends ConsumerStatefulWidget {
  const _CalendarEventDialog({
    required this.goals,
    this.existing,
    this.initialDate,
    this.initialStart,
    this.initialEnd,
    this.initialCategory = 'work',
  });

  final List<StrategicGoal> goals;
  final CalendarEventItem? existing;
  final DateTime? initialDate;
  final TimeOfDay? initialStart;
  final TimeOfDay? initialEnd;
  final String initialCategory;

  @override
  ConsumerState<_CalendarEventDialog> createState() =>
      _CalendarEventDialogState();
}

class _CalendarEventDialogState extends ConsumerState<_CalendarEventDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _locationController;
  late DateTime _date;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late bool _isAllDay;
  late String _category;
  late String? _goalId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _descController = TextEditingController(text: e?.description ?? '');
    _locationController = TextEditingController(text: e?.location ?? '');
    final baseStart =
        e?.startAt.toLocal() ?? widget.initialDate ?? DateTime.now();
    _date = dateOnly(baseStart);
    _startTime = e != null
        ? TimeOfDay.fromDateTime(e.startAt.toLocal())
        : widget.initialStart ?? const TimeOfDay(hour: 9, minute: 0);
    _endTime = e != null
        ? TimeOfDay.fromDateTime(e.endAt.toLocal())
        : widget.initialEnd ??
            TimeOfDay(
              hour: (_startTime.hour + 1) % 24,
              minute: _startTime.minute,
            );
    _isAllDay = e?.isAllDay ?? false;
    _category = e?.category ?? widget.initialCategory;
    if (!_eventCategories.contains(_category)) {
      _category = 'general';
    }
    _goalId = e?.goalId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  int get _startMinutes => _startTime.hour * 60 + _startTime.minute;

  void _setDuration(int minutes) {
    final end = _startMinutes + minutes;
    setState(() {
      _error = null;
      _endTime = end >= 24 * 60
          ? const TimeOfDay(hour: 23, minute: 59)
          : _timeFromMinutes(end);
    });
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CustomDialog(
        title: 'Delete event?',
        subtitle: '“${existing.title}” will be removed from your calendar.',
        icon: LifeOsIcons.delete,
        actions: [
          SecondaryButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          PrimaryButton(
            color: LifeOsTokens.error,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
        child: const SizedBox.shrink(),
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(calendarRepositoryProvider).softDeleteEvent(
          id: existing.id,
          now: ref.read(clockProvider).nowUtc(),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = _categoryColor(_category, surfaces);

    return CustomDialog(
      title: existing == null ? 'New time block' : 'Edit event',
      subtitle: 'Schedule work blocks directly on your local calendar.',
      icon: LifeOsIcons.calendar,
      maxWidth: 480,
      actions: [
        if (existing != null)
          SecondaryButton(
            borderColor: surfaces.error.withValues(alpha: 0.45),
            foregroundColor: surfaces.error,
            icon: LifeOsIcons.delete,
            onPressed: _delete,
            child: const Text('Delete'),
          ),
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          icon: existing == null ? LifeOsIcons.add : LifeOsIcons.save,
          onPressed: () async {
            final title = _titleController.text.trim();
            if (title.isEmpty) {
              setState(() => _error = 'Title is required.');
              return;
            }
            final start = _isAllDay
                ? DateTime(_date.year, _date.month, _date.day)
                : DateTime(
                    _date.year,
                    _date.month,
                    _date.day,
                    _startTime.hour,
                    _startTime.minute,
                  );
            final end = _isAllDay
                ? DateTime(_date.year, _date.month, _date.day, 23, 59)
                : DateTime(
                    _date.year,
                    _date.month,
                    _date.day,
                    _endTime.hour,
                    _endTime.minute,
                  );
            if (!end.isAfter(start)) {
              setState(() => _error = 'End time must be after start time.');
              return;
            }
            final repo = ref.read(calendarRepositoryProvider);
            final now = ref.read(clockProvider).nowUtc();
            if (existing == null) {
              await repo.createEvent(
                id: ref.read(idGeneratorProvider).nextId(),
                title: title,
                description: _descController.text,
                goalId: _goalId,
                startAt: start,
                endAt: end,
                isAllDay: _isAllDay,
                category: _category,
                location: _locationController.text,
                now: now,
              );
            } else {
              await repo.updateEvent(
                id: existing.id,
                title: title,
                description: _descController.text,
                goalId: _goalId,
                taskId: existing.taskId,
                startAt: start,
                endAt: end,
                isAllDay: _isAllDay,
                category: _category,
                location: _locationController.text,
                now: now,
              );
            }
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(existing == null ? 'Create' : 'Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Wrap(
            spacing: 6,
            children: [
              for (final cat in _eventCategories)
                ChoiceChip(
                  label: Text(_categoryLabel(cat)),
                  selected: _category == cat,
                  selectedColor: _categoryColor(cat, surfaces)
                      .withValues(alpha: 0.24),
                  onSelected: (_) => setState(() => _category = cat),
                ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _locationController,
            decoration: const InputDecoration(labelText: 'Location (optional)'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _descController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMdSm),
          Row(
            children: [
              Icon(
                LifeOsIcons.calendar,
                size: 15,
                color: accent,
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: Text(
                  'Date: ${formatDateKey(_date)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              GhostButton(
                color: accent,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _date = dateOnly(picked));
                  }
                },
                child: const Text('Change'),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: const Text('All-day event'),
            value: _isAllDay,
            onChanged: (value) => setState(() => _isAllDay = value),
          ),
          if (!_isAllDay) ...[
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    icon: LifeOsIcons.pending,
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _startTime,
                      );
                      if (picked != null && mounted) {
                        setState(() => _startTime = picked);
                      }
                    },
                    child: Text('Start ${_startTime.format(context)}'),
                  ),
                ),
                const SizedBox(width: LifeOsTokens.spaceSm),
                Expanded(
                  child: SecondaryButton(
                    icon: LifeOsIcons.pending,
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _endTime,
                      );
                      if (picked != null && mounted) {
                        setState(() => _endTime = picked);
                      }
                    },
                    child: Text('End ${_endTime.format(context)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceSm),
            Wrap(
              spacing: 6,
              children: [
                for (final minutes in [30, 60, 90, 120])
                  ActionChip(
                    label: Text(minutes < 60
                        ? '${minutes}m'
                        : '${minutes ~/ 60}h${minutes % 60 == 0 ? '' : '30'}'),
                    onPressed: () => _setDuration(minutes),
                  ),
              ],
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(_error!, style: LifeOsTokens.bodySmall(color: surfaces.error)),
          ],
        ],
      ),
    );
  }
}

String _formatMinutes(int minutes) {
  final h = (minutes ~/ 60).clamp(0, 24);
  final m = minutes % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

String _formatTime(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}
