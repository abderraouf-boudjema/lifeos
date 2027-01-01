import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/learning_engine.dart';
import '../domain/learning_models.dart';

class AchievementsView extends ConsumerWidget {
  const AchievementsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final stats = ref.watch(learningStatsSummaryProvider);
    final unlocked =
        ref.watch(userAchievementsStreamProvider).value ?? const [];
    final xpRows = ref.watch(xpLedgerStreamProvider).value ?? const [];
    final unlockedMap = {for (final a in unlocked) a.achievementKey: a};

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        DashboardCard(
          title: 'Level ${stats.level} Scholar',
          subtitle:
              '${stats.totalXp} Total XP · ${stats.xpInCurrentLevel} / ${stats.xpForNextLevel} XP to Level ${stats.level + 1}',
          icon: LifeOsIcons.star,
          iconColor: LifeOsTokens.warning,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(
                value: stats.xpForNextLevel > 0
                    ? stats.xpInCurrentLevel / stats.xpForNextLevel
                    : 0,
              ),
              const SizedBox(height: 8),
              Text(
                'XP is awarded deterministically and idempotently from verified study sessions, solved exercises, completed books, and topic mastery.',
                style: LifeOsTokens.caption(color: surfaces.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Achievements (${unlocked.length} / ${LearningCatalog.achievements.length})',
          style: LifeOsTokens.heading2(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 700;
            const gap = 12.0;
            final w = wide ? (constraints.maxWidth - gap) / 2 : null;
            final cards = [
              for (final def in LearningCatalog.achievements)
                Builder(
                  builder: (context) {
                    final rec = unlockedMap[def.key];
                    final isUnlocked = rec != null;
                    return ElevatedCard(
                      borderColor: isUnlocked
                          ? LifeOsTokens.warning.withValues(alpha: 0.45)
                          : surfaces.subtleBorder,
                      padding: const EdgeInsetsDirectional.all(14),
                      child: Row(
                        children: [
                          Icon(
                            isUnlocked ? LifeOsIcons.star : LifeOsIcons.locked,
                            color: isUnlocked
                                ? LifeOsTokens.warning
                                : surfaces.textMuted,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        def.title,
                                        style: LifeOsTokens.heading3(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                      ),
                                    ),
                                    StatusBadge(
                                      label: '+${def.xpReward} XP',
                                      color: isUnlocked
                                          ? LifeOsTokens.success
                                          : surfaces.textMuted,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${def.category} · ${def.description}',
                                  style: LifeOsTokens.bodySmall(
                                    color: surfaces.textMuted,
                                  ),
                                ),
                                if (isUnlocked) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Unlocked ${DateFormat.yMMMd().format(rec.unlockedAt.toLocal())}',
                                    style: LifeOsTokens.caption(
                                      color: LifeOsTokens.success,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ];
            if (!wide) {
              return Column(
                children: [
                  for (final c in cards)
                    Padding(
                      padding: const EdgeInsets.only(bottom: gap),
                      child: c,
                    ),
                ],
              );
            }
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [for (final c in cards) SizedBox(width: w, child: c)],
            );
          },
        ),
        const SizedBox(height: 16),
        DashboardCard(
          title: 'Study Garden Species & Growth Stages',
          subtitle: '6 species · 6 deterministic stages (never dies on rest days)',
          icon: LifeOsIcons.sparkles,
          iconColor: LifeOsTokens.success,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sp in GardenTreeSpecies.values)
                Chip(
                  avatar: CircleAvatar(backgroundColor: sp.canopyColor),
                  label: Text(sp.label),
                ),
            ],
          ),
        ),
        if (xpRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          DashboardCard(
            title: 'Auditable XP Ledger',
            subtitle: 'Recent verified XP transactions',
            icon: LifeOsIcons.history,
            iconColor: LifeOsTokens.highlightCyan,
            child: Column(
              children: [
                for (final r in xpRows.take(10))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        StatusBadge(
                          label: '+${r.amount} XP',
                          color: LifeOsTokens.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            r.reason,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTokens.bodySmall(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ),
                        Text(
                          DateFormat.MMMd().add_Hm().format(r.awardedAt.toLocal()),
                          style: LifeOsTokens.caption(color: surfaces.textMuted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
