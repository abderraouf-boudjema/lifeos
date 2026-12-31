import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/theme/design_tokens.dart';

double _relativeLuminance(Color c) {
  double linearize(double ch) =>
      ch <= 0.03928 ? ch / 12.92 : math.pow((ch + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linearize(c.r) +
      0.7152 * linearize(c.g) +
      0.0722 * linearize(c.b);
}

double _contrastRatio(Color a, Color b) {
  final la = _relativeLuminance(a);
  final lb = _relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('dark theme grey text tokens meet WCAG AA 4.5:1 on all dark surfaces', () {
    const surfaces = <String, Color>{
      'bgPrimary': LifeOsTokens.bgPrimary,
      'surface': LifeOsTokens.surface,
      'surfaceElevated': LifeOsTokens.surfaceElevated,
    };

    for (final entry in surfaces.entries) {
      expect(
        _contrastRatio(LifeOsTokens.textMuted, entry.value),
        greaterThanOrEqualTo(4.5),
        reason: 'textMuted contrast too low on ${entry.key}',
      );
      expect(
        _contrastRatio(LifeOsTokens.textSecondary, entry.value),
        greaterThanOrEqualTo(4.5),
        reason: 'textSecondary contrast too low on ${entry.key}',
      );
      expect(
        _contrastRatio(LifeOsTokens.textPrimary, entry.value),
        greaterThanOrEqualTo(4.5),
        reason: 'textPrimary contrast too low on ${entry.key}',
      );
    }
  });
}
