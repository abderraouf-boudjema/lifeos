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

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  _CalendarViewMode _viewMode = _CalendarViewMode.month;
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
      _CalendarViewMode.week =>
        'Week of ${DateFormat('MMM d').format(_selectedDate)}',
      _CalendarViewMode.month =>
        DateFormat('MMMM y').format(_selectedDate),
    };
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
                  'Scheduled events integrated with due operational tasks.',
              accentColor: surfaces.highlightCyan,
              actions: PrimaryButton(
                onPressed: () => showCreateOrEditEventDialog(
                  context,
                  goals: goals,
                  initialDate: _selectedDate,
                ),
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
                  ),
                _CalendarViewMode.week => _WeekSchedule(
                    anchor: _selectedDate,
                    events: events,
                    tasks: tasks,
                    onSelectDay: (d) => setState(() {
                      _selectedDate = d;
                      _viewMode = _CalendarViewMode.day;
                    }),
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

class _DaySchedule extends ConsumerWidget {
  const _DaySchedule({
    required this.date,
    required this.events,
    required this.tasks,
    required this.goals,
  });

  final DateTime date;
  final List<CalendarEventItem> events;
  final List<TaskItem> tasks;
  final List<StrategicGoal> goals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final dayEvents = events
        .where((e) => isSameCalendarDay(e.startAt.toLocal(), date))
        .toList(growable: false);
    final dayTasks = tasks
        .where(
          (t) => t.dueAt != null && isSameCalendarDay(t.dueAt!.toLocal(), date),
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardCard(
          title: 'Events',
          subtitle: '${dayEvents.length} scheduled',
          icon: LifeOsIcons.calendar,
          iconColor: surfaces.accentPrimary,
          child: dayEvents.isEmpty
              ? Text(
                  'No events scheduled for ${formatDateKey(date)}.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                )
              : Column(
                  children: [
                    for (int i = 0; i < dayEvents.length; i++) ...[
                      if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                      Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: LifeOsTokens.spaceMdSm,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: surfaces.cardElevated.withValues(alpha: 0.6),
                          borderRadius:
                              LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                          border: Border.all(
                            color: surfaces.subtleBorder,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 32,
                              decoration: BoxDecoration(
                                color: surfaces.accentPrimary,
                                borderRadius: LifeOsTokens.borderRadius(
                                  LifeOsTokens.radiusFull,
                                ),
                              ),
                            ),
                            const SizedBox(width: LifeOsTokens.spaceMdSm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dayEvents[i].title,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    dayEvents[i].isAllDay
                                        ? 'All day${dayEvents[i].location != null ? ' · ${dayEvents[i].location}' : ''}'
                                        : '${_formatTime(dayEvents[i].startAt.toLocal())}–'
                                              '${_formatTime(dayEvents[i].endAt.toLocal())}'
                                              '${dayEvents[i].location != null ? ' · ${dayEvents[i].location}' : ''}',
                                    style: LifeOsTokens.caption(
                                      color: surfaces.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Event actions',
                              icon: Icon(
                                LifeOsIcons.more,
                                size: 16,
                                color: surfaces.textMuted,
                              ),
                              onSelected: (action) async {
                                if (action == 'edit') {
                                  await showCreateOrEditEventDialog(
                                    context,
                                    goals: goals,
                                    existing: dayEvents[i],
                                  );
                                } else if (action == 'delete') {
                                  await ref
                                      .read(calendarRepositoryProvider)
                                      .softDeleteEvent(
                                        id: dayEvents[i].id,
                                        now: ref.read(clockProvider).nowUtc(),
                                      );
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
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
                        isCompleted: dayTasks[i].status == TaskStatus.completed,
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

class _WeekSchedule extends StatelessWidget {
  const _WeekSchedule({
    required this.anchor,
    required this.events,
    required this.tasks,
    required this.onSelectDay,
  });

  final DateTime anchor;
  final List<CalendarEventItem> events;
  final List<TaskItem> tasks;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final start = anchor.subtract(Duration(days: anchor.weekday - 1));
    final days = List<DateTime>.generate(
      7,
      (i) => start.add(Duration(days: i)),
      growable: false,
    );
    final today = dateOnly(DateTime.now());

    return Column(
      children: [
        for (int i = 0; i < days.length; i++) ...[
          if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
          Builder(
            builder: (context) {
              final day = days[i];
              final isToday = isSameCalendarDay(day, today);
              final eCount = events
                  .where((e) => isSameCalendarDay(e.startAt.toLocal(), day))
                  .length;
              final tCount = tasks
                  .where(
                    (t) =>
                        t.dueAt != null &&
                        isSameCalendarDay(t.dueAt!.toLocal(), day),
                  )
                  .length;
              return ElevatedCard(
                onTap: () => onSelectDay(day),
                borderColor: isToday
                    ? surfaces.accentPrimary.withValues(alpha: 0.45)
                    : surfaces.subtleBorder,
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: LifeOsTokens.spaceMd,
                  vertical: LifeOsTokens.spaceMdSm,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: isToday
                            ? surfaces.accentPrimary.withValues(alpha: 0.14)
                            : surfaces.cardElevated,
                        borderRadius:
                            LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                      ),
                      child: Column(
                        children: [
                          Text(
                            DateFormat('E').format(day),
                            style: LifeOsTokens.caption(
                              color: isToday
                                  ? surfaces.accentPrimary
                                  : surfaces.textMuted,
                              size: 10,
                            ),
                          ),
                          Text(
                            '${day.day}',
                            style: LifeOsTokens.numeric(
                              color: isToday
                                  ? surfaces.accentPrimary
                                  : Theme.of(context).colorScheme.onSurface,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: LifeOsTokens.spaceMd),
                    Expanded(
                      child: Text(
                        '$eCount ${eCount == 1 ? 'event' : 'events'} · '
                        '$tCount ${tCount == 1 ? 'task' : 'tasks'} due',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: (eCount + tCount) == 0
                                  ? surfaces.textMuted
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                      ),
                    ),
                    Icon(
                      LifeOsIcons.chevronRight,
                      size: 16,
                      color: surfaces.textMuted,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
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

    return ElevatedCard(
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
              childAspectRatio: 1.15,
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
              final hasEvent = events.any(
                (e) => isSameCalendarDay(e.startAt.toLocal(), day),
              );
              final hasTask = tasks.any(
                (t) =>
                    t.dueAt != null &&
                    isSameCalendarDay(t.dueAt!.toLocal(), day),
              );
              final isToday = isSameCalendarDay(day, DateTime.now());
              return InkWell(
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                onTap: () => onSelectDay(day),
                child: Container(
                  decoration: BoxDecoration(
                    color: isToday
                        ? surfaces.accentPrimary.withValues(alpha: 0.14)
                        : surfaces.cardElevated.withValues(alpha: 0.4),
                    borderRadius:
                        LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
                    border: Border.all(
                      color: isToday
                          ? surfaces.accentPrimary.withValues(alpha: 0.6)
                          : surfaces.subtleBorder,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: LifeOsTokens.numeric(
                          color: isToday
                              ? surfaces.accentPrimary
                              : theme.colorScheme.onSurface,
                          size: 13.5,
                          weight: isToday
                              ? LifeOsTokens.weightBold
                              : LifeOsTokens.weightMedium,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (hasEvent)
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsetsDirectional.symmetric(
                                horizontal: 1.5,
                              ),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: surfaces.accentPrimary,
                              ),
                            ),
                          if (hasTask)
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsetsDirectional.symmetric(
                                horizontal: 1.5,
                              ),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: surfaces.warning,
                              ),
                            ),
                        ],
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
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CalendarEventDialog(
      goals: goals,
      existing: existing,
      initialDate: initialDate,
    ),
  );
}

class _CalendarEventDialog extends ConsumerStatefulWidget {
  const _CalendarEventDialog({
    required this.goals,
    this.existing,
    this.initialDate,
  });

  final List<StrategicGoal> goals;
  final CalendarEventItem? existing;
  final DateTime? initialDate;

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
        : const TimeOfDay(hour: 9, minute: 0);
    _endTime = e != null
        ? TimeOfDay.fromDateTime(e.endAt.toLocal())
        : const TimeOfDay(hour: 10, minute: 0);
    _isAllDay = e?.isAllDay ?? false;
    _goalId = e?.goalId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: existing == null ? 'New event' : 'Edit event',
      subtitle: 'Schedule time blocks directly on your local calendar.',
      icon: LifeOsIcons.calendar,
      maxWidth: 480,
      actions: [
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
                category: existing.category,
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
              Icon(LifeOsIcons.calendar, size: 15, color: surfaces.textMuted),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: Text(
                  'Date: ${formatDateKey(_date)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              GhostButton(
                color: surfaces.accentPrimary,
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
          if (!_isAllDay)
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
          if (_error != null) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(_error!, style: LifeOsTokens.bodySmall(color: surfaces.error)),
          ],
        ],
      ),
    );
  }
}

String _formatTime(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}
