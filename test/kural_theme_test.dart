import 'dart:io';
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
      for (final surface in look.colors) {
        expect(contrast(look.text, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(look.muted, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(look.accent, surface), greaterThanOrEqualTo(4.5));
      }
    });
  }

  test("Deep glass wears the colours of today's thought", () {
    for (final colors in [KuralColors.dark, KuralColors.light]) {
      final look = widgetDesigns.first.on(colors.brightness);
      expect(look.colors, colors.hero);
      expect(look.border, colors.heroLine);
    }
  });

  test('words stay readable on every widget design', () {
    for (final design in widgetDesigns) {
      for (final surface in design.colors) {
        expect(contrast(design.text, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(design.muted, surface), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('Android draws the same blends as the app shows', () {
    for (final design in widgetDesigns) {
      for (final brightness in Brightness.values) {
        final look = design.on(brightness);
        final name = design.id != 'glass_dark'
            ? design.id
            : brightness == Brightness.light
            ? 'glass_light'
            : 'background';
        final xml = File(
          'android/app/src/main/res/drawable/kural_widget_$name.xml',
        ).readAsStringSync();
        expect(
          xml,
          allOf([
            contains('startColor="${hexColor(look.start)}"'),
            contains('centerColor="${hexColor(look.middle)}"'),
            contains('endColor="${hexColor(look.end)}"'),
            contains('color="${hexColor(look.border)}"'),
          ]),
          reason: name,
        );
      }
    }
  });

  test('only Deep glass changes with the app', () {
    for (final design in widgetDesigns) {
      final changes = design.on(Brightness.light) != design;
      expect(changes, design.id == 'glass_dark', reason: design.id);
    }
  });
}
