import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/quran_intelligence.dart';
import '../../domain/quran_models.dart';

/// Shared visual identity for the Quran Intelligence workspace.
///
/// Emerald and turquoise over deep charcoal surfaces, with a restrained
/// geometric lattice inspired by the Rub el Hizb (two interlocking squares).
abstract final class QuranVisualTokens {
  static const Color emerald = LifeOsTokens.accentQuran;
  static const Color turquoise = LifeOsTokens.highlightCyan;
  static const Color deepEmerald = Color(0xFF0E3028);
  static const Color filigreeGold = Color(0xFFC7A76B);
  static const Color reinforcement = LifeOsTokens.warning;
  static const Color overdue = LifeOsTokens.error;

  /// Elegant Arabic typography with RTL-safe baseline and graceful offline
  /// fallback to the platform Arabic serif when Google Fonts is unavailable.
  static TextStyle arabic({
    double size = 20,
    Color? color,
    FontWeight weight = FontWeight.w600,
    double height = 1.6,
  }) {
    return GoogleFonts.amiri(
      textStyle: TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color ?? LifeOsTokens.textPrimary,
        height: height,
        fontFamilyFallback: const ['Noto Naskh Arabic', 'Amiri', 'serif'],
      ),
    );
  }

  /// Single source of truth for differentiating live Quran coverage states.
  static Color coverageColor(
    QuranCoverage cov,
    LifeOsSurfaceColors surfaces,
  ) {
    if (cov.needsReinforcementVerses > 0) return reinforcement;
    if (cov.overdueCount > 0) return overdue;
    if (cov.totalVerses > 0 && cov.memorizedVerses >= cov.totalVerses) {
      return emerald;
    }
    if (cov.memorizedVerses > 0) {
      return Color.lerp(turquoise, emerald, cov.memorizedFraction)!;
    }
    if (cov.startedVerses > 0) return turquoise;
    return surfaces.cardElevated;
  }

  static Color masteryColor(
    MasteryLevel? level,
    LifeOsSurfaceColors surfaces,
  ) =>
      level?.color ?? surfaces.cardElevated;
}

/// Subtle Islamic eight-point star lattice, drawn at low opacity behind the
/// Command Center header and the Quran Map surface. Never obscures content.
class QuranGeometryPainter extends CustomPainter {
  const QuranGeometryPainter({
    this.cellSize = 72,
    this.opacity = 0.07,
    this.color = QuranVisualTokens.filigreeGold,
  });

  final double cellSize;
  final double opacity;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = color.withValues(alpha: opacity);

    final accentPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = QuranVisualTokens.turquoise.withValues(alpha: opacity * 0.7);

    final step = math.max(cellSize, 36.0);
    final cols = (size.width / step).ceil() + 1;
    final rows = (size.height / step).ceil() + 1;
    final r = step * 0.36;

    for (int row = 0; row < rows; row++) {
      for (int col = 0; col < cols; col++) {
        final cx = col * step + (row.isOdd ? step / 2 : 0) + step / 2;
        final cy = row * step + step / 2;
        final p = (row + col).isEven ? paint : accentPaint;

        // Two interlocking squares rotated 45° (Rub el Hizb motif).
        for (final angle in const [0.0, math.pi / 4]) {
          final path = Path();
          for (int i = 0; i < 4; i++) {
            final a = angle + i * math.pi / 2;
            final pt = Offset(cx + r * math.cos(a), cy + r * math.sin(a));
            if (i == 0) {
              path.moveTo(pt.dx, pt.dy);
            } else {
              path.lineTo(pt.dx, pt.dy);
            }
          }
          path.close();
          canvas.drawPath(path, p);
        }

        // Delicate connecting knot to neighbouring cells.
        canvas.drawCircle(Offset(cx, cy), 1.4, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant QuranGeometryPainter oldDelegate) =>
      oldDelegate.cellSize != cellSize ||
      oldDelegate.opacity != opacity ||
      oldDelegate.color != color;
}

class QuranGeometryBackdrop extends StatelessWidget {
  const QuranGeometryBackdrop({
    super.key,
    required this.child,
    this.cellSize = 72,
    this.opacity = 0.07,
    this.borderRadius,
  });

  final Widget child;
  final double cellSize;
  final double opacity;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final painter = QuranGeometryPainter(
      cellSize: cellSize,
      opacity: opacity,
    );
    final painted = CustomPaint(
      painter: painter,
      child: child,
    );
    if (borderRadius == null) return painted;
    return ClipRRect(borderRadius: borderRadius!, child: painted);
  }
}

/// Compact colour-dot legend + status label used across map & overview.
class QuranStatePill extends StatelessWidget {
  const QuranStatePill({
    super.key,
    required this.label,
    required this.color,
    this.compact = false,
  });

  final String label;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2.5 : 3.5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: LifeOsTokens.caption(
              color: color,
              size: compact ? 10 : 10.8,
              weight: LifeOsTokens.weightMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Human-readable mastery label for a coverage unit (distinct from revision).
String quranCoverageStatusLabel(QuranCoverage cov) {
  if (cov.needsReinforcementVerses > 0) return 'Needs reinforcement';
  if (cov.totalVerses > 0 && cov.memorizedVerses >= cov.totalVerses) {
    return 'Memorized';
  }
  if (cov.memorizedVerses > 0 || cov.learningVerses > 0 || cov.newVerses > 0) {
    return 'In progress';
  }
  return 'Not started';
}
