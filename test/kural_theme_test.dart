import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/kural/kural_theme.dart';
import 'package:nex30/kural/widget_designs.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  for (final colors in [KuralColors.dark, KuralColors.light]) {
    test('text and actions stay readable in ${colors.brightness.name}', () {
      for (final surface in [
        colors.background,
        colors.surface,
        colors.raised,
        ...colors.hero,
      ]) {
        expect(contrast(colors.text, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(colors.muted, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(colors.accent, surface), greaterThanOrEqualTo(4.5));
      }
    });

    test('Deep glass stays readable in ${colors.brightness.name}', () {
      final look = widgetDesigns.first.on(colors.brightness);
      for (final surface in [look.start, look.end]) {
        expect(contrast(look.text, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(look.muted, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(look.accent, surface), greaterThanOrEqualTo(4.5));
      }
    });
  }

  test('only Deep glass changes with the app', () {
    for (final design in widgetDesigns) {
      final changes = design.on(Brightness.light) != design;
      expect(changes, design.id == 'glass_dark', reason: design.id);
    }
  });
}
