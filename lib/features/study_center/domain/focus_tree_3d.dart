import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'focus_forest_port.dart';

/// Immutable 3D vector used by the pure-Dart procedural tree & forest renderer.
@immutable
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  Vec3 rotateY(double angle) {
    final c = math.cos(angle);
    final s = math.sin(angle);
    return Vec3(x * c + z * s, y, -x * s + z * c);
  }

  Vec3 rotateX(double angle) {
    final c = math.cos(angle);
    final s = math.sin(angle);
    return Vec3(x, y * c - z * s, y * s + z * c);
  }

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final len = length;
    if (len < 1e-6) return const Vec3(0, 1, 0);
    return Vec3(x / len, y / len, z / len);
  }
}

enum TreeSpecies {
  oak('Oak'),
  pine('Pine'),
  cypress('Cypress'),
  willow('Willow');

  const TreeSpecies(this.label);

  final String label;

  static TreeSpecies fromSeed(int seed) =>
      TreeSpecies.values[seed.abs() % TreeSpecies.values.length];
}

@immutable
class TreeBranch3D {
  const TreeBranch3D({
    required this.start,
    required this.end,
    required this.radiusStart,
    required this.radiusEnd,
    required this.depth,
    required this.color,
  });

  final Vec3 start;
  final Vec3 end;
  final double radiusStart;
  final double radiusEnd;
  final int depth;
  final Color color;
}

@immutable
class TreeLeafCluster3D {
  const TreeLeafCluster3D({
    required this.center,
    required this.radius,
    required this.color,
    required this.normal,
    required this.swayWeight,
    this.isHighlight = false,
  });

  final Vec3 center;
  final double radius;
  final Color color;
  final Vec3 normal;
  final double swayWeight;
  final bool isHighlight;
}

@immutable
class ProceduralTree3D {
  const ProceduralTree3D({
    required this.species,
    required this.growth,
    required this.height,
    required this.canopyRadius,
    required this.branches,
    required this.clusters,
    required this.accentColor,
    required this.showGlowSeed,
  });

  final TreeSpecies species;
  final double growth;
  final double height;
  final double canopyRadius;
  final List<TreeBranch3D> branches;
  final List<TreeLeafCluster3D> clusters;
  final Color accentColor;
  final bool showGlowSeed;
}

@immutable
class PlacedForestTree3D {
  const PlacedForestTree3D({
    required this.snapshot,
    required this.position,
    required this.geometry,
  });

  final ForestTreeSnapshot snapshot;
  final Vec3 position;
  final ProceduralTree3D geometry;
}

/// Deterministic PRNG using FNV-1a string hash + Mulberry32-style mixing.
int stableTreeSeed(String id) {
  var hash = 0x811c9dc5;
  for (int i = 0; i < id.length; i++) {
    hash ^= id.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 42 : hash;
}

class _Rng {
  _Rng(int seed) : _state = seed & 0x7fffffff;

  int _state;

  double next() {
    _state = (_state * 1103515245 + 12345) & 0x7fffffff;
    return _state / 0x7fffffff;
  }

  double range(double min, double max) => min + (max - min) * next();
}

/// Converts a study duration (seconds) into continuous growth factor `0.06..1.0`.
double growthFactorForSeconds(int seconds, {int targetSeconds = 2 * 3600}) {
  if (seconds <= 0) return 0.06;
  final ratio = seconds / (targetSeconds <= 0 ? 7200 : targetSeconds);
  return (0.08 + 0.92 * math.pow(ratio.clamp(0.0, 1.0), 0.68)).clamp(0.08, 1.0);
}

/// Procedural generator creating rich 3D-shaded tree geometry that grows
/// smoothly from a glowing seed sprout up to an ancient branching tree.
final class Tree3DGenerator {
  Tree3DGenerator._();

  static const Color _barkDark = Color(0xFF3E3028);
  static const Color _barkLight = Color(0xFF5D483A);

  static ProceduralTree3D build({
    required String seedKey,
    required double growth,
    required Color accentColor,
    TreeSpecies? speciesOverride,
    double scale = 1.0,
  }) {
    final g = growth.clamp(0.04, 1.0);
    final seed = stableTreeSeed(seedKey);
    final rng = _Rng(seed);
    final species = speciesOverride ?? TreeSpecies.fromSeed(seed);

    // Rich dark-forest foliage palette gently tinted by the subject accent color.
    final baseGreen = switch (species) {
      TreeSpecies.oak => Color.lerp(const Color(0xFF2B8C68), accentColor, 0.24)!,
      TreeSpecies.pine => Color.lerp(const Color(0xFF1F6E61), accentColor, 0.20)!,
      TreeSpecies.cypress => Color.lerp(const Color(0xFF2A7B73), accentColor, 0.28)!,
      TreeSpecies.willow => Color.lerp(const Color(0xFF389C82), accentColor, 0.34)!,
    };
    final deepShade = Color.lerp(baseGreen, const Color(0xFF0E2924), 0.55)!;
    final brightCrown = Color.lerp(baseGreen, const Color(0xFF8EF0D6), 0.36)!;

    final branches = <TreeBranch3D>[];
    final clusters = <TreeLeafCluster3D>[];

    final maxHeight = switch (species) {
      TreeSpecies.oak => 118.0,
      TreeSpecies.pine => 136.0,
      TreeSpecies.cypress => 148.0,
      TreeSpecies.willow => 116.0,
    } * scale;

    final height = (14.0 + (maxHeight - 14.0) * math.pow(g, 0.85)).toDouble();

    // Very early seedling stage: curved twin leaves + subtle glowing core.
    if (g < 0.20) {
      final stemTop = Vec3(rng.range(-2, 2) * scale, height * 0.9, rng.range(-2, 2) * scale);
      branches.add(
        TreeBranch3D(
          start: const Vec3(0, 0, 0),
          end: stemTop,
          radiusStart: (2.6 + g * 8) * scale,
          radiusEnd: 1.4 * scale,
          depth: 0,
          color: Color.lerp(_barkLight, baseGreen, 0.55)!,
        ),
      );
      final leafSize = (6.0 + g * 28.0) * scale;
      clusters.add(
        TreeLeafCluster3D(
          center: stemTop + Vec3(-leafSize * 0.8, leafSize * 0.25, 0),
          radius: leafSize,
          color: brightCrown,
          normal: const Vec3(-0.6, 0.7, 0.2).normalized(),
          swayWeight: 1.0,
          isHighlight: true,
        ),
      );
      clusters.add(
        TreeLeafCluster3D(
          center: stemTop + Vec3(leafSize * 0.8, leafSize * 0.2, 0.3),
          radius: leafSize * 0.92,
          color: baseGreen,
          normal: const Vec3(0.6, 0.7, -0.2).normalized(),
          swayWeight: 1.0,
        ),
      );
      return ProceduralTree3D(
        species: species,
        growth: g,
        height: height,
        canopyRadius: leafSize * 1.8,
        branches: branches,
        clusters: clusters,
        accentColor: accentColor,
        showGlowSeed: true,
      );
    }

    // Root buttress flares as the tree matures.
    if (g > 0.38) {
      final rootCount = g > 0.7 ? 4 : 3;
      final rootBaseR = (4.5 + g * 6.5) * scale;
      for (int i = 0; i < rootCount; i++) {
        final a = (2 * math.pi * i / rootCount) + rng.range(-0.25, 0.25);
        branches.add(
          TreeBranch3D(
            start: Vec3(0, (8 + g * 10) * scale, 0),
            end: Vec3(
              math.cos(a) * rootBaseR * 1.9,
              0,
              math.sin(a) * rootBaseR * 1.9,
            ),
            radiusStart: rootBaseR * 0.58,
            radiusEnd: rootBaseR * 0.24,
            depth: 0,
            color: _barkDark,
          ),
        );
      }
    }

    final trunkBaseR = (3.6 + g * 7.8) * scale;

    switch (species) {
      case TreeSpecies.pine:
        _buildPine(
          height: height,
          trunkBaseR: trunkBaseR,
          g: g,
          scale: scale,
          rng: rng,
          branches: branches,
          clusters: clusters,
          deepShade: deepShade,
          baseGreen: baseGreen,
          brightCrown: brightCrown,
        );
      case TreeSpecies.cypress:
        _buildCypress(
          height: height,
          trunkBaseR: trunkBaseR,
          g: g,
          scale: scale,
          rng: rng,
          branches: branches,
          clusters: clusters,
          deepShade: deepShade,
          baseGreen: baseGreen,
          brightCrown: brightCrown,
        );
      case TreeSpecies.oak:
      case TreeSpecies.willow:
        _buildBranchingTree(
          species: species,
          height: height,
          trunkBaseR: trunkBaseR,
          g: g,
          scale: scale,
          rng: rng,
          branches: branches,
          clusters: clusters,
          deepShade: deepShade,
          baseGreen: baseGreen,
          brightCrown: brightCrown,
        );
    }

    var maxR = 16.0 * scale;
    for (final c in clusters) {
      final horiz = math.sqrt(c.center.x * c.center.x + c.center.z * c.center.z) + c.radius;
      if (horiz > maxR) maxR = horiz;
    }

    return ProceduralTree3D(
      species: species,
      growth: g,
      height: height,
      canopyRadius: maxR,
      branches: branches,
      clusters: clusters,
      accentColor: accentColor,
      showGlowSeed: g < 0.35,
    );
  }

  static void _buildPine({
    required double height,
    required double trunkBaseR,
    required double g,
    required double scale,
    required _Rng rng,
    required List<TreeBranch3D> branches,
    required List<TreeLeafCluster3D> clusters,
    required Color deepShade,
    required Color baseGreen,
    required Color brightCrown,
  }) {
    final trunkTop = Vec3(rng.range(-3, 3) * scale, height * 0.92, rng.range(-3, 3) * scale);
    branches.add(
      TreeBranch3D(
        start: const Vec3(0, 0, 0),
        end: trunkTop,
        radiusStart: trunkBaseR,
        radiusEnd: trunkBaseR * 0.22,
        depth: 0,
        color: _barkDark,
      ),
    );

    final tiers = (2 + (g * 4.5)).round();
    const startFrac = 0.28;
    for (int t = 0; t < tiers; t++) {
      final frac = t / math.max(1, tiers - 1);
      final y = height * (startFrac + frac * 0.64);
      final tierRadius = (36.0 * (1.0 - frac * 0.72) * (0.45 + 0.55 * g)) * scale;
      final puffs = (5 + (1 - frac) * 4).round();
      for (int i = 0; i < puffs; i++) {
        final angle = (2 * math.pi * i / puffs) + t * 0.55 + rng.range(-0.18, 0.18);
        final r = tierRadius * rng.range(0.65, 1.0);
        final pt = Vec3(math.cos(angle) * r, y + rng.range(-3, 3) * scale, math.sin(angle) * r);
        branches.add(
          TreeBranch3D(
            start: Vec3(0, y + 4 * scale, 0),
            end: pt,
            radiusStart: trunkBaseR * 0.28 * (1 - frac * 0.4),
            radiusEnd: 1.0 * scale,
            depth: 1,
            color: _barkLight,
          ),
        );
        final puffR = (9.5 + (1 - frac) * 9.0) * (0.5 + 0.5 * g) * scale;
        clusters.add(
          TreeLeafCluster3D(
            center: pt,
            radius: puffR,
            color: Color.lerp(deepShade, frac > 0.65 ? brightCrown : baseGreen, 0.35 + frac * 0.55)!,
            normal: Vec3(math.cos(angle) * 0.5, 0.75, math.sin(angle) * 0.5).normalized(),
            swayWeight: 0.3 + frac * 0.7,
            isHighlight: frac > 0.7,
          ),
        );
      }
    }
    // Spire crown
    clusters.add(
      TreeLeafCluster3D(
        center: Vec3(0, height, 0),
        radius: (8.5 * (0.5 + 0.5 * g)) * scale,
        color: brightCrown,
        normal: const Vec3(0, 1, 0),
        swayWeight: 1.0,
        isHighlight: true,
      ),
    );
  }

  static void _buildCypress({
    required double height,
    required double trunkBaseR,
    required double g,
    required double scale,
    required _Rng rng,
    required List<TreeBranch3D> branches,
    required List<TreeLeafCluster3D> clusters,
    required Color deepShade,
    required Color baseGreen,
    required Color brightCrown,
  }) {
    branches.add(
      TreeBranch3D(
        start: const Vec3(0, 0, 0),
        end: Vec3(0, height * 0.88, 0),
        radiusStart: trunkBaseR * 0.85,
        radiusEnd: trunkBaseR * 0.2,
        depth: 0,
        color: _barkDark,
      ),
    );
    final rings = (5 + g * 5).round();
    for (int i = 0; i < rings; i++) {
      final frac = i / math.max(1, rings - 1);
      final y = height * (0.20 + frac * 0.76);
      final profile = math.sin(frac * math.pi * 0.92 + 0.15);
      final ringR = (17.0 * profile * (0.45 + 0.55 * g)) * scale;
      final count = frac > 0.8 ? 3 : 5;
      for (int j = 0; j < count; j++) {
        final a = (2 * math.pi * j / count) + i * 0.65;
        final c = Vec3(math.cos(a) * ringR * 0.65, y, math.sin(a) * ringR * 0.65);
        clusters.add(
          TreeLeafCluster3D(
            center: c,
            radius: (9.0 + profile * 9.5) * (0.5 + 0.5 * g) * scale,
            color: Color.lerp(deepShade, frac > 0.6 ? brightCrown : baseGreen, 0.3 + frac * 0.6)!,
            normal: Vec3(math.cos(a) * 0.6, 0.65, math.sin(a) * 0.6).normalized(),
            swayWeight: 0.2 + frac * 0.85,
            isHighlight: frac > 0.75,
          ),
        );
      }
    }
  }

  static void _buildBranchingTree({
    required TreeSpecies species,
    required double height,
    required double trunkBaseR,
    required double g,
    required double scale,
    required _Rng rng,
    required List<TreeBranch3D> branches,
    required List<TreeLeafCluster3D> clusters,
    required Color deepShade,
    required Color baseGreen,
    required Color brightCrown,
  }) {
    final trunkMid = Vec3(rng.range(-4, 4) * scale, height * 0.30, rng.range(-4, 4) * scale);
    final trunkSplit = Vec3(
      trunkMid.x + rng.range(-5, 5) * scale,
      height * (species == TreeSpecies.willow ? 0.52 : 0.46),
      trunkMid.z + rng.range(-5, 5) * scale,
    );

    branches.add(
      TreeBranch3D(
        start: const Vec3(0, 0, 0),
        end: trunkMid,
        radiusStart: trunkBaseR,
        radiusEnd: trunkBaseR * 0.76,
        depth: 0,
        color: _barkDark,
      ),
    );
    branches.add(
      TreeBranch3D(
        start: trunkMid,
        end: trunkSplit,
        radiusStart: trunkBaseR * 0.76,
        radiusEnd: trunkBaseR * 0.54,
        depth: 0,
        color: _barkLight,
      ),
    );

    final primaryCount = (3 + g * 3.2).round();
    final spread = (species == TreeSpecies.willow ? 46.0 : 40.0) * (0.45 + 0.55 * g) * scale;

    for (int i = 0; i < primaryCount; i++) {
      final yaw = (2 * math.pi * i / primaryCount) + rng.range(-0.28, 0.28);
      final len = spread * rng.range(0.75, 1.1);
      final lift = (species == TreeSpecies.willow ? 0.65 : 0.92) * height * rng.range(0.28, 0.44);
      final end = trunkSplit + Vec3(math.cos(yaw) * len, lift, math.sin(yaw) * len);

      branches.add(
        TreeBranch3D(
          start: trunkSplit,
          end: end,
          radiusStart: trunkBaseR * 0.48,
          radiusEnd: trunkBaseR * 0.20,
          depth: 1,
          color: _barkLight,
        ),
      );

      // Foliage on primary tip
      final rMain = (15.0 + g * 14.0) * scale * rng.range(0.82, 1.15);
      clusters.add(
        TreeLeafCluster3D(
          center: end,
          radius: rMain,
          color: Color.lerp(deepShade, baseGreen, rng.range(0.45, 0.9))!,
          normal: (end - trunkSplit).normalized(),
          swayWeight: 0.65,
        ),
      );

      // Secondary sub-branches as growth matures
      if (g > 0.42) {
        final subCount = g > 0.74 ? 3 : 2;
        for (int s = 0; s < subCount; s++) {
          final syaw = yaw + rng.range(-0.75, 0.75);
          final slen = len * rng.range(0.42, 0.65);
          final sLift = species == TreeSpecies.willow
              ? -rng.range(4, 18) * scale
              : rng.range(6, 22) * scale;
          final send = end + Vec3(math.cos(syaw) * slen, sLift, math.sin(syaw) * slen);
          branches.add(
            TreeBranch3D(
              start: end,
              end: send,
              radiusStart: trunkBaseR * 0.20,
              radiusEnd: 1.1 * scale,
              depth: 2,
              color: _barkLight,
            ),
          );
          final isTop = send.y > height * 0.72;
          clusters.add(
            TreeLeafCluster3D(
              center: send,
              radius: rMain * rng.range(0.62, 0.88),
              color: isTop
                  ? Color.lerp(baseGreen, brightCrown, rng.range(0.35, 0.8))!
                  : Color.lerp(deepShade, baseGreen, rng.range(0.25, 0.85))!,
              normal: (send - trunkSplit).normalized(),
              swayWeight: 0.92,
              isHighlight: isTop,
            ),
          );
        }
      }
    }

    // Lush central crown clusters to give full 3D silhouette
    final crownCenter = Vec3(trunkSplit.x, height * 0.84, trunkSplit.z);
    clusters.add(
      TreeLeafCluster3D(
        center: crownCenter,
        radius: (18.0 + g * 18.0) * scale,
        color: Color.lerp(baseGreen, brightCrown, 0.6)!,
        normal: const Vec3(0, 1, 0),
        swayWeight: 0.85,
        isHighlight: true,
      ),
    );
    if (g > 0.55) {
      clusters.add(
        TreeLeafCluster3D(
          center: crownCenter + Vec3(8 * scale, 10 * scale, -6 * scale),
          radius: (13.0 + g * 12.0) * scale,
          color: brightCrown,
          normal: const Vec3(0.3, 0.9, -0.2).normalized(),
          swayWeight: 1.0,
          isHighlight: true,
        ),
      );
    }
  }

  /// Places all forest trees along a golden-angle spiral so every session has
  /// breathing room across a 3D island layout.
  static List<PlacedForestTree3D> layoutForest(
    List<ForestTreeSnapshot> snapshots, {
    int maxVisibleTrees = 36,
  }) {
    final visible = snapshots.length > maxVisibleTrees
        ? snapshots.sublist(0, maxVisibleTrees)
        : snapshots;
    if (visible.isEmpty) return const [];

    const goldenAngle = 2.399963229728653;
    final placed = <PlacedForestTree3D>[];

    for (int i = 0; i < visible.length; i++) {
      final snap = visible[i];
      final radius = i == 0 ? 0.0 : 54.0 * math.sqrt(i.toDouble());
      final angle = i * goldenAngle;
      final x = math.cos(angle) * radius;
      final z = math.sin(angle) * radius;
      // Subtle terrain hill elevation
      final y = math.sin(x * 0.015) * 4.0 + math.cos(z * 0.015) * 4.0;

      final g = growthFactorForSeconds(snap.studySeconds);
      final accent = _parseHex(snap.colorHex);
      final geom = build(
        seedKey: snap.sessionId,
        growth: g,
        accentColor: accent,
        scale: 0.72,
      );

      placed.add(
        PlacedForestTree3D(
          snapshot: snap,
          position: Vec3(x, y, z),
          geometry: geom,
        ),
      );
    }

    return placed;
  }

  static Color _parseHex(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final val = int.tryParse('FF$cleaned', radix: 16);
      if (val != null) return Color(val);
    }
    return const Color(0xFF6E72EE);
  }
}
