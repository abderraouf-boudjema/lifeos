import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_buttons.dart';
import 'app_surfaces.dart';

/// Clean section header without bulky icon boxes.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.action,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? action;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = iconColor ?? surfaces.textMuted;

    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: LifeOsTokens.heading3(
                  color: theme.colorScheme.onSurface,
                  size: 14,
                  weight: LifeOsTokens.weightMedium,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle!,
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 11.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (action != null)
          action!
        else if (actionLabel != null && onAction != null)
          GhostButton(
            onPressed: onAction,
            trailingIcon: LifeOsIcons.chevronRight,
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// Restrained panel container for dashboard and module sections.
class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.action,
    this.actionLabel,
    this.onAction,
    required this.child,
    this.padding = const EdgeInsetsDirectional.all(
      LifeOsTokens.cardContentPadding,
    ),
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? action;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ElevatedCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SectionHeader(
            title: title,
            subtitle: subtitle,
            icon: icon,
            iconColor: iconColor,
            action: action,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          child,
        ],
      ),
    );
  }
}

/// Equal-height key metric cell usable standalone or inside a unified strip.
class StatisticCard extends StatelessWidget {
  const StatisticCard({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
    this.subtitle,
    this.trend,
    this.trendPositive = true,
    this.progress,
    this.onTap,
    this.embedded = false,
  });

  final String value;
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final String? subtitle;
  final String? trend;
  final bool trendPositive;
  final double? progress;
  final VoidCallback? onTap;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = iconColor ?? surfaces.accentPrimary;

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13.5, color: accent),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LifeOsTokens.label(
                  color: surfaces.textMuted,
                  size: 12,
                  weight: LifeOsTokens.weightRegular,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: LifeOsTokens.numeric(
            color: colorScheme.onSurface,
            size: 23,
            weight: LifeOsTokens.weightSemibold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: LifeOsTokens.caption(
            color: surfaces.textMuted,
            size: 11.5,
          ),
        ),
        if (progress != null) ...[
          const SizedBox(height: 10),
          ProgressBar(value: progress!, color: accent, height: 3),
        ],
      ],
    );

    if (embedded) {
      return InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.025),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
          child: inner,
        ),
      );
    }

    return ElevatedCard(
      onTap: onTap,
      padding: const EdgeInsetsDirectional.all(18),
      child: inner,
    );
  }
}

/// Smooth animated circular progress ring with crisp hairline track.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 76,
    this.strokeWidth = 5,
    this.color,
    this.trackColor,
    this.label,
    this.child,
  });

  final double value;
  final double size;
  final double strokeWidth;
  final Color? color;
  final Color? trackColor;
  final String? label;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final surfaces = LifeOsSurfaceColors.of(context);
    final activeColor = color ?? surfaces.accentPrimary;
    final bgTrack =
        trackColor ?? (isDark ? const Color(0x14FFFFFF) : const Color(0x14000000));
    final clamped = value.clamp(0.0, 1.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: clamped),
      duration: LifeOsTokens.animChart,
      curve: LifeOsTokens.curveStandard,
      builder: (context, animatedValue, _) {
        final percent = (animatedValue * 100).round();
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ProgressRingPainter(
              progress: animatedValue,
              strokeWidth: strokeWidth,
              color: activeColor,
              trackColor: bgTrack,
            ),
            child: Center(
              child: child ??
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$percent%',
                        style: LifeOsTokens.numeric(
                          color: colorScheme.onSurface,
                          size: size * 0.23,
                          weight: LifeOsTokens.weightSemibold,
                        ),
                      ),
                      if (label != null)
                        Text(
                          label!,
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                            size: (size * 0.13).clamp(9.0, 11.0),
                          ),
                        ),
                    ],
                  ),
            ),
          ),
        );
      },
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  const _ProgressRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress <= 0) return;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Slim animated linear progress bar.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.height = 4,
    this.color,
    this.trackColor,
    this.label,
    this.showPercentage = false,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? trackColor;
  final String? label;
  final bool showPercentage;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);
    final activeColor = color ?? surfaces.accentPrimary;
    final bgTrack =
        trackColor ?? (isDark ? const Color(0x14FFFFFF) : const Color(0x12000000));
    final clamped = value.clamp(0.0, 1.0);
    final radius = LifeOsTokens.borderRadius(LifeOsTokens.radiusFull);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null || showPercentage) ...[
          Row(
            children: [
              if (label != null)
                Expanded(
                  child: Text(
                    label!,
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 11.5,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (showPercentage)
                Text(
                  '${(clamped * 100).round()}%',
                  style: LifeOsTokens.caption(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    weight: LifeOsTokens.weightMedium,
                    size: 11.5,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        ClipRRect(
          borderRadius: radius,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(color: bgTrack),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: clamped),
                duration: LifeOsTokens.animChart,
                curve: LifeOsTokens.curveStandard,
                builder: (context, animatedValue, _) {
                  return Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: animatedValue,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: activeColor,
                          borderRadius: radius,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Strategic goal commitment row/card.
class GoalCard extends StatelessWidget {
  const GoalCard({
    super.key,
    required this.title,
    this.lifeArea,
    required this.progress,
    this.targetDateLabel,
    this.version,
    this.isLocked = true,
    this.onTap,
    this.flat = false,
  });

  final String title;
  final String? lifeArea;
  final double progress;
  final String? targetDateLabel;
  final int? version;
  final bool isLocked;
  final VoidCallback? onTap;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  if (isLocked) ...[
                    Icon(
                      LifeOsIcons.locked,
                      size: 12.5,
                      color: surfaces.textMuted,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: LifeOsTokens.weightMedium,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            if (lifeArea != null) ...[
              const SizedBox(width: 8),
              Text(
                lifeArea!,
                style: LifeOsTokens.caption(
                  color: surfaces.textMuted,
                  size: 11.5,
                ),
              ),
            ],
            if (version != null) ...[
              const SizedBox(width: 8),
              Text(
                'v$version',
                style: LifeOsTokens.caption(
                  color: surfaces.accentPrimary,
                  weight: LifeOsTokens.weightMedium,
                  size: 11,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        ProgressBar(
          value: progress,
          color: surfaces.accentPrimary,
          height: 3.5,
          label: targetDateLabel,
          showPercentage: true,
        ),
      ],
    );

    if (flat) {
      return InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.02),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(vertical: 12),
          child: body,
        ),
      );
    }

    return ElevatedCard(
      onTap: onTap,
      isLocked: isLocked,
      padding: const EdgeInsetsDirectional.all(16),
      child: body,
    );
  }
}

/// Minimal task row with crisp checkbox and quiet metadata.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.title,
    this.priority,
    this.dueDate,
    this.goalTitle,
    this.isCompleted = false,
    this.onToggle,
    this.onTap,
  });

  final String title;
  final String? priority;
  final String? dueDate;
  final String? goalTitle;
  final bool isCompleted;
  final ValueChanged<bool?>? onToggle;
  final VoidCallback? onTap;

  Color _priorityColor(LifeOsSurfaceColors surfaces, String p) {
    return switch (p.toLowerCase()) {
      'high' || 'urgent' => surfaces.error,
      'medium' => surfaces.warning,
      _ => surfaces.success,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ElevatedCard(
      onTap: onTap,
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      child: Row(
        children: [
          Checkbox(
            value: isCompleted,
            onChanged: onToggle,
            activeColor: surfaces.success,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isCompleted
                        ? surfaces.textMuted
                        : theme.colorScheme.onSurface,
                    decoration:
                        isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (goalTitle != null || dueDate != null || priority != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 2),
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (priority != null)
                          Text(
                            priority!,
                            style: LifeOsTokens.caption(
                              color: _priorityColor(surfaces, priority!),
                              size: 11,
                              weight: LifeOsTokens.weightMedium,
                            ),
                          ),
                        if (dueDate != null)
                          Text(
                            dueDate!,
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 11,
                            ),
                          ),
                        if (goalTitle != null)
                          Text(
                            goalTitle!,
                            style: LifeOsTokens.caption(
                              color: surfaces.accentPrimary,
                              size: 11,
                            ),
                          ),
                      ],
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

/// Calm habit tracking card.
class HabitCard extends StatelessWidget {
  const HabitCard({
    super.key,
    required this.name,
    this.frequencyLabel,
    this.consistency,
    this.isCompletedToday = false,
    this.onCheckIn,
    this.onTap,
  });

  final String name;
  final String? frequencyLabel;
  final double? consistency;
  final bool isCompletedToday;
  final VoidCallback? onCheckIn;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ElevatedCard(
      onTap: onTap,
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleSmall),
                    if (frequencyLabel != null)
                      Text(
                        frequencyLabel!,
                        style: LifeOsTokens.caption(color: surfaces.textMuted),
                      ),
                  ],
                ),
              ),
              if (onCheckIn != null)
                LifeOsIconButton(
                  icon: isCompletedToday ? LifeOsIcons.check : LifeOsIcons.add,
                  tooltip:
                      isCompletedToday ? 'Undo today check-in' : 'Mark complete',
                  onPressed: onCheckIn,
                  size: 30,
                  iconSize: 15,
                  color: isCompletedToday
                      ? surfaces.success
                      : surfaces.textMuted,
                ),
            ],
          ),
          if (consistency != null) ...[
            const SizedBox(height: 12),
            ProgressBar(
              value: consistency!,
              height: 3.5,
              color: isCompletedToday
                  ? surfaces.success
                  : surfaces.accentPrimary,
              showPercentage: true,
            ),
          ],
        ],
      ),
    );
  }
}

/// Calm, flat-first prayer status row distinguishing mosque, home, late, and
/// pending states without nested card boxes.
class PrayerStatusCard extends StatelessWidget {
  const PrayerStatusCard({
    super.key,
    required this.name,
    this.timeLabel,
    required this.statusLabel,
    this.isCompleted = false,
    this.inMosque = false,
    this.isMissed = false,
    this.onTap,
    this.flat = false,
  });

  final String name;
  final String? timeLabel;
  final String statusLabel;
  final bool isCompleted;
  final bool inMosque;
  final bool isMissed;
  final VoidCallback? onTap;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    final Color accent;
    final IconData icon;
    if (isMissed) {
      accent = surfaces.error;
      icon = LifeOsIcons.close;
    } else if (isCompleted) {
      accent = inMosque ? surfaces.success : surfaces.accentSecondary;
      icon = inMosque ? LifeOsIcons.mosque : LifeOsIcons.completed;
    } else {
      accent = surfaces.textMuted;
      icon = LifeOsIcons.circle;
    }

    final row = Row(
      children: [
        Icon(icon, size: isCompleted || isMissed ? 14 : 12, color: accent),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: LifeOsTokens.weightMedium,
            ),
          ),
        ),
        if (timeLabel != null) ...[
          Text(
            timeLabel!,
            style: LifeOsTokens.caption(
              color: surfaces.textMuted,
              size: 12,
            ),
          ),
          const SizedBox(width: 14),
        ],
        Text(
          statusLabel,
          style: LifeOsTokens.caption(
            color: isCompleted || isMissed ? accent : surfaces.textMuted,
            size: 11.5,
            weight: isCompleted || isMissed
                ? LifeOsTokens.weightMedium
                : LifeOsTokens.weightRegular,
          ),
        ),
      ],
    );

    if (flat) {
      return InkWell(
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.025),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 4,
            vertical: 11,
          ),
          child: row,
        ),
      );
    }

    return ElevatedCard(
      onTap: onTap,
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      child: row,
    );
  }
}
