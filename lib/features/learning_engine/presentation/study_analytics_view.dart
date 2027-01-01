import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../academic/data/academic_repository.dart';
import '../../study_center/data/study_center_providers.dart';
import '../data/learning_engine.dart';

/// Comprehensive Study Analytics & real Weekly Learning Report.
/// Uses strictly persisted application data; never invents data or uses
/// guilt-inducing streak mechanics.
class StudyAnalyticsView extends ConsumerWidget {
  const StudyAnalyticsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final now = ref.watch(clockProvider).nowUtc();
    final weekAgo = now.subtract(const Duration(days: 7));

    final sessions = ref.watch(studySessionsStreamProvider).value ?? const [];
    final topics = ref.watch(studyTopicsStreamProvider).value ?? const [];
    final resources =
        ref.watch(academicResourcesProvider).value ?? const [];
    final achievements =
        ref.watch(userAchievementsStreamProvider).value ?? const [];

    final completedSessions = sessions
        .where((s) => s.status.name == 'completed')
        .toList();
    final weeklySessions = completedSessions
        .where((s) => s.startedAt.isAfter(weekAgo))
        .toList();

    final weeklyMinutes = weeklySessions.fold<int>(
      0,
      (sum, s) => sum + (s.actualStudySeconds ~/ 60),
    );
    final totalMinutes = completedSessions.fold<int>(
      0,
      (sum, s) => sum + (s.actualStudySeconds ~/ 60),
    );
    final avgSessionMin = completedSessions.isEmpty
        ? 0
        : (totalMinutes / completedSessions.length).round();

    final weeklyAchievements = achievements
        .where((a) => a.unlockedAt.isAfter(weekAgo))
        .toList();
    final overdueTopics = topics
        .where(
          (t) =>
              t.nextRevisionAt != null && t.nextRevisionAt!.isBefore(now),
        )
        .toList();
    final strongTopics = topics
        .where(
          (t) =>
              t.masteryState == 'mastered' || t.masteryScore >= 0.75,
        )
        .toList();
    final masteredCount =
        topics.where((t) => t.masteryState == 'mastered').length;
    final completedBooks =
        resources.where((r) => r.status.name == 'completed').length;
    final totalExercises =
        topics.fold<int>(0, (sum, t) => sum + t.exercisesSolved);

    // Time per subject
    final bySubject = <String, int>{};
    for (final s in completedSessions) {
      final key = s.subject.trim().isEmpty ? 'General' : s.subject;
      bySubject[key] = (bySubject[key] ?? 0) + (s.actualStudySeconds ~/ 60);
    }
    final sortedSubjects = bySubject.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        DashboardCard(
          title: 'Weekly Learning Report',
          subtitle: 'Generated from your real local sessions & mastery records',
          icon: LifeOsIcons.barChart,
          iconColor: LifeOsTokens.highlightCyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 10,
                children: [
                  _MetricTile(
                    label: '7-Day Study Time',
                    value: '${(weeklyMinutes / 60).toStringAsFixed(1)}h',
                    sub: '$weeklyMinutes min',
                  ),
                  _MetricTile(
                    label: 'Sessions (7d)',
                    value: '${weeklySessions.length}',
                    sub: 'Avg ${avgSessionMin}m overall',
                  ),
                  _MetricTile(
                    label: 'Exercises Solved',
                    value: '$totalExercises',
                    sub: '${topics.length} topics tracked',
                  ),
                  _MetricTile(
                    label: 'Mastered Topics',
                    value: '$masteredCount',
                    sub: '$completedBooks resources completed',
                  ),
                  _MetricTile(
                    label: 'Achievements (7d)',
                    value: '${weeklyAchievements.length}',
                    sub: '${achievements.length} total unlocked',
                  ),
                ],
              ),
              if (overdueTopics.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Topics ready for calm revision: ${overdueTopics.map((t) => t.title).take(5).join(', ')}',
                  style: LifeOsTokens.bodySmall(color: LifeOsTokens.warning),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            final left = DashboardCard(
              title: 'Time per Subject',
              subtitle: '${sortedSubjects.length} subjects studied',
              icon: LifeOsIcons.academic,
              iconColor: LifeOsTokens.primary,
              child: sortedSubjects.isEmpty
                  ? Text(
                      'Complete a study session to see subject breakdown.',
                      style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                    )
                  : Column(
                      children: [
                        for (final entry in sortedSubjects.take(8))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(entry.key),
                                    Text(
                                      '${entry.value}m',
                                      style: LifeOsTokens.numeric(
                                        color: surfaces.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: totalMinutes > 0
                                      ? entry.value / totalMinutes
                                      : 0,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            );
            final right = DashboardCard(
              title: 'Knowledge Health & Gaps',
              subtitle: 'Evidence-based mastery overview',
              icon: LifeOsIcons.compass,
              iconColor: LifeOsTokens.success,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Strong topics (${strongTopics.length}): ${strongTopics.isEmpty ? 'None yet' : strongTopics.map((t) => t.title).take(4).join(', ')}',
                    style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Overdue revision (${overdueTopics.length}): ${overdueTopics.isEmpty ? 'All caught up' : overdueTopics.map((t) => t.title).take(4).join(', ')}',
                    style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Rest days are respected and never penalized.',
                    style: LifeOsTokens.caption(color: surfaces.textMuted),
                  ),
                ],
              ),
            );

            if (!wide) {
              return Column(
                children: [left, const SizedBox(height: 14), right],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 14),
                Expanded(child: right),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.sub,
  });

  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      width: 150,
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(
        color: surfaces.cardElevated,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: LifeOsTokens.caption(color: surfaces.textMuted)),
          const SizedBox(height: 4),
          Text(
            value,
            style: LifeOsTokens.displayLarge(
              color: Theme.of(context).colorScheme.onSurface,
              size: 20,
            ),
          ),
          const SizedBox(height: 2),
          Text(sub, style: LifeOsTokens.caption(color: surfaces.textMuted)),
        ],
      ),
    );
  }
}
