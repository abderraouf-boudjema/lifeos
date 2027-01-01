import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'focus_tree_3d.dart';

/// Tree species inspired by **MikeFernandez-Pro/just-a-simple-tree** (MIT
/// License, Copyright (c) 2026 Mike Fernandez).
///
/// Each species pairs crisp 3-band anime cel-shaded foliage palettes derived
/// from `themes.js` (spring, blossom, autumn, night, frost) with procedural
/// Mulberry32 branching tuned for LifeOS's dark charcoal canvas.
enum ForestStyleSpecies {
  pine(
    'Pine',
    Color(0xFF245370),
    Color(0xFF2D707C),
    Color(0xFF3B878C),
    Color(0xFF74DEC4),
  ),
  oak(
    'Oak',
    Color(0xFF4EA276),
    Color(0xFF7CE077),
    Color(0xFFD7F08C),
    null,
  ),
  sakura(
    'Sakura',
    Color(0xFFD9789B),
    Color(0xFFFF94B6),
    Color(0xFFFFADCE),
    Color(0xFFFFD8E8),
  ),
  maple(
    'Maple',
    Color(0xFFFF7E38),
    Color(0xFFFFAE00),
    Color(0xFFF5E26B),
    Color(0xFFFFE1A0),
  ),
  cypress(
    'Cypress',
    Color(0xFF1C5F5B),
    Color(0xFF2FA392),
    Color(0xFF7FD9B8),
    null,
  ),
  wisteria(
    'Spirit',
    Color(0xFF5B3F5E),
    Color(0xFF7D63DB),
    Color(0xFF8EE3F5),
    Color(0xFFB7DFFF),
  );

  const ForestStyleSpecies(
    this.label,
    this.shadeColor,
    this.midColor,
    this.lightColor,
    this.petalColor,
  );

  final String label;
  final Color shadeColor;
  final Color midColor;
  final Color lightColor;
  final Color? petalColor;

  static ForestStyleSpecies fromSeed(int seed) =>
      ForestStyleSpecies.values[seed.abs() % ForestStyleSpecies.values.length];

  static ForestStyleSpecies forSessionId(String sessionId) =>
      fromSeed(stableTreeSeed(sessionId));
}

/// Pure-Dart Mulberry32 deterministic PRNG ported from
/// `MikeFernandez-Pro/just-a-simple-tree` (`wood.js`).
class _Mulberry32 {
  _Mulberry32(int seed) : _a = seed & 0xFFFFFFFF;

  int _a;

  double next() {
    _a = (_a + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _imul(_a ^ (_a >>> 15), 1 | _a);
    t = (t + _imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296.0;
  }

  static int _imul(int a, int b) {
    final aHi = (a >>> 16) & 0xFFFF;
    final aLo = a & 0xFFFF;
    final bHi = (b >>> 16) & 0xFFFF;
    final bLo = b & 0xFFFF;
    return ((aLo * bLo) + (((aHi * bLo + aLo * bHi) & 0xFFFF) << 16)) &
        0xFFFFFFFF;
  }

  double range(double min, double max) => min + (max - min) * next();
}

/// A single tapered crooked wood segment produced by the procedural oak rules.
class _WoodSeg {
  const _WoodSeg({
    required this.a,
    required this.b,
    required this.rA,
    required this.rB,
  });

  final Offset a;
  final Offset b;
  final double rA;
  final double rB;
}

/// A foliage clump position at a branch tip or free twig end.
class _ClumpSpot {
  const _ClumpSpot({
    required this.center,
    required this.radius,
    required this.birth,
  });

  final Offset center;
  final double radius;
  final double birth;
}

/// Procedural tree & forest painter adapted from
/// **MikeFernandez-Pro/just-a-simple-tree** (MIT License, Copyright (c) 2026
/// Mike Fernandez).
///
/// Uses:
/// - **Oak branching rules** (`oak.js`): short flared trunk splitting into
///   crooked recursive limbs with `SEGMENTS = 4`, `LENGTH_FALLOFF = 0.7`,
///   `THICKNESS_FALLOFF = 0.7`, `TAPER = 0.6`, `UP_PULL = 0.06`, and
///   `TIP_CLUMP = 0.6`.
/// - **3-band hard-edged anime cel shading** (`shading.js` + `themes.js`):
///   every foliage cluster and wood limb renders distinct shadow, mid, and
///   sunlit colour bands tinted toward a top-left directional sun.
/// - **Falling leaves / petals** (`falling-leaves.js`) drifting gently on the
///   breeze.
final class ForestStylePainter {
  ForestStylePainter._();

  // Oak shape rules from `oak.js`.
  static const int _oakSegments = 4;
  static const double _lengthFalloff = 0.7;
  static const double _thicknessFalloff = 0.7;
  static const double _taper = 0.6;
  static const double _upPull = 0.06;
  static const double _tipClump = 0.6;

  // Cel-shaded 3-band wood palettes from `themes.js`.
  static const Color _woodNightDark = Color(0xFF252A32);
  static const Color _woodNightMid = Color(0xFF3B414F);
  static const Color _woodNightLight = Color(0xFF4D5666);

  static const Color _woodSpringDark = Color(0xFF6B5C6A);
  static const Color _woodSpringMid = Color(0xFF8A796A);
  static const Color _woodSpringLight = Color(0xFFB4A088);

  static const Color _woodAutumnDark = Color(0xFF664436);
  static const Color _woodAutumnMid = Color(0xFF805F4D);
  static const Color _woodAutumnLight = Color(0xFF9E8371);

  static const Color _woodBlossomDark = Color(0xFF7B8098);
  static const Color _woodBlossomMid = Color(0xFFA7A0BC);
  static const Color _woodBlossomLight = Color(0xFFC1C8EC);

  static ({Color dark, Color mid, Color light}) _woodPalette(
    ForestStyleSpecies species,
  ) =>
      switch (species) {
        ForestStyleSpecies.sakura => (
            dark: _woodBlossomDark,
            mid: _woodBlossomMid,
            light: _woodBlossomLight,
          ),
        ForestStyleSpecies.maple => (
            dark: _woodAutumnDark,
            mid: _woodAutumnMid,
            light: _woodAutumnLight,
          ),
        ForestStyleSpecies.pine ||
        ForestStyleSpecies.cypress ||
        ForestStyleSpecies.wisteria => (
            dark: _woodNightDark,
            mid: _woodNightMid,
            light: _woodNightLight,
          ),
        ForestStyleSpecies.oak => (
            dark: _woodSpringDark,
            mid: _woodSpringMid,
            light: _woodSpringLight,
          ),
      };

  /// Draws a single stylized procedural tree anchored at [base] with height
  /// driven by [growth] (`0.06..1.0`) and [scale] (`1.0` ≈ 135px full height).
  static void drawTree(
    Canvas canvas, {
    required Offset base,
    required ForestStyleSpecies species,
    required double growth,
    required double scale,
    required double sway,
    required double phase,
    required int seed,
    bool showDecorations = true,
  }) {
    final g = growth.clamp(0.06, 1.0);
    final wood = _woodPalette(species);

    canvas.save();
    canvas.translate(base.dx, base.dy);

    // Subtle ground contact shadow matching `themes.js` night shadow darkness.
    final shW = (18 + 38 * g) * scale;
    final shH = shW * 0.26;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(5 * scale, 2 * scale),
        width: shW * 2,
        height: shH * 2,
      ),
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: 0.44)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4.5 * scale),
    );

    // Gentle wind pivot from trunk base.
    canvas.rotate(sway * (0.42 + 0.58 * g));

    if (g < 0.19) {
      _drawSprout(canvas, species: species, g: g, scale: scale);
      canvas.restore();
      return;
    }

    switch (species) {
      case ForestStyleSpecies.oak:
      case ForestStyleSpecies.sakura:
      case ForestStyleSpecies.maple:
        _drawProceduralOak(
          canvas,
          species: species,
          wood: wood,
          g: g,
          scale: scale,
          seed: seed,
          phase: phase,
          showDeco: showDecorations,
        );
      case ForestStyleSpecies.pine:
        _drawCelPine(
          canvas,
          species: species,
          wood: wood,
          g: g,
          scale: scale,
          seed: seed,
          showDeco: showDecorations,
        );
      case ForestStyleSpecies.cypress:
        _drawCelCypress(
          canvas,
          species: species,
          wood: wood,
          g: g,
          scale: scale,
          seed: seed,
        );
      case ForestStyleSpecies.wisteria:
        _drawCelWillow(
          canvas,
          species: species,
          wood: wood,
          g: g,
          scale: scale,
          seed: seed,
          phase: phase,
        );
    }

    // Drifting anime-style falling leaves/petals (`falling-leaves.js`).
    if (showDecorations && g > 0.52) {
      final leafColor = species.petalColor ?? species.lightColor;
      final count = g > 0.85 ? 6 : 3;
      for (int i = 0; i < count; i++) {
        final t = (phase + i * (1.0 / count)) % 1.0;
        final px = math.sin(t * math.pi * 2 + i * 1.9 + seed) * (36 * scale) +
            (i - 2.5) * 9 * scale;
        final py = (-92 * g + t * 88 * g) * scale;
        final alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.82;
        canvas.save();
        canvas.translate(px, py);
        canvas.rotate(t * math.pi * 3.2 + i * 0.7);
        final leaf = Path()
          ..moveTo(-3.2 * scale, 0)
          ..quadraticBezierTo(0, -2.4 * scale, 3.2 * scale, 0)
          ..quadraticBezierTo(0, 2.4 * scale, -3.2 * scale, 0)
          ..close();
        canvas.drawPath(
          leaf,
          Paint()..color = leafColor.withValues(alpha: alpha),
        );
        canvas.restore();
      }
    }

    canvas.restore();
  }

  /// Early sprouting seedling with crisp cel-shaded twin cotyledon leaves.
  static void _drawSprout(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required double g,
    required double scale,
  }) {
    final t = ((g - 0.04) / 0.15).clamp(0.0, 1.0);
    final stemH = (16 + 24 * t) * scale;
    final stem = Path()
      ..moveTo(-2.6 * scale, 0)
      ..quadraticBezierTo(-1.2 * scale, -stemH * 0.5, 0, -stemH)
      ..quadraticBezierTo(1.2 * scale, -stemH * 0.5, 2.6 * scale, 0)
      ..close();
    canvas.drawPath(stem, Paint()..color = species.shadeColor);
    canvas.drawPath(
      Path()
        ..moveTo(-2.2 * scale, 0)
        ..quadraticBezierTo(-0.9 * scale, -stemH * 0.5, -0.2 * scale, -stemH)
        ..lineTo(0.4 * scale, -stemH)
        ..lineTo(-0.4 * scale, 0)
        ..close(),
      Paint()..color = species.midColor,
    );

    void drawLeaf(double side, double sizeFactor, double tilt) {
      final lw = (11 + 13 * t) * sizeFactor * scale;
      final lh = lw * 0.58;
      canvas.save();
      canvas.translate(side * 1.4 * scale, -stemH + 2 * scale);
      canvas.rotate(tilt);
      final leaf = Path()
        ..moveTo(0, 0)
        ..cubicTo(
          side * lw * 0.45,
          -lh * 1.15,
          side * lw * 1.05,
          -lh * 0.65,
          side * lw,
          -lh * 0.12,
        )
        ..cubicTo(
          side * lw * 0.72,
          lh * 0.35,
          side * lw * 0.22,
          lh * 0.22,
          0,
          0,
        )
        ..close();
      canvas.drawPath(leaf, Paint()..color = species.shadeColor);
      canvas.save();
      canvas.clipPath(leaf);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(side * lw * 0.42, -lh * 0.35),
          width: lw * 1.15,
          height: lh * 1.1,
        ),
        Paint()..color = species.midColor,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(side * lw * 0.35, -lh * 0.62),
          width: lw * 0.65,
          height: lh * 0.55,
        ),
        Paint()..color = species.lightColor,
      );
      canvas.restore();
      canvas.restore();
    }

    drawLeaf(-1, 1.0, -0.35);
    drawLeaf(1, 0.88, 0.42);
  }

  /// Procedural oak architecture ported from `oak.js`:
  /// short flared trunk splitting low into crooked recursive limbs ending in
  /// 3-band anime cel-shaded leaf clumps.
  static void _drawProceduralOak(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required ({Color dark, Color mid, Color light}) wood,
    required double g,
    required double scale,
    required int seed,
    required double phase,
    required bool showDeco,
  }) {
    final rng = _Mulberry32(seed);
    final leafRng = _Mulberry32(seed ^ 0x51A7F3);

    final segs = <_WoodSeg>[];
    final clumps = <_ClumpSpot>[];

    // Character variation matching `oak.js` `character(params)`.
    final size = (38 + 44 * g) * scale * (0.90 + rng.next() * 0.20);
    final lean = (rng.next() - 0.5) * 0.16;
    final splitHeight = 0.52 + rng.next() * 0.18;
    final crookedness = 0.14 + rng.next() * 0.12;
    final spread = 0.58 + rng.next() * 0.24;
    final mainLimbs = g < 0.42 ? 2 : (g < 0.72 ? 3 : 4);
    final maxDepth = g < 0.38 ? 1 : 2;
    final trunkLength = size * splitHeight;
    final trunkRadius = (4.2 + 5.8 * g) * scale;

    List<Offset> growBranch(
      Offset start,
      double angle,
      double length,
      double radius,
      int depth,
      double fromDist,
    ) {
      final pts = <Offset>[start];
      final radii = <double>[radius];
      var cur = start;
      var dir = angle;
      final segLen = length / _oakSegments;

      for (int i = 1; i <= _oakSegments; i++) {
        // Gentle kink + upward phototropism (`UP_PULL = 0.06` in `oak.js`).
        dir += (rng.next() - 0.5) * crookedness * 1.45;
        const upAngle = -math.pi / 2;
        dir += (upAngle - dir) * _upPull * 2.2;
        final next = cur + Offset(math.cos(dir) * segLen, math.sin(dir) * segLen);
        final rNext = radius * (1.0 - (1.0 - _taper) * (i / _oakSegments));
        segs.add(_WoodSeg(a: cur, b: next, rA: radii.last, rB: rNext));
        pts.add(next);
        radii.add(rNext);
        cur = next;
      }

      if (depth == 0) {
        final clumpR =
            length * _tipClump * (0.88 + leafRng.next() * 0.38) * (0.85 + g * 0.35);
        clumps.add(
          _ClumpSpot(
            center: pts.last,
            radius: clumpR.clamp(12 * scale, 34 * scale),
            birth: fromDist + length,
          ),
        );
        return pts;
      }

      var forked = false;
      const children = 2;
      for (int c = 0; c < children; c++) {
        final k = 2 + (rng.next() * (_oakSegments - 1)).floor();
        if (k >= _oakSegments) forked = true;
        final kk = k.clamp(2, _oakSegments);
        final parentSeg = pts[kk] - pts[kk - 1];
        final parentDir = math.atan2(parentSeg.dy, parentSeg.dx);
        final side = c.isEven ? -1.0 : 1.0;
        final childDir =
            parentDir + side * spread * (0.55 + rng.next() * 0.6);
        final childLen = length * _lengthFalloff * (0.82 + rng.next() * 0.36);
        growBranch(
          pts[kk],
          childDir,
          childLen,
          radii[kk] * _thicknessFalloff,
          depth - 1,
          fromDist + (kk / _oakSegments) * length,
        );
      }

      if (!forked) {
        final clumpR = length *
            _lengthFalloff *
            _tipClump *
            (0.92 + leafRng.next() * 0.34);
        clumps.add(
          _ClumpSpot(
            center: pts.last,
            radius: clumpR.clamp(13 * scale, 32 * scale),
            birth: fromDist + length,
          ),
        );
      }
      return pts;
    }

    // Short thick flared trunk splitting low into limbs.
    final trunkPts = growBranch(
      Offset.zero,
      -math.pi / 2 + lean,
      trunkLength,
      trunkRadius,
      0,
      0,
    );
    // Remove auto-added trunk clump; trunk feeds limbs instead.
    if (clumps.isNotEmpty) clumps.removeLast();

    // Base root flare buttresses.
    _drawCelFlareBase(canvas, radius: trunkRadius * 1.65, wood: wood);

    for (int l = 0; l < mainLimbs; l++) {
      final frac = mainLimbs == 1 ? 0.5 : l / (mainLimbs - 1);
      final k = l == 0 ? _oakSegments : (2 + (rng.next() * (_oakSegments - 1)).floor()).clamp(2, _oakSegments);
      final origin = trunkPts[k];
      final limbLen = size *
          (0.62 + (1.0 - k / _oakSegments) * 0.25) *
          (0.84 + rng.next() * 0.28);
      final fan = (frac - 0.5) * 2.0 * spread * 1.15 + (rng.next() - 0.5) * 0.16;
      growBranch(
        origin,
        -math.pi / 2 + lean * 0.5 + fan,
        limbLen,
        trunkRadius * 0.62,
        maxDepth,
        trunkLength * (k / _oakSegments),
      );
    }

    // Draw all wood tubes with 3-band cel shading.
    _drawWoodSegments(canvas, segs, wood);

    // Subtle interior canopy cushion behind upper clumps so the crown reads full.
    final crownAnchor = Offset(0, -trunkLength - size * 0.42);
    final crownR = (20 + 20 * g) * scale;
    _drawCelClump(
      canvas,
      center: crownAnchor,
      radius: crownR,
      species: species,
      seed: seed ^ 0x1337,
      litBias: 0.35,
      scale: scale,
    );

    // Sort clumps bottom-to-top so sunlit upper clumps overlap lower shadows.
    clumps.sort((a, b) => b.center.dy.compareTo(a.center.dy));
    final minY = clumps.fold<double>(
      crownAnchor.dy,
      (m, c) => math.min(m, c.center.dy),
    );
    final maxY = clumps.fold<double>(
      crownAnchor.dy + 20,
      (m, c) => math.max(m, c.center.dy),
    );
    final spanY = math.max(1.0, maxY - minY);

    for (int i = 0; i < clumps.length; i++) {
      final c = clumps[i];
      final heightNorm = ((maxY - c.center.dy) / spanY).clamp(0.0, 1.0);
      final leftNorm = ((-c.center.dx) / (size * 0.9)).clamp(-1.0, 1.0);
      final litBias = (0.28 + heightNorm * 0.52 + leftNorm * 0.22).clamp(0.05, 1.0);
      _drawCelClump(
        canvas,
        center: c.center,
        radius: c.radius,
        species: species,
        seed: seed + i * 7919,
        litBias: litBias,
        scale: scale,
      );
    }

    // Anime-style accent flecks / blossoms on sunlit upper canopy lobes.
    if (showDeco && g > 0.46) {
      final fleckColor = species.petalColor ?? species.lightColor;
      final dotCount = species == ForestStyleSpecies.sakura ? 12 : 7;
      for (int i = 0; i < dotCount; i++) {
        final hash = ((i + 1) * 73856093 ^ seed * 19349663) & 0x7fffffff;
        final c = clumps[hash % clumps.length];
        final a = ((hash % 360) * math.pi) / 180.0;
        final d = c.radius * (0.25 + ((hash >> 9) % 55) / 100.0);
        final pos = c.center + Offset(math.cos(a) * d, math.sin(a) * d * 0.72);
        final r = (species == ForestStyleSpecies.sakura ? 3.2 : 2.3) * scale;
        canvas.drawCircle(
          pos,
          r,
          Paint()..color = fleckColor.withValues(alpha: 0.85),
        );
        if (species == ForestStyleSpecies.sakura) {
          canvas.drawCircle(
            pos,
            r * 0.42,
            Paint()..color = Colors.white.withValues(alpha: 0.85),
          );
        }
      }
    }
  }

  /// Cel-shaded layered evergreen pine inspired by `pine.js` + `shading.js`.
  static void _drawCelPine(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required ({Color dark, Color mid, Color light}) wood,
    required double g,
    required double scale,
    required int seed,
    required bool showDeco,
  }) {
    final trunkH = (28 + 38 * g) * scale;
    final trunkW = (6.5 + 7.5 * g) * scale;
    _drawCelTaperedTrunk(canvas, width: trunkW, height: trunkH, wood: wood);

    final tiers = g < 0.42 ? 3 : (g < 0.68 ? 4 : 5);
    final totalH = (60 + 88 * g) * scale;
    final baseY = -trunkH * 0.50;

    for (int i = 0; i < tiers; i++) {
      final frac = i / math.max(1, tiers - 1);
      final tierBaseY = baseY - (totalH * 0.74) * frac;
      final tierH =
          (totalH * (0.42 - frac * 0.06)).clamp(22 * scale, 64 * scale);
      final tierW = ((40 + 20 * g) * (1.0 - frac * 0.40)) * scale;

      final tierPath = Path()
        ..moveTo(0, tierBaseY - tierH)
        ..cubicTo(
          -tierW * 0.42,
          tierBaseY - tierH * 0.36,
          -tierW * 0.86,
          tierBaseY - tierH * 0.14,
          -tierW,
          tierBaseY + tierH * 0.05,
        )
        ..quadraticBezierTo(
          -tierW * 0.62,
          tierBaseY + tierH * 0.20,
          -tierW * 0.34,
          tierBaseY + tierH * 0.06,
        )
        ..quadraticBezierTo(
          0,
          tierBaseY + tierH * 0.25,
          tierW * 0.34,
          tierBaseY + tierH * 0.06,
        )
        ..quadraticBezierTo(
          tierW * 0.62,
          tierBaseY + tierH * 0.20,
          tierW,
          tierBaseY + tierH * 0.05,
        )
        ..cubicTo(
          tierW * 0.86,
          tierBaseY - tierH * 0.14,
          tierW * 0.42,
          tierBaseY - tierH * 0.36,
          0,
          tierBaseY - tierH,
        )
        ..close();

      // Band 1: deep shadow base.
      canvas.drawPath(tierPath, Paint()..color = species.shadeColor);

      // Hard-edged cel bands clipped inside the tier silhouette.
      canvas.save();
      canvas.clipPath(tierPath);
      final midBand = Path()
        ..moveTo(0, tierBaseY - tierH)
        ..lineTo(-tierW * 1.1, tierBaseY + tierH * 0.25)
        ..quadraticBezierTo(
          -tierW * 0.12,
          tierBaseY + tierH * 0.02,
          tierW * 0.45,
          tierBaseY - tierH * 0.26,
        )
        ..close();
      canvas.drawPath(midBand, Paint()..color = species.midColor);

      // Crisp sunlit left-edge anime highlight band.
      final hiBand = Path()
        ..moveTo(0, tierBaseY - tierH)
        ..lineTo(-tierW * 0.92, tierBaseY + tierH * 0.02)
        ..quadraticBezierTo(
          -tierW * 0.34,
          tierBaseY - tierH * 0.22,
          -tierW * 0.06,
          tierBaseY - tierH * 0.28,
        )
        ..close();
      canvas.drawPath(
        hiBand,
        Paint()
          ..color = Color.lerp(
            species.midColor,
            species.lightColor,
            0.65 + frac * 0.35,
          )!,
      );
      canvas.restore();
    }

    if (showDeco && g > 0.80) {
      final topY = baseY - (totalH * 0.74) - (totalH * 0.22);
      canvas.drawCircle(
        Offset(0, topY),
        3.2 * scale,
        Paint()
          ..color = species.lightColor.withValues(alpha: 0.85)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * scale),
      );
    }
  }

  /// Cel-shaded Mediterranean cypress spire inspired by `cypress.js`.
  static void _drawCelCypress(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required ({Color dark, Color mid, Color light}) wood,
    required double g,
    required double scale,
    required int seed,
  }) {
    final trunkH = (20 + 28 * g) * scale;
    _drawCelTaperedTrunk(
      canvas,
      width: (5 + 5 * g) * scale,
      height: trunkH,
      wood: wood,
    );

    final h = (62 + 88 * g) * scale;
    final w = (21 + 17 * g) * scale;
    final bottomY = -trunkH * 0.65;
    final topY = bottomY - h;

    final body = Path()
      ..moveTo(0, topY)
      ..cubicTo(
        -w * 0.72,
        topY + h * 0.24,
        -w * 1.22,
        topY + h * 0.72,
        -w * 0.56,
        bottomY,
      )
      ..quadraticBezierTo(0, bottomY + 12 * scale, w * 0.56, bottomY)
      ..cubicTo(
        w * 1.22,
        topY + h * 0.72,
        w * 0.72,
        topY + h * 0.24,
        0,
        topY,
      )
      ..close();

    canvas.drawPath(body, Paint()..color = species.shadeColor);
    canvas.save();
    canvas.clipPath(body);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-w * 0.28, topY + h * 0.44),
        width: w * 1.55,
        height: h * 0.92,
      ),
      Paint()..color = species.midColor,
    );
    for (int i = 0; i < 3; i++) {
      final y = topY + h * (0.24 + i * 0.22);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(-w * 0.36, y),
          width: w * (0.58 + i * 0.08),
          height: h * 0.16,
        ),
        Paint()..color = species.lightColor,
      );
    }
    canvas.restore();
  }

  /// Cel-shaded weeping willow / spirit tree inspired by `willow.js`.
  static void _drawCelWillow(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required ({Color dark, Color mid, Color light}) wood,
    required double g,
    required double scale,
    required int seed,
    required double phase,
  }) {
    final trunkH = (36 + 44 * g) * scale;
    final trunkW = (7 + 8 * g) * scale;
    _drawCelTaperedTrunk(canvas, width: trunkW, height: trunkH, wood: wood);

    final crownY = -trunkH * 1.06;
    final w = (28 + 30 * g) * scale;
    final h = (24 + 22 * g) * scale;

    // Hanging curtain fronds gently swaying in the breeze (`wind.js`).
    final frondCount = g < 0.45 ? 7 : 11;
    for (int i = 0; i < frondCount; i++) {
      final frac = i / math.max(1, frondCount - 1);
      final x = (-w * 0.94) + frac * (w * 1.88);
      final drop = ((26 + 38 * g) * (0.52 + 0.48 * math.sin(frac * math.pi))) *
          scale;
      final sw = math.sin(phase * 2 * math.pi + i * 0.85) * 4.5 * scale;
      final p = Path()
        ..moveTo(x, crownY + h * 0.05)
        ..quadraticBezierTo(
          x + sw * 0.55,
          crownY + drop * 0.55,
          x + sw,
          crownY + drop,
        );
      final color = i < frondCount ~/ 3
          ? species.lightColor
          : (i < (frondCount * 2) ~/ 3 ? species.midColor : species.shadeColor);
      canvas.drawPath(
        p,
        Paint()
          ..color = color.withValues(alpha: 0.84)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (3.2 + 1.2 * g) * scale
          ..strokeCap = StrokeCap.round,
      );
    }

    // Layered anime cel-shaded canopy clumps across the crown.
    final spots = [
      (c: Offset(-w * 0.62, crownY + h * 0.12), r: (16 + 13 * g) * scale, lit: 0.42),
      (c: Offset(w * 0.62, crownY + h * 0.12), r: (16 + 13 * g) * scale, lit: 0.14),
      (c: Offset(-w * 0.34, crownY - h * 0.24), r: (18 + 15 * g) * scale, lit: 0.72),
      (c: Offset(w * 0.36, crownY - h * 0.22), r: (18 + 14 * g) * scale, lit: 0.48),
      (c: Offset(0, crownY - h * 0.48), r: (21 + 16 * g) * scale, lit: 0.92),
    ];
    for (int i = 0; i < spots.length; i++) {
      _drawCelClump(
        canvas,
        center: spots[i].c,
        radius: spots[i].r,
        species: species,
        seed: seed + i * 313,
        litBias: spots[i].lit,
        scale: scale,
      );
    }
  }

  /// Draws a single anime-style leaf clump using 3 crisp stepped cel-shaded
  /// colour bands (shadow base, mid body, sunlit upper-left highlight) and a
  /// gently scalloped organic silhouette.
  static void _drawCelClump(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required ForestStyleSpecies species,
    required int seed,
    required double litBias,
    required double scale,
  }) {
    final rng = _Mulberry32(seed);
    final path = Path();
    const lobes = 7;
    final pts = <Offset>[];
    for (int i = 0; i < lobes; i++) {
      final a = (i / lobes) * math.pi * 2;
      final wobble = 0.84 + rng.next() * 0.30;
      pts.add(
        Offset(
          center.dx + math.cos(a) * radius * wobble * 1.08,
          center.dy + math.sin(a) * radius * wobble * 0.88,
        ),
      );
    }
    final firstMid = Offset(
      (pts.last.dx + pts.first.dx) / 2,
      (pts.last.dy + pts.first.dy) / 2,
    );
    path.moveTo(firstMid.dx, firstMid.dy);
    for (int i = 0; i < pts.length; i++) {
      final next = pts[(i + 1) % pts.length];
      final mid = Offset((pts[i].dx + next.dx) / 2, (pts[i].dy + next.dy) / 2);
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.close();

    // Band 1: deep shadow silhouette.
    canvas.drawPath(path, Paint()..color = species.shadeColor);

    canvas.save();
    canvas.clipPath(path);

    // Band 2: crisp midtone cel body shifted toward the top-left sun.
    if (litBias > 0.14) {
      canvas.drawCircle(
        center + Offset(-radius * 0.22, -radius * (0.14 + litBias * 0.16)),
        radius * (0.94 + litBias * 0.12),
        Paint()..color = species.midColor,
      );
    }

    // Band 3: hard-edged sunlit anime highlight crescent.
    if (litBias > 0.36) {
      canvas.drawCircle(
        center + Offset(-radius * 0.32, -radius * (0.34 + litBias * 0.12)),
        radius * (0.46 + litBias * 0.22),
        Paint()..color = species.lightColor,
      );
    }

    canvas.restore();

    // Delicate dark rim line separating layered clumps on dark backgrounds.
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85 * scale,
    );
  }

  /// Draws tapered wood tubes with crisp shadow/mid/sunlit cel bark bands.
  static void _drawWoodSegments(
    Canvas canvas,
    List<_WoodSeg> segs,
    ({Color dark, Color mid, Color light}) wood,
  ) {
    final shadowPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = wood.dark;
    final midPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = wood.mid;
    final hiPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = wood.light;

    for (final s in segs) {
      final d = s.b - s.a;
      final len = d.distance;
      if (len < 0.01) continue;
      final n = Offset(-d.dy / len, d.dx / len);

      final quad = Path()
        ..moveTo(s.a.dx + n.dx * s.rA, s.a.dy + n.dy * s.rA)
        ..lineTo(s.b.dx + n.dx * s.rB, s.b.dy + n.dy * s.rB)
        ..lineTo(s.b.dx - n.dx * s.rB, s.b.dy - n.dy * s.rB)
        ..lineTo(s.a.dx - n.dx * s.rA, s.a.dy - n.dy * s.rA)
        ..close();
      canvas.drawPath(quad, shadowPaint);

      final midQuad = Path()
        ..moveTo(s.a.dx - n.dx * s.rA * 0.15, s.a.dy - n.dy * s.rA * 0.15)
        ..lineTo(s.b.dx - n.dx * s.rB * 0.15, s.b.dy - n.dy * s.rB * 0.15)
        ..lineTo(s.b.dx - n.dx * s.rB, s.b.dy - n.dy * s.rB)
        ..lineTo(s.a.dx - n.dx * s.rA, s.a.dy - n.dy * s.rA)
        ..close();
      canvas.drawPath(midQuad, midPaint);

      final hiQuad = Path()
        ..moveTo(s.a.dx - n.dx * s.rA * 0.62, s.a.dy - n.dy * s.rA * 0.62)
        ..lineTo(s.b.dx - n.dx * s.rB * 0.62, s.b.dy - n.dy * s.rB * 0.62)
        ..lineTo(s.b.dx - n.dx * s.rB, s.b.dy - n.dy * s.rB)
        ..lineTo(s.a.dx - n.dx * s.rA, s.a.dy - n.dy * s.rA)
        ..close();
      canvas.drawPath(hiQuad, hiPaint);

      // Rounded collar cap closing segment joint cleanly (`CAP_RINGS` spirit).
      canvas.drawCircle(s.b, s.rB, shadowPaint);
    }
  }

  static void _drawCelFlareBase(
    Canvas canvas, {
    required double radius,
    required ({Color dark, Color mid, Color light}) wood,
  }) {
    final flare = Path()
      ..moveTo(-radius, 2.5)
      ..quadraticBezierTo(-radius * 0.52, -radius * 0.45, -radius * 0.44, -radius * 1.1)
      ..lineTo(radius * 0.44, -radius * 1.1)
      ..quadraticBezierTo(radius * 0.52, -radius * 0.45, radius, 2.5)
      ..quadraticBezierTo(0, 5.5, -radius, 2.5)
      ..close();
    canvas.drawPath(flare, Paint()..color = wood.dark);
    canvas.save();
    canvas.clipPath(flare);
    canvas.drawRect(
      Rect.fromLTRB(-radius, -radius * 1.2, radius * 0.25, 6),
      Paint()..color = wood.mid,
    );
    canvas.drawRect(
      Rect.fromLTRB(-radius, -radius * 1.2, -radius * 0.36, 6),
      Paint()..color = wood.light,
    );
    canvas.restore();
  }

  static void _drawCelTaperedTrunk(
    Canvas canvas, {
    required double width,
    required double height,
    required ({Color dark, Color mid, Color light}) wood,
  }) {
    final path = Path()
      ..moveTo(-width * 0.72, 2)
      ..quadraticBezierTo(-width * 0.38, -height * 0.42, -width * 0.28, -height)
      ..lineTo(width * 0.28, -height)
      ..quadraticBezierTo(width * 0.38, -height * 0.42, width * 0.72, 2)
      ..quadraticBezierTo(0, 5, -width * 0.72, 2)
      ..close();
    canvas.drawPath(path, Paint()..color = wood.dark);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTRB(-width, -height, width * 0.12, 6),
      Paint()..color = wood.mid,
    );
    canvas.drawRect(
      Rect.fromLTRB(-width, -height, -width * 0.28, 6),
      Paint()..color = wood.light,
    );
    canvas.restore();
  }
}
