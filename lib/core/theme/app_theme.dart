import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// 8pt spacing tokens.
class Gap {
  static const double xs = 4;
  static const double s = 8;
  static const double card = 12;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
  static const double radius = 16;
}

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.card,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.primary,
    required this.accent,
    required this.warning,
    required this.danger,
    required this.onPrimary,
  });

  final Color background;
  final Color card;
  final Color border;
  final Color text;
  final Color textMuted;
  final Color primary;
  final Color accent;
  final Color warning;
  final Color danger;
  final Color onPrimary;

  static const dark = AppColors(
    background: Color(0xFF0B0F14),
    card: Color(0xFF141A22),
    border: Color(0xFF232D3B),
    text: Color(0xFFF8FAFC),
    textMuted: Color(0xFF94A3B8),
    primary: Color(0xFF10B981),
    accent: Color(0xFF06B6D4),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFF43F5E),
    onPrimary: Color(0xFF04130D),
  );

  static const light = AppColors(
    background: Color(0xFFF6F8FB),
    card: Color(0xFFFFFFFF),
    border: Color(0xFFE2E8F0),
    text: Color(0xFF0F172A),
    textMuted: Color(0xFF475569),
    primary: Color(0xFF059669),
    accent: Color(0xFF0284C7),
    warning: Color(0xFFD97706),
    danger: Color(0xFFE11D48),
    onPrimary: Color(0xFFFFFFFF),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      card: mix(card, other.card),
      border: mix(border, other.border),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      primary: mix(primary, other.primary),
      accent: mix(accent, other.accent),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      onPrimary: mix(onPrimary, other.onPrimary),
    );
  }
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get texts => Theme.of(this).textTheme;
}

class AppTheme {
  static ThemeData build(Brightness brightness, {bool useGoogleFonts = true}) {
    final isDark = brightness == Brightness.dark;
    final c = isDark ? AppColors.dark : AppColors.light;

    final base = ThemeData(brightness: brightness, useMaterial3: true);
    var text = useGoogleFonts
        ? GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
        : base.textTheme;
    text = text.apply(bodyColor: c.text, displayColor: c.text);
    // Tabular figures stop counters and percentages jittering while animating.
    TextStyle? tab(TextStyle? s, [FontWeight? w]) => s?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      fontWeight: w,
    );
    text = text.copyWith(
      displaySmall: tab(text.displaySmall, FontWeight.w800),
      headlineMedium: tab(text.headlineMedium, FontWeight.w800),
      headlineSmall: tab(text.headlineSmall, FontWeight.w700),
      titleLarge: tab(text.titleLarge, FontWeight.w700),
      titleMedium: tab(text.titleMedium, FontWeight.w700),
      titleSmall: tab(text.titleSmall, FontWeight.w600),
      bodyLarge: tab(text.bodyLarge),
      bodyMedium: tab(text.bodyMedium),
      bodySmall: tab(text.bodySmall)?.copyWith(color: c.textMuted),
      labelLarge: tab(text.labelLarge, FontWeight.w700),
    );

    final radius = BorderRadius.circular(Gap.radius);
    OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: color),
    );

    return base.copyWith(
      scaffoldBackgroundColor: c.background,
      textTheme: text,
      extensions: [c],
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: c.primary,
            brightness: brightness,
          ).copyWith(
            primary: c.primary,
            onPrimary: c.onPrimary,
            secondary: c.accent,
            // Selected chips and segments use the supporting accent.
            secondaryContainer: c.accent.withValues(alpha: 0.18),
            onSecondaryContainer: c.text,
            surfaceContainerLow: c.card,
            surfaceContainer: c.card,
            surfaceContainerHigh: c.card,
            surface: c.background,
            onSurface: c.text,
            error: c.danger,
            outline: c.border,
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.card,
        contentPadding: const EdgeInsets.all(Gap.m),
        hintStyle: TextStyle(color: c.textMuted),
        border: inputBorder(c.border),
        enabledBorder: inputBorder(c.border),
        focusedBorder: inputBorder(c.primary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.card,
        selectedColor: c.accent.withValues(alpha: 0.18),
        side: BorderSide(color: c.border),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.card,
        indicatorColor: c.primary.withValues(alpha: 0.14),
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? c.primary : c.textMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall?.copyWith(
            color: s.contains(WidgetState.selected) ? c.primary : c.textMuted,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.background,
        showDragHandle: true,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      dividerColor: c.border,
    );
  }
}
