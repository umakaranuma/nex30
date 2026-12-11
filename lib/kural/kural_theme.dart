import 'package:flutter/material.dart';

class KuralColors {
  static const background = Color(0xFF0B1423);
  static const surface = Color(0xFF142236);
  static const raised = Color(0xFF1A2C42);
  static const line = Color(0xFF294057);
  static const text = Color(0xFFF5F8FB);
  static const muted = Color(0xFF9FB1C4);
  static const accent = Color(0xFF59D2CC);
  static const accentDark = Color(0xFF163F48);
}

ThemeData kuralTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: KuralColors.accent,
    brightness: Brightness.dark,
    surface: KuralColors.surface,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'PlusJakartaSans',
    scaffoldBackgroundColor: KuralColors.background,
    colorScheme: scheme.copyWith(
      primary: KuralColors.accent,
      onPrimary: KuralColors.background,
      surface: KuralColors.surface,
      onSurface: KuralColors.text,
      outline: KuralColors.line,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: KuralColors.background,
      foregroundColor: KuralColors.text,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: KuralColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: KuralColors.line),
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: KuralColors.surface,
      selectedColor: KuralColors.accentDark,
      labelStyle: const TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontFamilyFallback: ['NotoSansTamil'],
        color: KuralColors.text,
        fontSize: 13,
      ),
      side: const BorderSide(color: KuralColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KuralColors.surface,
      hintStyle: const TextStyle(color: KuralColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: KuralColors.line),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: KuralColors.surface,
      modalBackgroundColor: KuralColors.surface,
      showDragHandle: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: KuralColors.background,
      indicatorColor: KuralColors.accentDark,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(color: KuralColors.muted, fontSize: 11),
      ),
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45),
    ).apply(bodyColor: KuralColors.text, displayColor: KuralColors.text),
  );
}

ButtonStyle primaryButtonStyle() => FilledButton.styleFrom(
  minimumSize: const Size.fromHeight(52),
  backgroundColor: KuralColors.accent,
  foregroundColor: KuralColors.background,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
);
