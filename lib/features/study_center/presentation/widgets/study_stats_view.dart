import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/study_center_providers.dart';
import '../../domain/study_models.dart';
import '../../domain/study_timer_math.dart';

/// Production Study Center statistics calculated strictly from stored sessions.
class StudyStatsView extends ConsumerStatefulWidget {
  const StudyStatsView({super.key});

  @override
  ConsumerState<StudyStatsView> createState() => _StudyStatsViewState();
}

class _StudyStatsViewState extends ConsumerState<StudyStatsView> {
  int? _selectedDayIndex;

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(studyStatsProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 560;
        final isWide = constraints.maxWidth >= 840;
        final hPad = isCompact ? LifeOsTokens.spaceMd : LifeOsTokens.spaceLg;

        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            hPad,
            LifeOsTokens.spaceMd,
            hPad,
            LifeOsTokens.spaceXl,
          ),
          children: [
            // Full KPI metric grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: isCompact ? 2 : (isWide ? 3 : 2),
              mainAxisSpacing: LifeOsTokens.spaceSm,
              crossAxisSpacing: LifeOsTokens.spaceSm,
              childAspectRatio: isCompact ? 1.55 : 2.15,
              children: [
                StatisticCard(
                  label: 'Daily (Today)',
                  value: StudyTimerMath.formatCompact(stats.todaySeconds),
                  subtitle: 'Active study time',
                  icon: LifeOsIcons.timer,
                  iconColor: LifeOsTokens.highlightCyan,
                ),
                StatisticCard(
                  label: 'Weekly (7 days)',
                  value: StudyTimerMath.formatCompact(stats.weekSeconds),
                  subtitle: 'Rolling week total',
                  icon: LifeOsIcons.calendar,
                  iconColor: LifeOsTokens.primary,
                ),
                StatisticCard(
                  label: 'Monthly',
                  value: StudyTimerMath.formatCompact(stats.monthSeconds),
                  subtitle: DateFormat('MMMM y').format(DateTime.now()),
                  icon: LifeOsIcons.lineChart,
                  iconColor: LifeOsTokens.secondary,
                ),
                StatisticCard(
                  label: 'Total Accumulated',
                  value: StudyTimerMath.formatCompact(stats.totalSeconds),
                  subtitle: 'All-time logged focus',
                  icon: LifeOsIcons.hourglass,
                  iconColor: LifeOsTokens.highlightCyan,
                ),
                StatisticCard(
                  label: 'Average Session',
                  value:
                      StudyTimerMath.formatCompact(stats.averageSessionSeconds),
                  subtitle: 'Across completed logs',
                  icon: LifeOsIcons.activity,
                  iconColor: LifeOsTokens.success,
                ),
                StatisticCard(
                  label: 'Completed Sessions',
                  value: '${stats.completedSessionsCount}',
                  subtitle: 'Verified records',
                  icon: LifeOsIcons.completed,
                  iconColor: LifeOsTokens.primary,
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),

            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: _FourteenDayChartCard(
                      buckets: stats.last14Days,
                      selectedIndex: _selectedDayIndex,
                      onSelect: (i) => setState(
                        () => _selectedDayIndex = _selectedDayIndex == i ? null : i,
                      ),
                    ),
                  ),
                  const SizedBox(width: LifeOsTokens.spaceMd),
                  Expanded(
                    flex: 5,
                    child: _SubjectDistributionCard(
                      distribution: stats.subjectDistribution,
                      totalSeconds: stats.totalSeconds,
                    ),
                  ),
                ],
              )
            else ...[
              _FourteenDayChartCard(
                buckets: stats.last14Days,
                selectedIndex: _selectedDayIndex,
                onSelect: (i) => setState(
                  () => _selectedDayIndex = _selectedDayIndex == i ? null : i,
                ),
              ),
              const SizedBox(height: LifeOsTokens.spaceMd),
              _SubjectDistributionCard(
                distribution: stats.subjectDistribution,
                totalSeconds: stats.totalSeconds,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _FourteenDayChartCard extends StatelessWidget {
  const _FourteenDayChartCard({
    required this.buckets,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<StudyDailyBucket> buckets;
  final int? selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final maxSec = buckets.fold<int>(
      0,
      (prev, b) => math.max(prev, b.studySeconds),
    );
    final selected = selectedIndex != null &&
            selectedIndex! >= 0 &&
            selectedIndex! < buckets.length
        ? buckets[selectedIndex!]
        : null;

    return DashboardCard(
      title: '14-Day Study Activity',
      subtitle: selected != null
          ? '${DateFormat('EEE, MMM d').format(selected.date)} · ${StudyTimerMath.formatCompact(selected.studySeconds)} (${selected.sessionCount} ${selected.sessionCount == 1 ? 'session' : 'sessions'})'
          : (maxSec == 0
              ? 'No completed sessions in the last 14 days'
              : 'Tap any bar to inspect exact day totals'),
      icon: LifeOsIcons.barChart,
      iconColor: LifeOsTokens.highlightCyan,
      child: SizedBox(
        height: 200,
        child: maxSec == 0
            ? const EmptyState(
                icon: LifeOsIcons.barChart,
                title: 'Awaiting your first session',
                subtitle:
                    'Statistics update live from your completed Study Journal records.',
              )
            : Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Stack(
                          children: [
                            // Subtle horizontal reference gridlines
                            for (final frac in [0.0, 0.5, 1.0])
                              Positioned(
                                top: frac * (constraints.maxHeight - 8),
                                left: 0,
                                right: 0,
                                child: Divider(
                                  height: 1,
                                  color: surfaces.subtleBorder,
                                ),
                              ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (int i = 0; i < buckets.length; i++)
                                  Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => onSelect(i),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: AnimatedFractionallySizedBox(
                                            duration: LifeOsTokens.animChart,
                                            curve: LifeOsTokens.curveStandard,
                                            heightFactor:
                                                buckets[i].studySeconds == 0
                                                    ? 0.04
                                                    : (buckets[i].studySeconds /
                                                            maxSec)
                                                        .clamp(0.08, 1.0),
                                            widthFactor: 0.78,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    LifeOsTokens.borderRadius(
                                                  4,
                                                ),
                                                color: buckets[i].studySeconds ==
                                                        0
                                                    ? surfaces.subtleBorder
                                                    : null,
                                                gradient: buckets[i]
                                                            .studySeconds ==
                                                        0
                                                    ? null
                                                    : LinearGradient(
                                                        begin: Alignment
                                                            .bottomCenter,
                                                        end:
                                                            Alignment.topCenter,
                                                        colors: selectedIndex ==
                                                                i
                                                            ? [
                                                                LifeOsTokens
                                                                    .secondary,
                                                                LifeOsTokens
                                                                    .highlightCyan,
                                                              ]
                                                            : [
                                                                LifeOsTokens
                                                                    .primary,
                                                                LifeOsTokens
                                                                    .highlightCyan
                                                                    .withValues(
                                                                  alpha: 0.85,
                                                                ),
                                                              ],
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (int i = 0; i < buckets.length; i++)
                        Expanded(
                          child: Center(
                            child: Text(
                              i == 0 || i == buckets.length - 1 || i % 3 == 0
                                  ? '${buckets[i].date.day}'
                                  : '',
                              style: LifeOsTokens.caption(
                                color: selectedIndex == i
                                    ? Theme.of(context).colorScheme.onSurface
                                    : surfaces.textMuted,
                                size: 10,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _SubjectDistributionCard extends StatelessWidget {
  const _SubjectDistributionCard({
    required this.distribution,
    required this.totalSeconds,
  });

  final List<StudySubjectBreakdown> distribution;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return DashboardCard(
      title: 'Subject Distribution',
      subtitle: totalSeconds > 0
          ? 'Share of ${StudyTimerMath.formatCompact(totalSeconds)} total'
          : 'No data recorded yet',
      icon: LifeOsIcons.pieChart,
      iconColor: LifeOsTokens.secondary,
      child: distribution.isEmpty
          ? const EmptyState(
              icon: LifeOsIcons.pieChart,
              title: 'No subject breakdown yet',
              subtitle:
                  'Complete study sessions to see time allocated across subjects.',
            )
          : Column(
              children: [
                SizedBox(
                  height: 152,
                  width: 152,
                  child: CustomPaint(
                    painter: _DonutDistributionPainter(
                      distribution: distribution,
                      trackColor: surfaces.subtleBorder,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            StudyTimerMath.formatCompact(totalSeconds),
                            style: LifeOsTokens.numeric(
                              color: Theme.of(context).colorScheme.onSurface,
                              size: 18,
                            ),
                          ),
                          Text(
                            'Total',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: LifeOsTokens.spaceMd),
                for (int i = 0; i < distribution.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Builder(
                    builder: (context) {
                      final row = distribution[i];
                      final color = parseHexColor(row.colorHex);
                      final pct = (row.share * 100).round();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  row.subjectName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              Text(
                                '${StudyTimerMath.formatCompact(row.studySeconds)} · $pct%',
                                style: LifeOsTokens.caption(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  weight: LifeOsTokens.weightMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ProgressBar(
                            value: row.share,
                            color: color,
                            height: 3.5,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
    );
  }
}

class _DonutDistributionPainter extends CustomPainter {
  const _DonutDistributionPainter({
    required this.distribution,
    required this.trackColor,
  });

  final List<StudySubjectBreakdown> distribution;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 14.0;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    var start = -math.pi / 2;
    const gap = 0.04;
    for (final item in distribution) {
      if (item.share <= 0) continue;
      final sweep = math.max(0.02, 2 * math.pi * item.share - gap);
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = parseHexColor(item.colorHex)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
      start += 2 * math.pi * item.share;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutDistributionPainter oldDelegate) {
    return oldDelegate.distribution != distribution;
  }
}
