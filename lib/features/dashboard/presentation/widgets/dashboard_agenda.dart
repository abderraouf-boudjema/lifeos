import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../academic/domain/academic_models.dart';
import '../../../calendar/domain/calendar_event_item.dart';
import '../../../tasks/domain/task_item.dart';

enum AgendaEntryKind { event, task, study }

class AgendaEntry {
  const AgendaEntry({
    required this.kind,
    required this.title,
    required this.meta,
    required this.timeLabel,
    required this.sortKey,
    this.task,
    this.onTap,
  });

  final AgendaEntryKind kind;
  final String title;
  final String meta;
  final String timeLabel;
  final DateTime sortKey;
  final TaskItem? task;
  final VoidCallback? onTap;
}

/// Builds a chronological agenda list for today from real events, tasks, and
/// study sessions.
List<AgendaEntry> buildTodayAgenda({
  required List<CalendarEventItem> todayEvents,
  required List<TaskItem> priorityTasks,
  required List<StudySessionItem> todayStudySessions,
  required VoidCallback onOpenCalendar,
  required VoidCallback onOpenAcademic,
}) {
  final timeFmt = DateFormat('HH:mm');
  final entries = <AgendaEntry>[];

  for (final event in todayEvents) {
    final local = event.startAt.toLocal();
    entries.add(
      AgendaEntry(
        kind: AgendaEntryKind.event,
        title: event.title,
        meta: event.location != null && event.location!.isNotEmpty
            ? 'Event · ${event.location}'
            : 'Event',
        timeLabel: event.isAllDay ? 'All day' : timeFmt.format(local),
        sortKey: local,
        onTap: onOpenCalendar,
      ),
    );
  }

  for (final task in priorityTasks) {
    final local = task.dueAt?.toLocal() ?? DateTime(2100);
    entries.add(
      AgendaEntry(
        kind: AgendaEntryKind.task,
        title: task.title,
        meta: task.priority.label,
        timeLabel: task.dueAt != null ? timeFmt.format(local) : 'Today',
        sortKey: local,
        task: task,
      ),
    );
  }

  for (final session in todayStudySessions) {
    final local = session.startedAt.toLocal();
    entries.add(
      AgendaEntry(
        kind: AgendaEntryKind.study,
        title: session.topic.isEmpty
            ? session.subject
            : '${session.subject} — ${session.topic}',
        meta: 'Study · ${session.durationMinutes}m',
        timeLabel: timeFmt.format(local),
        sortKey: local,
        onTap: onOpenAcademic,
      ),
    );
  }

  entries.sort((a, b) => a.sortKey.compareTo(b.sortKey));
  return entries;
}

/// Clean flat hairline-separated vertical timeline (no nested cards).
class TodayAgendaTimeline extends StatelessWidget {
  const TodayAgendaTimeline({
    super.key,
    required this.entries,
    required this.onCompleteTask,
  });

  final List<AgendaEntry> entries;
  final ValueChanged<TaskItem> onCompleteTask;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
        child: Text(
          'No scheduled items for today.',
          style: LifeOsTokens.caption(color: surfaces.textMuted, size: 12.5),
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < entries.length; i++) ...[
          if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
          _TimelineRow(
            entry: entries[i],
            onCompleteTask: onCompleteTask,
          ),
        ],
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.entry,
    required this.onCompleteTask,
  });

  final AgendaEntry entry;
  final ValueChanged<TaskItem> onCompleteTask;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    final Color dotColor = switch (entry.kind) {
      AgendaEntryKind.event => surfaces.accentPrimary,
      AgendaEntryKind.task => surfaces.warning,
      AgendaEntryKind.study => surfaces.highlightCyan,
    };

    return InkWell(
      onTap: entry.task != null
          ? () => onCompleteTask(entry.task!)
          : entry.onTap,
      hoverColor: Colors.white.withValues(alpha: 0.02),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 2,
          vertical: 10,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Text(
                entry.timeLabel,
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 11.5,
                ),
              ),
            ),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              entry.meta,
              style: LifeOsTokens.caption(
                color: surfaces.textMuted,
                size: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
