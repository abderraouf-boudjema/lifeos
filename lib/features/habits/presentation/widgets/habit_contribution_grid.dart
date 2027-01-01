import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_key.dart';

/// GitHub-style 53-week contribution grid for a single habit.
///
/// Columns represent weeks (oldest on the left, current week on the right) and
/// rows represent Sunday through Saturday. Tapping any past/today square
/// toggles completion for that date.
class HabitContributionGrid extends StatelessWidget {
  const HabitContributionGrid({
    super.key,
    required this.today,
    required this.completedDateKeys,
    required this.onToggleDay,
    this.weeks = 53,
  });

  final DateTime today;
  final Set<String> completedDateKeys;
  final ValueChanged<DateTime> onToggleDay;
  final int weeks;

  static const double _cellSize = 12;
  static const double _cellGap = 3;
  static const double _colWidth = _cellSize + _cellGap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final normalizedToday = dateOnly(today);

    // Align grid so Sunday is row 0 (weekday % 7: Sun=0, Mon=1..Sat=6).
    final currentWeekSunday = normalizedToday.subtract(
      Duration(days: normalizedToday.weekday % 7),
    );
    final startSunday = currentWeekSunday.subtract(
      Duration(days: (weeks - 1) * 7),
    );

    final gridStartKey = formatDateKey(startSunday);
    final todayKey = formatDateKey(normalizedToday);
    var totalInGrid = 0;
    for (final key in completedDateKeys) {
      if (key.compareTo(gridStartKey) >= 0 && key.compareTo(todayKey) <= 0) {
        totalInGrid++;
      }
    }

    // Build month header labels positioned at the first week column where each
    // month appears (skipping if too close to the previous label).
    final monthLabels = <int, String>{};
    int lastLabeledCol = -3;
    int? lastMonth;
    for (var w = 0; w < weeks; w++) {
      final weekDate = startSunday.add(Duration(days: w * 7));
      // Use the first day of the week (or 1st of month if it falls in this week).
      DateTime labelDate = weekDate;
      for (var d = 0; d < 7; d++) {
        final candidate = weekDate.add(Duration(days: d));
        if (candidate.day == 1) {
          labelDate = candidate;
          break;
        }
      }
      if (labelDate.month != lastMonth) {
        lastMonth = labelDate.month;
        if (w - lastLabeledCol >= 3) {
          monthLabels[w] = DateFormat('MMM').format(labelDate);
          lastLabeledCol = w;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Fixed weekday axis labels (Mon, Wed, Fri like GitHub).
            Padding(
              padding: const EdgeInsets.only(top: 18, right: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var row = 0; row < 7; row++)
                    SizedBox(
                      height: _colWidth,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          row == 1
                              ? 'Mon'
                              : row == 3
                                  ? 'Wed'
                                  : row == 5
                                      ? 'Fri'
                                      : '',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: 9.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Scrollable 53-week grid, anchored to the right (most recent week).
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Month header row
                    SizedBox(
                      height: 16,
                      width: weeks * _colWidth,
                      child: Stack(
                        children: [
                          for (final entry in monthLabels.entries)
                            Positioned(
                              left: entry.key * _colWidth,
                              top: 0,
                              child: Text(
                                entry.value,
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                  size: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    // 7xN square matrix
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var w = 0; w < weeks; w++)
                          Padding(
                            padding: EdgeInsets.only(
                              right: w == weeks - 1 ? 0 : _cellGap,
                            ),
                            child: Column(
                              children: [
                                for (var d = 0; d < 7; d++) ...[
                                  _ContributionSquare(
                                    day: startSunday.add(
                                      Duration(days: w * 7 + d),
                                    ),
                                    today: normalizedToday,
                                    completedDateKeys: completedDateKeys,
                                    onToggleDay: onToggleDay,
                                    size: _cellSize,
                                  ),
                                  if (d < 6) const SizedBox(height: _cellGap),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$totalInGrid ${totalInGrid == 1 ? 'completion' : 'completions'} in the last year',
              style: LifeOsTokens.caption(color: surfaces.textMuted),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Less',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 10,
                  ),
                ),
                const SizedBox(width: 4),
                _LegendSquare(
                  color: surfaces.cardElevated.withValues(alpha: 0.7),
                  borderColor: surfaces.subtleBorder,
                ),
                const SizedBox(width: 3),
                _LegendSquare(
                  color: surfaces.success.withValues(alpha: 0.45),
                  borderColor: surfaces.success.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 3),
                _LegendSquare(
                  color: surfaces.success,
                  borderColor: surfaces.success,
                ),
                const SizedBox(width: 4),
                Text(
                  'More',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ContributionSquare extends StatelessWidget {
  const _ContributionSquare({
    required this.day,
    required this.today,
    required this.completedDateKeys,
    required this.onToggleDay,
    required this.size,
  });

  final DateTime day;
  final DateTime today;
  final Set<String> completedDateKeys;
  final ValueChanged<DateTime> onToggleDay;
  final double size;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final key = formatDateKey(day);
    final isFuture = day.isAfter(today);
    final isToday = key == formatDateKey(today);
    final completed = !isFuture && completedDateKeys.contains(key);

    if (isFuture) {
      return SizedBox(width: size, height: size);
    }

    final formattedDate = DateFormat('MMM d, yyyy').format(day);
    final statusLabel = completed ? 'Completed' : 'Not completed';

    return Tooltip(
      message: '$formattedDate · $statusLabel',
      waitDuration: const Duration(milliseconds: 250),
      child: InkWell(
        onTap: () => onToggleDay(day),
        borderRadius: BorderRadius.circular(2.5),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: completed
                ? surfaces.success
                : surfaces.cardElevated.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(2.5),
            border: Border.all(
              color: isToday
                  ? surfaces.accentPrimary
                  : (completed
                      ? surfaces.success.withValues(alpha: 0.85)
                      : surfaces.subtleBorder),
              width: isToday ? 1.2 : 0.7,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendSquare extends StatelessWidget {
  const _LegendSquare({
    required this.color,
    required this.borderColor,
  });

  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: borderColor, width: 0.7),
      ),
    );
  }
}
