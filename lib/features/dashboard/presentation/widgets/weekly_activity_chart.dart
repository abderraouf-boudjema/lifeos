import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';

/// Data point for one day inside the 7-day activity overview chart.
class DailyActivityPoint {
  const DailyActivityPoint({
    required this.date,
    required this.tasksCompleted,
    required this.studyMinutes,
  });

  final DateTime date;
  final int tasksCompleted;
  final int studyMinutes;
}

/// Minimal Linear-grade 7-day bar chart with faint baseline gridlines, clear
/// axis labels even at zero data, and zero fabricated bars.
class WeeklyActivityChart extends StatefulWidget {
  const WeeklyActivityChart({
    super.key,
    required this.points,
  });

  final List<DailyActivityPoint> points;

  @override
  State<WeeklyActivityChart> createState() => _WeeklyActivityChartState();
}

class _WeeklyActivityChartState extends State<WeeklyActivityChart> {
  int? _selectedIndex;
  bool _showStudy = false;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final totalTasks =
        widget.points.fold<int>(0, (sum, p) => sum + p.tasksCompleted);
    final totalStudyMin =
        widget.points.fold<int>(0, (sum, p) => sum + p.studyMinutes);
    final maxVal = widget.points.fold<int>(
      1,
      (m, p) => math.max(m, _showStudy ? p.studyMinutes : p.tasksCompleted),
    );
    final hasAnyData = _showStudy ? totalStudyMin > 0 : totalTasks > 0;
    final activeAccent =
        _showStudy ? surfaces.highlightCyan : surfaces.accentPrimary;

    final activePoint = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < widget.points.length)
        ? widget.points[_selectedIndex!]
        : null;

    return DashboardCard(
      title: 'Activity overview',
      subtitle: activePoint != null
          ? '${DateFormat('EEE, MMM d').format(activePoint.date)} · '
              '${activePoint.tasksCompleted} tasks · ${activePoint.studyMinutes}m study'
          : (_showStudy
              ? '$totalStudyMin min studied · last 7 days'
              : '$totalTasks ${totalTasks == 1 ? 'task' : 'tasks'} completed · last 7 days'),
      action: _MetricToggle(
        showStudy: _showStudy,
        onChanged: (value) => setState(() {
          _showStudy = value;
          _selectedIndex = null;
        }),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 152,
            child: Stack(
              children: [
                // Minimal horizontal guide lines
                Positioned.fill(
                  bottom: 24,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (int g = 0; g < 3; g++)
                        Container(
                          height: 1,
                          color: surfaces.subtleBorder,
                        ),
                    ],
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 0; i < widget.points.length; i++)
                      Expanded(
                        child: _ChartBarColumn(
                          point: widget.points[i],
                          value: _showStudy
                              ? widget.points[i].studyMinutes
                              : widget.points[i].tasksCompleted,
                          maxValue: maxVal,
                          accent: activeAccent,
                          isSelected: _selectedIndex == i,
                          isToday: i == widget.points.length - 1,
                          unit: _showStudy ? 'm' : '',
                          onTap: () => setState(() {
                            _selectedIndex = _selectedIndex == i ? null : i;
                          }),
                          onHover: (hovering) {
                            if (hovering && _selectedIndex != i) {
                              setState(() => _selectedIndex = i);
                            }
                          },
                        ),
                      ),
                  ],
                ),
                if (!hasAnyData)
                  Positioned.fill(
                    bottom: 26,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: surfaces.cardBackground,
                            borderRadius: LifeOsTokens.borderRadius(
                              LifeOsTokens.radiusSm,
                            ),
                          ),
                          child: Text(
                            _showStudy
                                ? 'No study sessions logged this week'
                                : 'No completed tasks yet this week',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 11.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricToggle extends StatelessWidget {
  const _MetricToggle({
    required this.showStudy,
    required this.onChanged,
  });

  final bool showStudy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: surfaces.canvasBackground,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        border: Border.all(color: surfaces.subtleBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleSegment(
            label: 'Tasks',
            selected: !showStudy,
            onTap: () => onChanged(false),
          ),
          _ToggleSegment(
            label: 'Study',
            selected: showStudy,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _ToggleSegment extends StatelessWidget {
  const _ToggleSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: LifeOsTokens.animFast,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 9,
          vertical: 3.5,
        ),
        decoration: BoxDecoration(
          color: selected
              ? (isDark
                  ? const Color(0x16FFFFFF)
                  : surfaces.cardBackground)
              : Colors.transparent,
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
        ),
        child: Text(
          label,
          style: LifeOsTokens.caption(
            color: selected
                ? Theme.of(context).colorScheme.onSurface
                : surfaces.textMuted,
            weight: selected
                ? LifeOsTokens.weightMedium
                : LifeOsTokens.weightRegular,
            size: 11.5,
          ),
        ),
      ),
    );
  }
}

class _ChartBarColumn extends StatelessWidget {
  const _ChartBarColumn({
    required this.point,
    required this.value,
    required this.maxValue,
    required this.accent,
    required this.isSelected,
    required this.isToday,
    required this.unit,
    required this.onTap,
    required this.onHover,
  });

  final DailyActivityPoint point;
  final int value;
  final int maxValue;
  final Color accent;
  final bool isSelected;
  final bool isToday;
  final String unit;
  final VoidCallback onTap;
  final ValueChanged<bool> onHover;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final fraction = maxValue > 0 ? (value / maxValue).clamp(0.0, 1.0) : 0.0;
    final dayLabel = DateFormat('E').format(point.date);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(true),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: value == 0
                      ? Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(maxWidth: 28),
                          height: 2,
                          decoration: BoxDecoration(
                            color: isToday
                                ? accent.withValues(alpha: 0.45)
                                : surfaces.softBorder,
                            borderRadius: LifeOsTokens.borderRadius(2),
                          ),
                        )
                      : TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: fraction),
                          duration: LifeOsTokens.animChart,
                          curve: LifeOsTokens.curveStandard,
                          builder: (context, animated, _) {
                            return FractionallySizedBox(
                              heightFactor: math.max(0.08, animated),
                              alignment: Alignment.bottomCenter,
                              child: Tooltip(
                                message: '$value$unit',
                                child: Container(
                                  width: double.infinity,
                                  constraints:
                                      const BoxConstraints(maxWidth: 28),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(
                                      alpha:
                                          isSelected || isToday ? 0.95 : 0.45,
                                    ),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                dayLabel,
                style: LifeOsTokens.caption(
                  color: isToday
                      ? Theme.of(context).colorScheme.onSurface
                      : surfaces.textMuted,
                  weight: isToday
                      ? LifeOsTokens.weightMedium
                      : LifeOsTokens.weightRegular,
                  size: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
