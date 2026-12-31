import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/glb_tree_asset_loader.dart';
import '../../data/study_forest_repository.dart';
import '../../domain/glb_tree_model.dart';

/// Placed instance of a real exported `.glb` tree inside the 3D Study Forest.
@immutable
class PlacedGlbTree {
  const PlacedGlbTree({
    required this.record,
    required this.x,
    required this.z,
    required this.yawRadians,
    required this.scale,
  });

  final PersistedForestTree record;
  final double x;
  final double z;
  final double yawRadians;
  final double scale;
}

/// Pure-Dart spatial layout arranging real persisted `.glb` trees on a calm
/// golden-angle spiral island without overlap.
List<PlacedGlbTree> layoutGlbForest(
  List<PersistedForestTree> trees, {
  int maxVisible = 28,
}) {
  final subset = trees.take(maxVisible).toList(growable: false);
  final out = <PlacedGlbTree>[];
  const goldenAngle = 2.399963229728653;

  for (int i = 0; i < subset.length; i++) {
    final t = subset[i];
    final radius = i == 0 ? 0.0 : 4.2 + math.sqrt(i.toDouble()) * 3.85;
    final angle = i * goldenAngle + (t.studySessionId.hashCode % 100) * 0.02;
    final x = math.cos(angle) * radius;
    final z = math.sin(angle) * radius;
    final yaw = ((t.studySessionId.hashCode.abs() % 360) * math.pi) / 180.0;
    // Subtle height variety derived from saved growth progress.
    final scale = 0.72 + t.growthProgress.clamp(0.06, 1.0) * 0.56;
    out.add(
      PlacedGlbTree(
        record: t,
        x: x,
        z: z,
        yawRadians: yaw,
        scale: scale,
      ),
    );
  }
  return out;
}

/// Renders a single real exported `.glb` tree model (never procedural fallback
/// geometry) with progressive `_GROWBIRTH` / `_GROWSTART` growth animation and
/// smooth drag-to-orbit camera control.
class GlbSingleTreeView extends ConsumerStatefulWidget {
  const GlbSingleTreeView({
    super.key,
    required this.treeAssetId,
    required this.growthProgress,
    this.height = 272,
    this.isActive = false,
    this.isPaused = false,
    this.swayEnabled = true,
  });

  final String treeAssetId;
  final double growthProgress;
  final double height;
  final bool isActive;
  final bool isPaused;
  final bool swayEnabled;

  @override
  ConsumerState<GlbSingleTreeView> createState() => _GlbSingleTreeViewState();
}

class _GlbSingleTreeViewState extends ConsumerState<GlbSingleTreeView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );
  double _yaw = 0.55;
  double _pitch = 0.24;
  double _zoom = 1.0;

  @override
  void initState() {
    super.initState();
    if (widget.swayEnabled) _animCtrl.repeat();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final descriptor = TreeAssetCatalog.byId(widget.treeAssetId);
    final future = ref.watch(glbTreeAssetLoaderProvider).loadById(descriptor.id);
    final surfaces = LifeOsSurfaceColors.of(context);

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
        border: Border.all(
          color: widget.isActive
              ? descriptor.accentColor.withValues(alpha: 0.45)
              : surfaces.subtleBorder,
        ),
        gradient: RadialGradient(
          center: const Alignment(0, 0.25),
          radius: 1.0,
          colors: [
            descriptor.accentColor.withValues(alpha: 0.14),
            const Color(0xFF0E131D),
            LifeOsTokens.bgPrimary,
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
        child: FutureBuilder<GlbTreeAsset>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _GlbAssetErrorState(
                assetPath: descriptor.assetPath,
                error: snapshot.error!,
              );
            }
            final asset = snapshot.data;
            if (asset == null) {
              return const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }

            return GestureDetector(
              onScaleUpdate: (details) {
                setState(() {
                  _yaw -= details.focalPointDelta.dx * 0.012;
                  _pitch = (_pitch + details.focalPointDelta.dy * 0.008)
                      .clamp(0.08, 0.85);
                  if (details.scale != 1.0) {
                    _zoom = (_zoom * (1.0 + (details.scale - 1.0) * 0.08))
                        .clamp(0.65, 1.85);
                  }
                });
              },
              child: AnimatedBuilder(
                animation: _animCtrl,
                builder: (context, _) {
                  final sway = widget.isPaused || !widget.swayEnabled
                      ? 0.0
                      : math.sin(_animCtrl.value * math.pi * 2) *
                          (widget.isActive ? 0.032 : 0.014);
                  return CustomPaint(
                    size: Size.infinite,
                    painter: _GlbScenePainter(
                      instances: [
                        _RenderTreeInstance(
                          asset: asset,
                          x: 0,
                          z: 0,
                          yaw: 0,
                          scale: 1.0,
                          growth: widget.growthProgress.clamp(0.06, 1.0),
                          sway: sway,
                          isSelected: false,
                        ),
                      ],
                      cameraYaw: _yaw,
                      cameraPitch: _pitch,
                      cameraDistance: 13.5 / _zoom,
                      cameraTargetY: 2.35 * (0.4 + widget.growthProgress.clamp(0.06, 1.0) * 0.6),
                      islandRadius: 3.4,
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Interactive 3D Study Forest rendering all persisted `.glb` trees on a
/// sunlit atmospheric island with drag-to-orbit, pinch/scroll zoom, and tap
/// selection.
class GlbForestSceneCanvas extends ConsumerStatefulWidget {
  const GlbForestSceneCanvas({
    super.key,
    required this.placedTrees,
    this.selectedSessionId,
    this.height = 400,
    this.onSelectTree,
  });

  final List<PlacedGlbTree> placedTrees;
  final String? selectedSessionId;
  final double height;
  final ValueChanged<PersistedForestTree?>? onSelectTree;

  @override
  ConsumerState<GlbForestSceneCanvas> createState() =>
      _GlbForestSceneCanvasState();
}

class _GlbForestSceneCanvasState extends ConsumerState<GlbForestSceneCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breezeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  double _yaw = 0.65;
  double _pitch = 0.38;
  double _distance = 26.0;
  final Map<String, GlbTreeAsset> _loaded = {};
  String? _loadError;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ensureAssetsLoaded();
  }

  @override
  void didUpdateWidget(covariant GlbForestSceneCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureAssetsLoaded();
  }

  Future<void> _ensureAssetsLoaded() async {
    if (_loading) return;
    final neededIds = {
      for (final p in widget.placedTrees) p.record.treeAssetId,
    }.where((id) => !_loaded.containsKey(id)).toList(growable: false);
    if (neededIds.isEmpty) return;

    _loading = true;
    final loader = ref.read(glbTreeAssetLoaderProvider);
    try {
      for (final id in neededIds) {
        final asset = await loader.loadById(id);
        if (!mounted) return;
        _loaded[id] = asset;
      }
      if (mounted) {
        setState(() => _loadError = null);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = '$e');
      }
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _breezeCtrl.dispose();
    super.dispose();
  }

  void _handleTap(TapUpDetails details, Size size) {
    final onSelect = widget.onSelectTree;
    if (onSelect == null) return;
    const islandTargetY = 1.6;
    PersistedForestTree? best;
    var bestDist = 42.0;

    for (final p in widget.placedTrees) {
      final projected = _projectPoint(
        x: p.x,
        y: 1.5 * p.scale,
        z: p.z,
        size: size,
        camYaw: _yaw,
        camPitch: _pitch,
        camDist: _distance,
        targetY: islandTargetY,
      );
      if (projected == null) continue;
      final d = (projected.offset - details.localPosition).distance;
      if (d < bestDist) {
        bestDist = d;
        best = p.record;
      }
    }
    onSelect(best);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    var maxR = 6.5;
    for (final p in widget.placedTrees) {
      final r = math.sqrt(p.x * p.x + p.z * p.z) + 3.2;
      if (r > maxR) maxR = r;
    }

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
        border: Border.all(color: surfaces.subtleBorder),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0E1626),
            Color(0xFF0B111C),
            Color(0xFF080B10),
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
        child: Stack(
          children: [
            Positioned.fill(
              child: _loadError != null
                  ? _GlbAssetErrorState(
                      assetPath: 'assets/models/trees/',
                      error: _loadError!,
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return GestureDetector(
                          onTapUp: (d) => _handleTap(d, size),
                          onScaleUpdate: (details) {
                            setState(() {
                              _yaw -= details.focalPointDelta.dx * 0.01;
                              _pitch = (_pitch + details.focalPointDelta.dy * 0.007)
                                  .clamp(0.14, 1.05);
                              if (details.scale != 1.0) {
                                _distance = (_distance /
                                        (1.0 + (details.scale - 1.0) * 0.08))
                                    .clamp(10.0, 56.0);
                              }
                            });
                          },
                          child: AnimatedBuilder(
                            animation: _breezeCtrl,
                            builder: (context, _) {
                              final instances = <_RenderTreeInstance>[];
                              for (int i = 0; i < widget.placedTrees.length; i++) {
                                final p = widget.placedTrees[i];
                                final asset = _loaded[p.record.treeAssetId];
                                if (asset == null) continue;
                                final sway = math.sin(
                                      _breezeCtrl.value * math.pi * 2 + i * 0.9,
                                    ) *
                                    0.018;
                                instances.add(
                                  _RenderTreeInstance(
                                    asset: asset,
                                    x: p.x,
                                    z: p.z,
                                    yaw: p.yawRadians,
                                    scale: p.scale,
                                    growth: p.record.growthProgress,
                                    sway: sway,
                                    isSelected: p.record.studySessionId ==
                                        widget.selectedSessionId,
                                  ),
                                );
                              }
                              return CustomPaint(
                                size: Size.infinite,
                                painter: _GlbScenePainter(
                                  instances: instances,
                                  cameraYaw: _yaw,
                                  cameraPitch: _pitch,
                                  cameraDistance: _distance,
                                  cameraTargetY: 1.6,
                                  islandRadius: maxR,
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
            // Subtle bottom-left camera hint & zoom controls
            Positioned(
              left: 12,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Text(
                  'Drag to orbit · Tap a tree to inspect',
                  style: LifeOsTokens.caption(
                    color: Colors.white.withValues(alpha: 0.78),
                    size: 10.5,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Row(
                children: [
                  _MiniCamButton(
                    icon: Icons.add,
                    tooltip: 'Zoom in',
                    onTap: () => setState(
                      () => _distance = (_distance - 4.0).clamp(10.0, 56.0),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _MiniCamButton(
                    icon: Icons.remove,
                    tooltip: 'Zoom out',
                    onTap: () => setState(
                      () => _distance = (_distance + 4.0).clamp(10.0, 56.0),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _MiniCamButton(
                    icon: Icons.center_focus_strong,
                    tooltip: 'Reset camera',
                    onTap: () => setState(() {
                      _yaw = 0.65;
                      _pitch = 0.38;
                      _distance = 26.0;
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniCamButton extends StatelessWidget {
  const _MiniCamButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.85)),
        ),
      ),
    );
  }
}

class _GlbAssetErrorState extends StatelessWidget {
  const _GlbAssetErrorState({required this.assetPath, required this.error});

  final String assetPath;
  final Object error;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LifeOsIcons.alertTriangle, color: surfaces.error, size: 28),
            const SizedBox(height: 8),
            Text(
              'Could not load 3D tree asset',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              '$assetPath\n$error',
              textAlign: TextAlign.center,
              style: LifeOsTokens.caption(color: surfaces.textMuted, size: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _RenderTreeInstance {
  const _RenderTreeInstance({
    required this.asset,
    required this.x,
    required this.z,
    required this.yaw,
    required this.scale,
    required this.growth,
    required this.sway,
    required this.isSelected,
  });

  final GlbTreeAsset asset;
  final double x;
  final double z;
  final double yaw;
  final double scale;
  final double growth;
  final double sway;
  final bool isSelected;
}

class _Projected {
  const _Projected(this.offset, this.depth);
  final Offset offset;
  final double depth;
}

_Projected? _projectPoint({
  required double x,
  required double y,
  required double z,
  required Size size,
  required double camYaw,
  required double camPitch,
  required double camDist,
  required double targetY,
}) {
  final cy = math.cos(camYaw);
  final sy = math.sin(camYaw);
  final cp = math.cos(camPitch);
  final sp = math.sin(camPitch);

  final tx = x;
  final ty = y - targetY;
  final tz = z;

  final rx = tx * cy - tz * sy;
  final rz1 = tx * sy + tz * cy;
  final ry = ty * cp - rz1 * sp;
  final rz = ty * sp + rz1 * cp + camDist;

  if (rz <= 1.0) return null;
  final focal = math.min(size.width, size.height) * 1.15;
  final sx = size.width * 0.5 + (rx / rz) * focal;
  final syScreen = size.height * 0.54 - (ry / rz) * focal;
  return _Projected(Offset(sx, syScreen), rz);
}

class _GlbScenePainter extends CustomPainter {
  _GlbScenePainter({
    required this.instances,
    required this.cameraYaw,
    required this.cameraPitch,
    required this.cameraDistance,
    required this.cameraTargetY,
    required this.islandRadius,
  });

  final List<_RenderTreeInstance> instances;
  final double cameraYaw;
  final double cameraPitch;
  final double cameraDistance;
  final double cameraTargetY;
  final double islandRadius;

  // Normalized warm directional sun matching `just-a-simple-tree/shading.js`.
  static const double _sunX = 0.54;
  static const double _sunY = 0.72;
  static const double _sunZ = 0.43;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1. Subtle nocturnal horizon glow.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 1.05,
          colors: [
            const Color(0xFF1A2842).withValues(alpha: 0.42),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );

    // 2. Soft forested ground island disc.
    _drawGroundIsland(canvas, size);

    // 3. Depth-sort instances back-to-front relative to camera.
    final sorted = <_RenderTreeInstance>[...instances];
    double camDepthOf(_RenderTreeInstance t) {
      final p = _projectPoint(
        x: t.x,
        y: 0,
        z: t.z,
        size: size,
        camYaw: cameraYaw,
        camPitch: cameraPitch,
        camDist: cameraDistance,
        targetY: cameraTargetY,
      );
      return p?.depth ?? cameraDistance;
    }

    sorted.sort((a, b) => camDepthOf(b).compareTo(camDepthOf(a)));

    // 4. Render contact shadows, then real `.glb` meshes with growth filtering.
    for (final inst in sorted) {
      _drawTreeShadow(canvas, size, inst);
      if (inst.isSelected) _drawSelectionRing(canvas, size, inst);
      _drawGlbTree(canvas, size, inst);
    }
  }

  void _drawGroundIsland(Canvas canvas, Size size) {
    const segments = 32;
    final path = Path();
    var any = false;
    for (int i = 0; i <= segments; i++) {
      final a = (i / segments) * math.pi * 2;
      final p = _projectPoint(
        x: math.cos(a) * islandRadius,
        y: 0,
        z: math.sin(a) * islandRadius,
        size: size,
        camYaw: cameraYaw,
        camPitch: cameraPitch,
        camDist: cameraDistance,
        targetY: cameraTargetY,
      );
      if (p == null) continue;
      if (!any) {
        path.moveTo(p.offset.dx, p.offset.dy);
        any = true;
      } else {
        path.lineTo(p.offset.dx, p.offset.dy);
      }
    }
    path.close();
    if (!any) return;

    canvas.drawPath(
      path,
      Paint()
        ..shader = const RadialGradient(
          colors: [
            Color(0xFF1A312C),
            Color(0xFF122322),
            Color(0xFF0D171C),
          ],
        ).createShader(path.getBounds()),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF4CC2E0).withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _drawTreeShadow(Canvas canvas, Size size, _RenderTreeInstance inst) {
    final center = _projectPoint(
      x: inst.x + 0.35 * inst.scale,
      y: 0.02,
      z: inst.z + 0.2 * inst.scale,
      size: size,
      camYaw: cameraYaw,
      camPitch: cameraPitch,
      camDist: cameraDistance,
      targetY: cameraTargetY,
    );
    if (center == null) return;
    final radiusPx =
        (inst.asset.radiusXZ * inst.scale * (0.4 + 0.6 * inst.growth) * 260) /
            center.depth;
    canvas.drawOval(
      Rect.fromCenter(
        center: center.offset,
        width: radiusPx * 1.45,
        height: radiusPx * 0.52,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  void _drawSelectionRing(Canvas canvas, Size size, _RenderTreeInstance inst) {
    const segs = 24;
    final r = 1.8 * inst.scale;
    final path = Path();
    for (int i = 0; i <= segs; i++) {
      final a = (i / segs) * math.pi * 2;
      final p = _projectPoint(
        x: inst.x + math.cos(a) * r,
        y: 0.05,
        z: inst.z + math.sin(a) * r,
        size: size,
        camYaw: cameraYaw,
        camPitch: cameraPitch,
        camDist: cameraDistance,
        targetY: cameraTargetY,
      );
      if (p == null) continue;
      if (i == 0) {
        path.moveTo(p.offset.dx, p.offset.dy);
      } else {
        path.lineTo(p.offset.dx, p.offset.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = inst.asset.descriptor.accentColor.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _drawGlbTree(Canvas canvas, Size size, _RenderTreeInstance inst) {
    final g = inst.growth.clamp(0.06, 1.0);
    // Smooth root transform preserving exact exported geometry proportions.
    final rootScale = inst.scale * (0.28 + 0.72 * math.pow(g, 0.75));
    final cy = math.cos(inst.yaw);
    final sy = math.sin(inst.yaw);

    final camCy = math.cos(cameraYaw);
    final camSy = math.sin(cameraYaw);
    final camCp = math.cos(cameraPitch);
    final camSp = math.sin(cameraPitch);
    final focal = math.min(size.width, size.height) * 1.15;
    final halfW = size.width * 0.5;
    final halfH = size.height * 0.54;

    final barkTriangles = <_TriBatchItem>[];
    final leafTriangles = <_TriBatchItem>[];

    for (final prim in inst.asset.primitives) {
      final pos = prim.positions;
      final norm = prim.normals;
      final uvs = prim.uvs;
      final col = prim.colors;
      final indices = prim.indices;
      final birth = prim.growBirth;
      final start = prim.growStart;
      final vCount = prim.vertexCount;
      if (vCount == 0 || indices.isEmpty) continue;

      final screenX = Float32List(vCount);
      final screenY = Float32List(vCount);
      final depthZ = Float32List(vCount);
      final valid = Uint8List(vCount);

      for (int v = 0; v < vCount; v++) {
        final i3 = v * 3;
        final lx = pos[i3] * rootScale;
        final ly = pos[i3 + 1] * rootScale;
        final lz = pos[i3 + 2] * rootScale;

        // Subtle wind sway proportional to height above ground.
        final swayOffset = inst.sway * ly * 0.55;
        final wx = (lx * cy - lz * sy) + inst.x + swayOffset;
        final wy = ly;
        final wz = (lx * sy + lz * cy) + inst.z;

        final ty = wy - cameraTargetY;
        final rx = wx * camCy - wz * camSy;
        final rz1 = wx * camSy + wz * camCy;
        final ry = ty * camCp - rz1 * camSp;
        final rz = ty * camSp + rz1 * camCp + cameraDistance;

        if (rz > 0.8) {
          screenX[v] = halfW + (rx / rz) * focal;
          screenY[v] = halfH - (ry / rz) * focal;
          depthZ[v] = rz;
          valid[v] = 1;
        }
      }

      // Growth thresholds strictly from the exported `.glb` attributes:
      // - Wood rises from ground to branch tips using `_GROWBIRTH`.
      // - Leaves emerge progressively using `_GROWSTART` once wood reaches them.
      final leafProgress = ((g - 0.14) / 0.86).clamp(0.0, 1.0);
      final woodProgress = (g / 0.85).clamp(0.08, 1.0);

      final isLeaf = prim.isLeaf;
      final ramp = prim.material.celRamp;
      final baseCol = prim.material.baseColor;
      final targetList = isLeaf ? leafTriangles : barkTriangles;

      for (int t = 0; t < indices.length; t += 3) {
        final i0 = indices[t];
        final i1 = indices[t + 1];
        final i2 = indices[t + 2];
        if (valid[i0] == 0 || valid[i1] == 0 || valid[i2] == 0) continue;

        if (!isLeaf && birth != null) {
          final bAvg = (birth[i0] + birth[i1] + birth[i2]) / 3.0;
          if (bAvg > woodProgress) continue;
        }
        if (isLeaf && start != null) {
          final sAvg = (start[i0] + start[i1] + start[i2]) / 3.0;
          if (sAvg > leafProgress) continue;
        }

        // Backface cull wood only; leaf cards are double-sided.
        if (!isLeaf) {
          final ax = screenX[i1] - screenX[i0];
          final ay = screenY[i1] - screenY[i0];
          final bx = screenX[i2] - screenX[i0];
          final by = screenY[i2] - screenY[i0];
          if ((ax * by - ay * bx) > 0) continue;
        }

        // Average rotated normal for cel-ramp sun lighting.
        final nxLocal = (norm[i0 * 3] + norm[i1 * 3] + norm[i2 * 3]) / 3.0;
        final nyLocal = (norm[i0 * 3 + 1] + norm[i1 * 3 + 1] + norm[i2 * 3 + 1]) / 3.0;
        final nzLocal = (norm[i0 * 3 + 2] + norm[i1 * 3 + 2] + norm[i2 * 3 + 2]) / 3.0;
        final nx = nxLocal * cy - nzLocal * sy;
        final nz = nxLocal * sy + nzLocal * cy;
        final nDotL = (nx * _sunX + nyLocal * _sunY + nz * _sunZ).clamp(0.0, 1.0);

        // Evaluate the exact cel ramp exported from `just-a-simple-tree`.
        Color shaded = _evalCelRamp(ramp, nDotL, baseCol);
        if (col != null) {
          final cr = ((col[i0 * 3] + col[i1 * 3] + col[i2 * 3]) / 3.0).clamp(0.28, 1.15);
          final cg = ((col[i0 * 3 + 1] + col[i1 * 3 + 1] + col[i2 * 3 + 1]) / 3.0).clamp(0.28, 1.15);
          final cb = ((col[i0 * 3 + 2] + col[i1 * 3 + 2] + col[i2 * 3 + 2]) / 3.0).clamp(0.28, 1.15);
          shaded = Color.fromARGB(
            255,
            (shaded.r * 255 * cr).round().clamp(0, 255),
            (shaded.g * 255 * cg).round().clamp(0, 255),
            (shaded.b * 255 * cb).round().clamp(0, 255),
          );
        }

        final avgDepth = (depthZ[i0] + depthZ[i1] + depthZ[i2]) / 3.0;
        targetList.add(
          _TriBatchItem(
            depth: avgDepth,
            x0: screenX[i0],
            y0: screenY[i0],
            x1: screenX[i1],
            y1: screenY[i1],
            x2: screenX[i2],
            y2: screenY[i2],
            u0: uvs.isNotEmpty ? uvs[i0 * 2] : 0,
            v0: uvs.isNotEmpty ? uvs[i0 * 2 + 1] : 0,
            u1: uvs.isNotEmpty ? uvs[i1 * 2] : 0,
            v1: uvs.isNotEmpty ? uvs[i1 * 2 + 1] : 0,
            u2: uvs.isNotEmpty ? uvs[i2 * 2] : 0,
            v2: uvs.isNotEmpty ? uvs[i2 * 2 + 1] : 0,
            color: shaded.toARGB32(),
          ),
        );
      }
    }

    // Draw wood first, sorted back-to-front via a single batched ui.Vertices call.
    if (barkTriangles.isNotEmpty) {
      barkTriangles.sort((a, b) => b.depth.compareTo(a.depth));
      _drawColoredBatch(canvas, barkTriangles);
    }

    // Draw leaf cards using the real embedded PNG leaf cutout texture when present.
    if (leafTriangles.isNotEmpty) {
      leafTriangles.sort((a, b) => b.depth.compareTo(a.depth));
      final atlas = inst.asset.leafAtlasImage;
      if (atlas != null) {
        _drawTexturedLeafBatch(canvas, leafTriangles, atlas);
      } else {
        _drawColoredBatch(canvas, leafTriangles);
      }
    }
  }

  static Color _evalCelRamp(List<GlbCelStop> ramp, double nDotL, Color fallback) {
    if (ramp.isEmpty) {
      final lit = 0.42 + nDotL * 0.58;
      return Color.fromARGB(
        255,
        (fallback.r * 255 * lit).round().clamp(0, 255),
        (fallback.g * 255 * lit).round().clamp(0, 255),
        (fallback.b * 255 * lit).round().clamp(0, 255),
      );
    }
    var chosen = ramp.first.color;
    for (final stop in ramp) {
      if (nDotL >= stop.threshold * 0.72) {
        chosen = stop.color;
      }
    }
    return chosen;
  }

  static void _drawColoredBatch(Canvas canvas, List<_TriBatchItem> tris) {
    final pos = Float32List(tris.length * 6);
    final colors = Int32List(tris.length * 3);
    for (int i = 0; i < tris.length; i++) {
      final t = tris[i];
      final p = i * 6;
      pos[p] = t.x0;
      pos[p + 1] = t.y0;
      pos[p + 2] = t.x1;
      pos[p + 3] = t.y1;
      pos[p + 4] = t.x2;
      pos[p + 5] = t.y2;
      final c = i * 3;
      colors[c] = t.color;
      colors[c + 1] = t.color;
      colors[c + 2] = t.color;
    }
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, pos, colors: colors),
      BlendMode.srcOver,
      Paint(),
    );
  }

  static void _drawTexturedLeafBatch(
    Canvas canvas,
    List<_TriBatchItem> tris,
    ui.Image atlas,
  ) {
    final w = atlas.width.toDouble();
    final h = atlas.height.toDouble();
    final pos = Float32List(tris.length * 6);
    final tex = Float32List(tris.length * 6);
    final colors = Int32List(tris.length * 3);
    for (int i = 0; i < tris.length; i++) {
      final t = tris[i];
      final p = i * 6;
      pos[p] = t.x0;
      pos[p + 1] = t.y0;
      pos[p + 2] = t.x1;
      pos[p + 3] = t.y1;
      pos[p + 4] = t.x2;
      pos[p + 5] = t.y2;
      tex[p] = t.u0 * w;
      tex[p + 1] = (1.0 - t.v0) * h;
      tex[p + 2] = t.u1 * w;
      tex[p + 3] = (1.0 - t.v1) * h;
      tex[p + 4] = t.u2 * w;
      tex[p + 5] = (1.0 - t.v2) * h;
      final c = i * 3;
      colors[c] = t.color;
      colors[c + 1] = t.color;
      colors[c + 2] = t.color;
    }
    final shader = ui.ImageShader(
      atlas,
      TileMode.clamp,
      TileMode.clamp,
      Float64List.fromList(const [
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1,
      ]),
    );
    canvas.drawVertices(
      ui.Vertices.raw(
        ui.VertexMode.triangles,
        pos,
        textureCoordinates: tex,
        colors: colors,
      ),
      BlendMode.modulate,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _GlbScenePainter oldDelegate) =>
      oldDelegate.cameraYaw != cameraYaw ||
      oldDelegate.cameraPitch != cameraPitch ||
      oldDelegate.cameraDistance != cameraDistance ||
      oldDelegate.instances != instances ||
      oldDelegate.islandRadius != islandRadius;
}

class _TriBatchItem {
  const _TriBatchItem({
    required this.depth,
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.u0,
    required this.v0,
    required this.u1,
    required this.v1,
    required this.u2,
    required this.v2,
    required this.color,
  });

  final double depth;
  final double x0, y0, x1, y1, x2, y2;
  final double u0, v0, u1, v1, u2, v2;
  final int color;
}
