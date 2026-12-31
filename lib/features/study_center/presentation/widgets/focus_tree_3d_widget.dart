import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../domain/focus_forest_port.dart';
import '../../domain/focus_tree_3d.dart';
import '../../domain/glb_tree_model.dart';
import 'glb_tree_3d_renderer.dart';

/// Live growing 3D tree panel beside the Study Timer powered directly by the
/// real exported `.glb` tree models in `assets/models/trees/`.
///
/// Progressive growth animates the exported model's own `_GROWBIRTH` /
/// `_GROWSTART` attributes and root scale transform — zero procedural tree
/// generation.
class LiveGrowingTreePanel extends StatelessWidget {
  const LiveGrowingTreePanel({
    super.key,
    required this.seedKey,
    required this.studySeconds,
    required this.targetSeconds,
    required this.accentColor,
    required this.isActive,
    required this.isPaused,
    required this.isBreak,
    this.treeAssetId,
    this.height = 272,
  });

  final String seedKey;
  final int studySeconds;
  final int targetSeconds;
  final Color accentColor;
  final bool isActive;
  final bool isPaused;
  final bool isBreak;
  final String? treeAssetId;
  final double height;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final growth = growthFactorForSeconds(
      studySeconds,
      targetSeconds: targetSeconds,
    );
    final stage = ForestGrowthStage.forDurationSeconds(studySeconds);
    final resolvedAssetId =
        treeAssetId ?? TreeAssetCatalog.pickForSession(seedKey);
    final descriptor = TreeAssetCatalog.byId(resolvedAssetId);
    final pct = (growth * 100).round();

    return Stack(
      children: [
        GlbSingleTreeView(
          treeAssetId: descriptor.id,
          growthProgress: growth,
          height: height,
          isActive: isActive,
          isPaused: isPaused,
        ),
        // Top-left model & growth stage pill
        Positioned(
          top: 10,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    color: descriptor.accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${descriptor.label} · ${stage.label}',
                  style: LifeOsTokens.caption(
                    color: Colors.white.withValues(alpha: 0.9),
                    size: 11,
                    weight: LifeOsTokens.weightMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Bottom growth progress bar
        Positioned(
          bottom: 10,
          left: 12,
          right: 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    isActive
                        ? (isBreak ? 'Resting canopy' : 'Growing live')
                        : (isPaused ? 'Paused' : 'GLB preview'),
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 10.5,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$pct%',
                    style: LifeOsTokens.numeric(
                      color: descriptor.accentColor,
                      size: 11,
                      weight: LifeOsTokens.weightMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ProgressBar(
                value: growth,
                color: descriptor.accentColor,
                height: 3,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
