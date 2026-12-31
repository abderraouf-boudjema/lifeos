import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../domain/focus_forest_port.dart';
import '../../domain/focus_tree_3d.dart';
import '../../domain/forest_style_tree.dart';

/// Cozy **Study Forest / Forest-app**-style live growing tree viewport placed
/// right beside the Study Timer. Grows smoothly from a tiny glowing sprout to
/// a full sculpted tree with gentle breeze sway and drifting petals.
class LiveGrowingTreePanel extends StatefulWidget {
  const LiveGrowingTreePanel({
    super.key,
    required this.seedKey,
    required this.studySeconds,
    required this.targetSeconds,
    required this.accentColor,
    required this.isActive,
    required this.isPaused,
    required this.isBreak,
    this.height = 272,
  });

  final String seedKey;
  final int studySeconds;
  final int targetSeconds;
  final Color accentColor;
  final bool isActive;
  final bool isPaused;
  final bool isBreak;
  final double height;

  @override
  State<LiveGrowingTreePanel> createState() => _LiveGrowingTreePanelState();
}

class _LiveGrowingTreePanelState extends State<LiveGrowingTreePanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  )..repeat();

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final growth = growthFactorForSeconds(
      widget.studySeconds,
      targetSeconds: widget.targetSeconds,
    );
    final stage = ForestGrowthStage.forDurationSeconds(widget.studySeconds);
    final species = ForestStyleSpecies.forSessionId(widget.seedKey);
    final seed = stableTreeSeed(widget.seedKey);
    final pct = (growth * 100).round();

    final ringColor = widget.isBreak
        ? LifeOsTokens.secondary
        : (widget.isPaused
            ? LifeOsTokens.warning
            : (widget.isActive ? species.midColor : widget.accentColor));

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
        border: Border.all(
          color: widget.isActive
              ? ringColor.withValues(alpha: 0.42)
              : surfaces.subtleBorder,
        ),
        gradient: RadialGradient(
          center: const Alignment(0, 0.25),
          radius: 0.95,
          colors: [
            species.midColor.withValues(alpha: 0.14),
            const Color(0xFF0E141B),
            LifeOsTokens.bgPrimary,
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
              child: AnimatedBuilder(
                animation: _animCtrl,
                builder: (context, _) {
                  final sway = widget.isPaused
                      ? 0.0
                      : math.sin(_animCtrl.value * 2 * math.pi) *
                          (widget.isActive ? 0.032 : 0.015);
                  return CustomPaint(
                    painter: _LiveTreePedestalPainter(
                      species: species,
                      growth: growth,
                      sway: sway,
                      phase: _animCtrl.value,
                      seed: seed,
                      ringColor: ringColor,
                    ),
                  );
                },
              ),
            ),
          ),
          // Top-left species & stage pill
          Positioned(
            top: 10,
            left: 12,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    color: species.midColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${species.label} · ${stage.label}',
                  style: LifeOsTokens.caption(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 11,
                    weight: LifeOsTokens.weightMedium,
                  ),
                ),
              ],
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
                      widget.isActive
                          ? (widget.isBreak ? 'Resting canopy' : 'Growing live')
                          : (widget.isPaused ? 'Paused' : 'Ready to plant'),
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 10.5,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$pct%',
                      style: LifeOsTokens.numeric(
                        color: species.lightColor,
                        size: 11,
                        weight: LifeOsTokens.weightMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ProgressBar(
                  value: growth,
                  color: species.midColor,
                  height: 3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive **Study Forest**-style floating diorama island populated by all
/// completed study sessions. Drag to rotate the meadow, zoom, and tap any tree.
class FocusForest3DCanvas extends StatefulWidget {
  const FocusForest3DCanvas({
    super.key,
    required this.placedTrees,
    required this.selectedSessionId,
    required this.onSelectTree,
    this.height = 420,
  });

  final List<PlacedForestTree3D> placedTrees;
  final String? selectedSessionId;
  final ValueChanged<ForestTreeSnapshot?> onSelectTree;
  final double height;

  @override
  State<FocusForest3DCanvas> createState() => _FocusForest3DCanvasState();
}

class _FocusForest3DCanvasState extends State<FocusForest3DCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  double _yaw = 0.45;
  double _pitch = 0.34;
  double _zoom = 1.0;
  final Map<String, Offset> _hitCenters = <String, Offset>{};

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  void _resetCamera() {
    setState(() {
      _yaw = 0.45;
      _pitch = 0.34;
      _zoom = 1.0;
    });
  }

  void _handleTap(TapUpDetails details) {
    final pos = details.localPosition;
    String? closestId;
    var bestDist = 46.0;
    _hitCenters.forEach((id, center) {
      final d = (center - pos).distance;
      if (d < bestDist) {
        bestDist = d;
        closestId = id;
      }
    });
    if (closestId == null) {
      widget.onSelectTree(null);
      return;
    }
    final match = widget.placedTrees
        .where((t) => t.snapshot.sessionId == closestId)
        .firstOrNull;
    widget.onSelectTree(match?.snapshot);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXl),
        border: Border.all(color: surfaces.subtleBorder),
        gradient: const RadialGradient(
          center: Alignment(0, -0.25),
          radius: 1.18,
          colors: [
            Color(0xFF17272D),
            Color(0xFF0D1117),
            Color(0xFF07090D),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onPanUpdate: (d) {
                setState(() {
                  _yaw += d.delta.dx * 0.009;
                  _pitch = (_pitch + d.delta.dy * 0.005).clamp(0.18, 0.72);
                });
              },
              onTapUp: _handleTap,
              child: ClipRRect(
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXl),
                child: AnimatedBuilder(
                  animation: _animCtrl,
                  builder: (context, _) {
                    final sway =
                        math.sin(_animCtrl.value * 2 * math.pi) * 0.022;
                    return CustomPaint(
                      painter: _StudyForestIslandPainter(
                        trees: widget.placedTrees,
                        selectedId: widget.selectedSessionId,
                        yaw: _yaw,
                        pitch: _pitch,
                        zoom: _zoom,
                        sway: sway,
                        phase: _animCtrl.value,
                        outHitCenters: _hitCenters,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          // Camera controls
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: LifeOsTokens.bgPrimary.withValues(alpha: 0.78),
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                border: Border.all(color: surfaces.subtleBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LifeOsIconButton(
                    icon: LifeOsIcons.chevronLeft,
                    tooltip: 'Zoom out',
                    size: 26,
                    iconSize: 13,
                    onPressed: () =>
                        setState(() => _zoom = (_zoom - 0.15).clamp(0.60, 1.8)),
                  ),
                  Text(
                    '${(_zoom * 100).round()}%',
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 10.5,
                    ),
                  ),
                  LifeOsIconButton(
                    icon: LifeOsIcons.chevronRight,
                    tooltip: 'Zoom in',
                    size: 26,
                    iconSize: 13,
                    onPressed: () =>
                        setState(() => _zoom = (_zoom + 0.15).clamp(0.60, 1.8)),
                  ),
                  LifeOsIconButton(
                    icon: LifeOsIcons.refresh,
                    tooltip: 'Reset camera',
                    size: 26,
                    iconSize: 13,
                    onPressed: _resetCamera,
                  ),
                ],
              ),
            ),
          ),
          // Subtle interaction hint
          Positioned(
            bottom: 12,
            left: 14,
            child: Text(
              'Drag to orbit your forest · Tap any tree to inspect',
              style: LifeOsTokens.caption(
                color: surfaces.textMuted.withValues(alpha: 0.85),
                size: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTreePedestalPainter extends CustomPainter {
  const _LiveTreePedestalPainter({
    required this.species,
    required this.growth,
    required this.sway,
    required this.phase,
    required this.seed,
    required this.ringColor,
  });

  final ForestStyleSpecies species;
  final double growth;
  final double sway;
  final double phase;
  final int seed;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Offset(size.width / 2, size.height * 0.78);
    final treeScale = (size.height / 245.0).clamp(0.75, 1.35);

    // Cozy layered floating soil pedestal (warm dark earth strata + mossy top)
    final diskW = math.min(size.width * 0.62, 160.0);
    final diskH = diskW * 0.27;
    final topRect = Rect.fromCenter(center: base, width: diskW, height: diskH);
    final earthRect = topRect.shift(const Offset(0, 10));

    // Soft under-island glow shadow
    canvas.drawOval(
      earthRect.shift(const Offset(0, 8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // Warm earth cross-section slab
    canvas.drawOval(
      earthRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF422D21), Color(0xFF2B1C14), Color(0xFF1F140E)],
        ).createShader(earthRect),
    );
    canvas.drawRect(
      Rect.fromLTRB(
        topRect.left,
        topRect.center.dy,
        topRect.right,
        earthRect.center.dy,
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF422D21), Color(0xFF2B1C14), Color(0xFF1F140E)],
        ).createShader(earthRect),
    );
    // Mossy lush island top
    canvas.drawOval(
      topRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.2, -0.3),
          colors: [Color(0xFF34624B), Color(0xFF1E3E33), Color(0xFF132622)],
        ).createShader(topRect),
    );
    canvas.drawOval(
      topRect,
      Paint()
        ..color = ringColor.withValues(alpha: 0.36)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Tiny decorative meadow grass blades & pebbles
    _drawGrassTuft(canvas, base.translate(-diskW * 0.28, -diskH * 0.04), 0.9);
    _drawGrassTuft(canvas, base.translate(diskW * 0.27, diskH * 0.06), 0.78);
    canvas.drawOval(
      Rect.fromCenter(
        center: base.translate(-diskW * 0.19, diskH * 0.18),
        width: 8,
        height: 4.5,
      ),
      Paint()..color = const Color(0xFF56686E),
    );

    ForestStylePainter.drawTree(
      canvas,
      base: base,
      species: species,
      growth: growth,
      scale: treeScale,
      sway: sway,
      phase: phase,
      seed: seed,
    );
  }

  @override
  bool shouldRepaint(covariant _LiveTreePedestalPainter old) =>
      old.species != species ||
      old.growth != growth ||
      old.sway != sway ||
      old.phase != phase;
}

class _StudyForestIslandPainter extends CustomPainter {
  const _StudyForestIslandPainter({
    required this.trees,
    required this.selectedId,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.sway,
    required this.phase,
    required this.outHitCenters,
  });

  final List<PlacedForestTree3D> trees;
  final String? selectedId;
  final double yaw;
  final double pitch;
  final double zoom;
  final double sway;
  final double phase;
  final Map<String, Offset> outHitCenters;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.65);

    // Determine comfortable meadow radius from tree layout.
    var maxR = 135.0;
    for (final t in trees) {
      final d = math.sqrt(t.position.x * t.position.x + t.position.z * t.position.z) +
          58.0;
      if (d > maxR) maxR = d;
    }

    final fitScale =
        (math.min(size.width * 0.42, size.height * 0.56) / maxR) * zoom;
    final squashY = (0.30 + pitch * 0.34).clamp(0.28, 0.62);

    // Floating cozy rounded isometric meadow island
    final islandW = maxR * 2.15 * fitScale;
    final islandH = islandW * squashY;
    final topRect = Rect.fromCenter(
      center: origin,
      width: islandW,
      height: islandH,
    );
    final slabDepth = (22.0 * zoom).clamp(14.0, 32.0);
    final botRect = topRect.shift(Offset(0, slabDepth));

    // Under-island drop shadow
    canvas.drawOval(
      botRect.shift(const Offset(0, 14)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.46)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    // Warm layered earth cliff sides (signature Forest-app island look!)
    canvas.drawOval(
      botRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF4F3626), Color(0xFF332117), Color(0xFF21150F)],
        ).createShader(botRect),
    );
    canvas.drawRect(
      Rect.fromLTRB(
        topRect.left,
        topRect.center.dy,
        topRect.right,
        botRect.center.dy,
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF4F3626), Color(0xFF332117), Color(0xFF21150F)],
        ).createShader(botRect),
    );

    // Soft mossy meadow top surface
    canvas.drawOval(
      topRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.22, -0.32),
          radius: 1.05,
          colors: [Color(0xFF3A6F52), Color(0xFF234A3A), Color(0xFF152B26)],
        ).createShader(topRect),
    );
    canvas.drawOval(
      topRect,
      Paint()
        ..color = const Color(0xFF6CE5AE).withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Tiny wildflowers & grass tufts scattered across the meadow
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    for (int i = 0; i < 14; i++) {
      final a = i * 2.399 + 0.5;
      final r = maxR * (0.28 + (i % 5) * 0.13);
      final wx = math.cos(a) * r;
      final wz = math.sin(a) * r;
      final rx = wx * cy + wz * sy;
      final rz = -wx * sy + wz * cy;
      final pt = Offset(
        origin.dx + rx * fitScale,
        origin.dy + rz * fitScale * squashY,
      );
      if (i % 3 == 0) {
        _drawGrassTuft(canvas, pt, (0.65 * zoom).clamp(0.45, 0.9));
      } else {
        canvas.drawCircle(
          pt,
          (2.2 * zoom).clamp(1.5, 3.0),
          Paint()
            ..color = (i.isEven
                    ? const Color(0xFFFFD8E8)
                    : const Color(0xFFFFEA9F))
                .withValues(alpha: 0.72),
        );
      }
    }

    // Rotate trees into camera space & painter-sort back-to-front by Z
    final projected = <({
      PlacedForestTree3D item,
      Offset base,
      double depth,
    })>[];
    for (final t in trees) {
      final rx = t.position.x * cy + t.position.z * sy;
      final rz = -t.position.x * sy + t.position.z * cy;
      final base = Offset(
        origin.dx + rx * fitScale,
        origin.dy + rz * fitScale * squashY,
      );
      projected.add((item: t, base: base, depth: rz));
    }
    projected.sort((a, b) => a.depth.compareTo(b.depth));

    outHitCenters.clear();
    final treeUnitScale = (0.76 * fitScale).clamp(0.42, 1.05);

    for (final p in projected) {
      final snap = p.item.snapshot;
      final species = ForestStyleSpecies.forSessionId(snap.sessionId);
      final g = growthFactorForSeconds(snap.studySeconds);
      final isSelected = snap.sessionId == selectedId;

      outHitCenters[snap.sessionId] = p.base.translate(0, -42 * treeUnitScale);

      if (isSelected) {
        canvas.drawOval(
          Rect.fromCenter(
            center: p.base,
            width: 58 * treeUnitScale * 2,
            height: 22 * treeUnitScale * 2,
          ),
          Paint()
            ..color = species.lightColor.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }

      ForestStylePainter.drawTree(
        canvas,
        base: p.base,
        species: species,
        growth: g,
        scale: treeUnitScale,
        sway: sway,
        phase: phase,
        seed: stableTreeSeed(snap.sessionId),
      );
    }

    // Soft glowing floating pollen / fireflies above the forest
    for (int i = 0; i < 10; i++) {
      final t = (phase + i * 0.1) % 1.0;
      final px = origin.dx +
          math.sin(t * math.pi * 2 + i * 1.4) * (islandW * 0.42);
      final py = origin.dy -
          (26 + (i % 4) * 28) * zoom -
          math.sin(t * math.pi * 2 + i) * 10;
      final alpha = 0.25 + 0.45 * (0.5 + 0.5 * math.sin(t * math.pi * 4 + i));
      canvas.drawCircle(
        Offset(px, py),
        2.1,
        Paint()
          ..color = (i.isEven
                  ? const Color(0xFF9DF5CF)
                  : const Color(0xFFFFE5B8))
              .withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StudyForestIslandPainter old) =>
      old.trees != trees ||
      old.selectedId != selectedId ||
      old.yaw != yaw ||
      old.pitch != pitch ||
      old.zoom != zoom ||
      old.sway != sway ||
      old.phase != phase;
}

void _drawGrassTuft(Canvas canvas, Offset pt, double scale) {
  final p = Paint()
    ..color = const Color(0xFF4BB883).withValues(alpha: 0.72)
    ..strokeWidth = 1.6 * scale
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(pt, pt.translate(-3.5 * scale, -7.5 * scale), p);
  canvas.drawLine(pt, pt.translate(0.5 * scale, -9.5 * scale), p);
  canvas.drawLine(pt, pt.translate(4.2 * scale, -6.5 * scale), p);
}
