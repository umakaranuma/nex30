import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/kural/kural_theme.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  test('text and actions remain readable on every surface', () {
    for (final surface in [
      KuralColors.background,
      KuralColors.surface,
      KuralColors.raised,
    ]) {
      expect(contrast(KuralColors.text, surface), greaterThanOrEqualTo(4.5));
      expect(contrast(KuralColors.muted, surface), greaterThanOrEqualTo(4.5));
      expect(contrast(KuralColors.accent, surface), greaterThanOrEqualTo(4.5));
    }
  });
}
