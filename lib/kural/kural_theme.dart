import 'package:flutter/material.dart';

/// The app's colours for one theme. Read them with `context.colors`.
class KuralColors extends ThemeExtension<KuralColors> {
  const KuralColors({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.hero,
    required this.heroLine,
  });

  static const dark = KuralColors(
    brightness: Brightness.dark,
    background: Color(0xFF0B1423),
    surface: Color(0xFF142236),
    raised: Color(0xFF1A2C42),
    line: Color(0xFF294057),
    text: Color(0xFFF5F8FB),
    muted: Color(0xFF9FB1C4),
    accent: Color(0xFF59D2CC),
    accentSoft: Color(0xFF163F48),
    hero: [Color(0xFF1E4453), Color(0xFF17283F), Color(0xFF24334B)],
    heroLine: Color(0xFF416A76),
  );

  static const light = KuralColors(
    brightness: Brightness.light,
    background: Color(0xFFF4F7F9),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE6EEF3),
    line: Color(0xFFD5E0E8),
    text: Color(0xFF101C2B),
    muted: Color(0xFF52637A),
    // Dark enough to read on white.
    accent: Color(0xFF0B736E),
    accentSoft: Color(0xFFD3EFEC),
    hero: [Color(0xFFE0F3F1), Color(0xFFEAF2FA), Color(0xFFF1F0FA)],
    heroLine: Color(0xFFA7D3CF),
  );

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color raised;
  final Color line;
  final Color text;
  final Color muted;
  final Color accent;

  /// Behind a selected chip or tab.
  final Color accentSoft;

  /// The gradient and edge of today's thought.
  final List<Color> hero;
  final Color heroLine;

  @override
  KuralColors copyWith() => this;

  @override
  KuralColors lerp(KuralColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return KuralColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      line: mix(line, other.line),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      hero: [for (var i = 0; i < hero.length; i++) mix(hero[i], other.hero[i])],
      heroLine: mix(heroLine, other.heroLine),
    );
  }
}

extension KuralThemeContext on BuildContext {
  KuralColors get colors => Theme.of(this).extension<KuralColors>()!;
}

ThemeData kuralTheme([KuralColors colors = KuralColors.dark]) {
  final onAccent = colors.brightness == Brightness.dark
      ? colors.background
      : Colors.white;
  final scheme = ColorScheme.fromSeed(
    seedColor: KuralColors.dark.accent,
    brightness: colors.brightness,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: colors.brightness,
    fontFamily: 'PlusJakartaSans',
    scaffoldBackgroundColor: colors.background,
    extensions: [colors],
    colorScheme: scheme.copyWith(
      primary: colors.accent,
      onPrimary: onAccent,
      surface: colors.surface,
      onSurface: colors.text,
      onSurfaceVariant: colors.muted,
      outline: colors.line,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.background,
      foregroundColor: colors.text,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.line),
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surface,
      selectedColor: colors.accentSoft,
      checkmarkColor: colors.accent,
      labelStyle: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontFamilyFallback: const ['NotoSansTamil'],
        color: colors.text,
        fontSize: 13,
      ),
      side: BorderSide(color: colors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      hintStyle: TextStyle(color: colors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.line),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      modalBackgroundColor: colors.surface,
      showDragHandle: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.background,
      indicatorColor: colors.accentSoft,
      labelTextStyle: WidgetStateProperty.all(
        TextStyle(color: colors.muted, fontSize: 11),
      ),
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45),
    ).apply(bodyColor: colors.text, displayColor: colors.text),
  );
}

ButtonStyle primaryButtonStyle() => FilledButton.styleFrom(
  minimumSize: const Size.fromHeight(52),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
);
