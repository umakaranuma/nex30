import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/core/theme/app_theme.dart';

double contrast(Color a, Color b) {
  final lighter = a.computeLuminance() > b.computeLuminance() ? a : b;
  final darker = identical(lighter, a) ? b : a;
  return (lighter.computeLuminance() + 0.05) /
      (darker.computeLuminance() + 0.05);
}

void main() {
  test('theme text, actions, and input outlines remain readable', () {
    for (final colors in [AppColors.light, AppColors.dark]) {
      expect(
        contrast(colors.text, colors.background),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(colors.textMuted, colors.card),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(colors.primary, colors.onPrimary),
        greaterThanOrEqualTo(4.5),
      );
      expect(contrast(colors.primary, colors.card), greaterThanOrEqualTo(3));

      final inputOutline = Color.alphaBlend(
        colors.textMuted.withValues(alpha: 0.8),
        colors.card,
      );
      expect(contrast(inputOutline, colors.card), greaterThanOrEqualTo(3));
    }
  });
}
