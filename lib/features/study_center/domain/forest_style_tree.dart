import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'focus_tree_3d.dart';

/// Iconic, cozy **Forest / Study Forest**-inspired tree species with velvety
/// matte shading, sculpted organic silhouettes, subtle rim lighting, and
/// seasonal accents designed to shine on LifeOS's dark charcoal canvas.
enum ForestStyleSpecies {
  pine('Pine', Color(0xFF1F7A5C), Color(0xFF39B982), Color(0xFF7DE8B4), null),
  oak('Oak', Color(0xFF216E52), Color(0xFF3BAE73), Color(0xFF8BE29A), null),
  sakura(
    'Sakura',
    Color(0xFFA84C72),
    Color(0xFFE57FA8),
    Color(0xFFFFC2DC),
    Color(0xFFFFD8E8),
  ),
  maple(
    'Maple',
    Color(0xFFB5542B),
    Color(0xFFE88A38),
    Color(0xFFFFCA6B),
    Color(0xFFFFE1A0),
  ),
  cypress(
    'Cypress',
    Color(0xFF1C5F5B),
    Color(0xFF2FA392),
    Color(0xFF74DEC4),
    null,
  ),
  wisteria(
    'Spirit',
    Color(0xFF423A9E),
    Color(0xFF6F72EE),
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

/// Pure vector-crisp **Forest / Study Forest** tree & diorama painter helpers.
///
/// Renders smooth sculpted silhouettes with multi-layer directional shading,
/// warm tapered trunks, ambient occlusion crescents, rim highlights, grass
/// tufts, tiny blossoms, and drifting petals—zero noisy photos or jagged boxes.
final class ForestStylePainter {
  ForestStylePainter._();

  static const Color _barkDark = Color(0xFF4B3529);
  static const Color _barkMid = Color(0xFF6E4E3B);
  static const Color _barkLight = Color(0xFF946D53);

  /// Draws a single stylized Forest-app tree anchored at [base] with height
  /// driven by [growth] (`0.06..1.0`) and [scale] (1.0 ≈ 135px full height).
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

    canvas.save();
    canvas.translate(base.dx, base.dy);

    // Subtle soft contact shadow on the ground beneath the tree
    final shW = (18 + 38 * g) * scale;
    final shH = shW * 0.28;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(3 * scale, 1.5 * scale),
        width: shW * 2,
        height: shH * 2,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.36)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4.5 * scale),
    );

    // Apply gentle wind pivot from the trunk base
    canvas.rotate(sway * (0.45 + 0.55 * g));

    if (g < 0.19) {
      _drawSprout(canvas, species: species, g: g, scale: scale);
      canvas.restore();
      return;
    }

    switch (species) {
      case ForestStyleSpecies.pine:
        _drawPine(canvas, species: species, g: g, scale: scale, showDeco: showDecorations);
      case ForestStyleSpecies.cypress:
        _drawCypress(canvas, species: species, g: g, scale: scale);
      case ForestStyleSpecies.oak:
      case ForestStyleSpecies.sakura:
      case ForestStyleSpecies.maple:
        _drawBillowingTree(
          canvas,
          species: species,
          g: g,
          scale: scale,
          seed: seed,
          showDeco: showDecorations,
        );
      case ForestStyleSpecies.wisteria:
        _drawSpiritWillow(
          canvas,
          species: species,
          g: g,
          scale: scale,
          phase: phase,
        );
    }

    // Drifting delicate petals / firefly motes for blooming trees
    if (showDecorations && g > 0.55 && species.petalColor != null) {
      final petal = species.petalColor!;
      final count = g > 0.85 ? 5 : 3;
      for (int i = 0; i < count; i++) {
        final t = (phase + i * (1.0 / count)) % 1.0;
        final px = math.sin(t * math.pi * 2 + i * 1.9 + seed) * (32 * scale) +
            (i - 2) * 8 * scale;
        final py = (-88 * g + t * 84 * g) * scale;
        final alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.85;
        canvas.save();
        canvas.translate(px, py);
        canvas.rotate(t * math.pi * 3 + i);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: 4.5 * scale,
            height: 2.6 * scale,
          ),
          Paint()..color = petal.withValues(alpha: alpha),
        );
        canvas.restore();
      }
    }

    canvas.restore();
  }

  /// Cozy emerging seed mound + twin curved glowing cotyledon leaves.
  static void _drawSprout(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required double g,
    required double scale,
  }) {
    final t = ((g - 0.04) / 0.15).clamp(0.0, 1.0);
    final stemH = (16 + 24 * t) * scale;
    final stemPath = Path()
      ..moveTo(-2.5 * scale, 0)
      ..quadraticBezierTo(-1.2 * scale, -stemH * 0.5, 0, -stemH)
      ..quadraticBezierTo(1.2 * scale, -stemH * 0.5, 2.5 * scale, 0)
      ..close();
    canvas.drawPath(
      stemPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFF287556), Color(0xFF5FE0A2)],
        ).createShader(Rect.fromLTWH(-4 * scale, -stemH, 8 * scale, stemH)),
    );

    void drawLeaf(double side, double sizeFactor, double tilt) {
      final lw = (10 + 13 * t) * sizeFactor * scale;
      final lh = lw * 0.58;
      canvas.save();
      canvas.translate(side * 1.5 * scale, -stemH + 2 * scale);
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
        );
      canvas.drawPath(
        leaf,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [species.shadeColor, species.lightColor],
          ).createShader(Rect.fromLTWH(-lw, -lh, lw * 2, lh * 2)),
      );
      canvas.restore();
    }

    drawLeaf(-1, 1.0, -0.35);
    drawLeaf(1, 0.88, 0.42);
  }

  /// Classic sculpted **Study Forest** scalloped evergreen pine.
  static void _drawPine(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required double g,
    required double scale,
    required bool showDeco,
  }) {
    final trunkH = (28 + 38 * g) * scale;
    final trunkW = (6.5 + 7.5 * g) * scale;
    _drawTaperedTrunk(canvas, width: trunkW, height: trunkH, flare: 1.45);

    final tiers = g < 0.42 ? 2 : (g < 0.68 ? 3 : 4);
    final totalH = (56 + 88 * g) * scale;
    final baseY = -trunkH * 0.56;

    for (int i = 0; i < tiers; i++) {
      final frac = i / math.max(1, tiers - 1);
      final tierBaseY = baseY - (totalH * 0.72) * frac;
      final tierH = (totalH * (0.46 - frac * 0.08)).clamp(24 * scale, 70 * scale);
      final tierW = ((38 + 20 * g) * (1.0 - frac * 0.38)) * scale;

      // Shadowed bottom scalloped bough skirt
      final path = Path()
        ..moveTo(0, tierBaseY - tierH)
        ..cubicTo(
          -tierW * 0.42,
          tierBaseY - tierH * 0.38,
          -tierW * 0.82,
          tierBaseY - tierH * 0.14,
          -tierW,
          tierBaseY + tierH * 0.04,
        )
        ..quadraticBezierTo(
          -tierW * 0.62,
          tierBaseY + tierH * 0.18,
          -tierW * 0.34,
          tierBaseY + tierH * 0.08,
        )
        ..quadraticBezierTo(
          0,
          tierBaseY + tierH * 0.24,
          tierW * 0.34,
          tierBaseY + tierH * 0.08,
        )
        ..quadraticBezierTo(
          tierW * 0.62,
          tierBaseY + tierH * 0.18,
          tierW,
          tierBaseY + tierH * 0.04,
        )
        ..cubicTo(
          tierW * 0.82,
          tierBaseY - tierH * 0.14,
          tierW * 0.42,
          tierBaseY - tierH * 0.38,
          0,
          tierBaseY - tierH,
        )
        ..close();

      // Deep shaded tier base
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            stops: const [0.0, 0.52, 1.0],
            colors: [
              species.shadeColor,
              species.midColor,
              Color.lerp(species.midColor, species.lightColor, 0.45 + frac * 0.45)!,
            ],
          ).createShader(
            Rect.fromLTRB(-tierW, tierBaseY - tierH, tierW, tierBaseY + tierH * 0.25),
          ),
      );

      // Soft sunlit left-top highlight facet for genuine 3D conical volume
      final hiPath = Path()
        ..moveTo(0, tierBaseY - tierH)
        ..cubicTo(
          -tierW * 0.36,
          tierBaseY - tierH * 0.38,
          -tierW * 0.72,
          tierBaseY - tierH * 0.14,
          -tierW * 0.86,
          tierBaseY + tierH * 0.01,
        )
        ..quadraticBezierTo(
          -tierW * 0.32,
          tierBaseY - tierH * 0.06,
          -tierW * 0.06,
          tierBaseY - tierH * 0.02,
        )
        ..close();
      canvas.drawPath(
        hiPath,
        Paint()..color = species.lightColor.withValues(alpha: 0.22 + frac * 0.16),
      );

      // Delicate shaded underside ridge separating stacked tiers
      if (i > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.black.withValues(alpha: 0.12)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0 * scale,
        );
      }
    }

    // Subtle warm golden star-dewdrop highlight near apex when full
    if (showDeco && g > 0.82) {
      final topY = baseY - (totalH * 0.72) - (totalH * 0.22);
      canvas.drawCircle(
        Offset(0, topY),
        3.2 * scale,
        Paint()
          ..color = species.lightColor.withValues(alpha: 0.8)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 * scale),
      );
    }
  }

  /// Graceful Mediterranean cypress spire.
  static void _drawCypress(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required double g,
    required double scale,
  }) {
    final trunkH = (20 + 28 * g) * scale;
    _drawTaperedTrunk(canvas, width: (5 + 5 * g) * scale, height: trunkH);

    final h = (60 + 86 * g) * scale;
    final w = (20 + 16 * g) * scale;
    final bottomY = -trunkH * 0.65;
    final topY = bottomY - h;

    final body = Path()
      ..moveTo(0, topY)
      ..cubicTo(
        -w * 0.72,
        topY + h * 0.26,
        -w * 1.18,
        topY + h * 0.74,
        -w * 0.56,
        bottomY,
      )
      ..quadraticBezierTo(0, bottomY + 12 * scale, w * 0.56, bottomY)
      ..cubicTo(
        w * 1.18,
        topY + h * 0.74,
        w * 0.72,
        topY + h * 0.26,
        0,
        topY,
      )
      ..close();

    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomRight,
          end: Alignment.topLeft,
          colors: [species.shadeColor, species.midColor, species.lightColor],
        ).createShader(Rect.fromLTRB(-w, topY, w, bottomY + 12 * scale)),
    );

    // Sculpted inner foliage crescent highlights
    for (int i = 0; i < 3; i++) {
      final y = topY + h * (0.28 + i * 0.22);
      final rw = w * (0.34 + i * 0.08);
      final rh = h * 0.14;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(-w * 0.22, y),
          width: rw * 1.4,
          height: rh * 1.6,
        ),
        Paint()..color = species.lightColor.withValues(alpha: 0.16),
      );
    }
  }

  /// Iconic billowing layered canopy tree (Oak, Sakura, Golden Maple).
  static void _drawBillowingTree(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required double g,
    required double scale,
    required int seed,
    required bool showDeco,
  }) {
    final trunkH = (34 + 44 * g) * scale;
    final trunkW = (7.5 + 8.5 * g) * scale;

    // Forked warm sculptural branches tucked neatly into the canopy base
    final branchPaint = Paint()
      ..color = _barkMid
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = trunkW * 0.42;
    if (g > 0.36) {
      final yStart = -trunkH * 0.62;
      canvas.drawLine(
        Offset(-trunkW * 0.15, yStart),
        Offset(-trunkW * 1.8, -trunkH * 1.05),
        branchPaint,
      );
      canvas.drawLine(
        Offset(trunkW * 0.15, yStart),
        Offset(trunkW * 1.7, -trunkH * 1.02),
        branchPaint,
      );
    }

    _drawTaperedTrunk(canvas, width: trunkW, height: trunkH, flare: 1.55);

    // Layered cloud puffs ordered from shadowed back/bottom to sunlit front/top
    final crownY = -trunkH * 1.04;
    final spread = (24 + 28 * g) * scale;
    final rBase = (21 + 19 * g) * scale;

    final puffs = <({Offset c, double r, double lit})>[
      (c: Offset(-spread * 0.68, crownY + rBase * 0.22), r: rBase * 0.78, lit: 0.10),
      (c: Offset(spread * 0.68, crownY + rBase * 0.20), r: rBase * 0.80, lit: 0.05),
      (c: Offset(0, crownY + rBase * 0.32), r: rBase * 0.86, lit: 0.08),
      (c: Offset(-spread * 0.46, crownY - rBase * 0.30), r: rBase * 0.86, lit: 0.56),
      (c: Offset(spread * 0.48, crownY - rBase * 0.26), r: rBase * 0.82, lit: 0.38),
      (c: Offset(0, crownY - rBase * 0.58), r: rBase * 0.94, lit: 0.82),
      (c: Offset(-spread * 0.22, crownY - rBase * 0.12), r: rBase * 0.74, lit: 0.66),
    ];

    for (final p in puffs) {
      final rect = Rect.fromCircle(center: p.c, radius: p.r);
      final topTint = Color.lerp(species.midColor, species.lightColor, p.lit)!;
      final botTint = Color.lerp(species.shadeColor, species.midColor, p.lit * 0.4)!;
      canvas.drawCircle(
        p.c,
        p.r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.45),
            radius: 1.05,
            colors: [topTint, species.midColor, botTint],
          ).createShader(rect),
      );
    }

    // Organic scattered blossoms/highlights across the canopy (no straight lines!)
    if (showDeco && g > 0.48) {
      final accent = species.petalColor ?? species.lightColor;
      final dotCount = species == ForestStyleSpecies.sakura ? 11 : 6;
      for (int i = 0; i < dotCount; i++) {
        final hash = ((i + 1) * 73856093 ^ seed * 19349663) & 0x7fffffff;
        final a = ((hash % 360) * math.pi) / 180.0;
        final distFrac = 0.28 + ((hash >> 9) % 58) / 100.0;
        final dx = math.cos(a) * spread * distFrac;
        final dy = crownY - rBase * 0.22 + math.sin(a) * rBase * 0.62 * distFrac;
        final dr = (species == ForestStyleSpecies.sakura ? 3.2 : 2.2) * scale;
        canvas.drawCircle(
          Offset(dx, dy),
          dr,
          Paint()..color = accent.withValues(alpha: 0.72),
        );
        if (species == ForestStyleSpecies.sakura) {
          canvas.drawCircle(
            Offset(dx, dy),
            dr * 0.42,
            Paint()..color = Colors.white.withValues(alpha: 0.75),
          );
        }
      }
    }
  }

  /// Rare nocturnal glowing Spirit / Wisteria tree tailored for LifeOS's
  /// violet/cyan dark aesthetic.
  static void _drawSpiritWillow(
    Canvas canvas, {
    required ForestStyleSpecies species,
    required double g,
    required double scale,
    required double phase,
  }) {
    final trunkH = (36 + 44 * g) * scale;
    final trunkW = (7 + 8 * g) * scale;
    _drawTaperedTrunk(
      canvas,
      width: trunkW,
      height: trunkH,
      flare: 1.6,
      tint: const Color(0xFF3E3852),
      lightTint: const Color(0xFF6B6588),
    );

    final crownY = -trunkH * 1.06;
    final w = (28 + 30 * g) * scale;
    final h = (24 + 22 * g) * scale;

    // Luminous cascading wisteria/willow curtain vines
    final frondCount = g < 0.45 ? 6 : 10;
    for (int i = 0; i < frondCount; i++) {
      final frac = i / math.max(1, frondCount - 1);
      final x = (-w * 0.92) + frac * (w * 1.84);
      final drop = ((24 + 34 * g) * (0.55 + 0.45 * math.sin(frac * math.pi))) *
          scale;
      final sw = math.sin(phase * 2 * math.pi + i * 0.85) * 4.0 * scale;
      final p = Path()
        ..moveTo(x, crownY + h * 0.08)
        ..quadraticBezierTo(x + sw * 0.55, crownY + drop * 0.55, x + sw, crownY + drop);
      canvas.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              species.midColor.withValues(alpha: 0.92),
              species.lightColor.withValues(alpha: 0.55),
              species.lightColor.withValues(alpha: 0.06),
            ],
          ).createShader(Rect.fromLTWH(x - 4, crownY, 8, drop))
          ..style = PaintingStyle.stroke
          ..strokeWidth = (3.0 + 1.4 * g) * scale
          ..strokeCap = StrokeCap.round,
      );
    }

    // Lush layered scalloped wisteria canopy puffs (no mushroom cap!)
    final rBase = (18 + 15 * g) * scale;
    final puffs = <({Offset c, double r, double lit})>[
      (c: Offset(-w * 0.65, crownY + h * 0.12), r: rBase * 0.78, lit: 0.12),
      (c: Offset(w * 0.65, crownY + h * 0.12), r: rBase * 0.78, lit: 0.06),
      (c: Offset(-w * 0.36, crownY - h * 0.25), r: rBase * 0.88, lit: 0.52),
      (c: Offset(w * 0.38, crownY - h * 0.22), r: rBase * 0.84, lit: 0.38),
      (c: Offset(0, crownY - h * 0.50), r: rBase * 0.96, lit: 0.84),
    ];
    for (final puff in puffs) {
      canvas.drawCircle(
        puff.c,
        puff.r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.45),
            radius: 1.05,
            colors: [
              Color.lerp(species.midColor, species.lightColor, puff.lit)!,
              species.midColor,
              Color.lerp(species.shadeColor, species.midColor, puff.lit * 0.4)!,
            ],
          ).createShader(Rect.fromCircle(center: puff.c, radius: puff.r)),
      );
    }
  }

  static void _drawTaperedTrunk(
    Canvas canvas, {
    required double width,
    required double height,
    double flare = 1.4,
    Color tint = _barkMid,
    Color lightTint = _barkLight,
  }) {
    final path = Path()
      ..moveTo(-width * 0.5 * flare, 2)
      ..quadraticBezierTo(-width * 0.38, -height * 0.42, -width * 0.28, -height)
      ..lineTo(width * 0.28, -height)
      ..quadraticBezierTo(width * 0.38, -height * 0.42, width * 0.5 * flare, 2)
      ..quadraticBezierTo(0, 5, -width * 0.5 * flare, 2)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: const [0.0, 0.42, 1.0],
          colors: [
            lightTint,
            tint,
            Color.lerp(_barkDark, tint, 0.2)!,
          ],
        ).createShader(Rect.fromLTRB(-width, -height, width, 4)),
    );
  }
}
