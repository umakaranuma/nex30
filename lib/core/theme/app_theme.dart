import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Spacing and shape tokens shared by every screen.
class Gap {
  static const double xs = 4;
  static const double s = 8;
  static const double card = 12;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
  static const double radius = 20;
  static const double pageWidth = 720;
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
    background: Color(0xFF0D1219),
    card: Color(0xFF171F2A),
    border: Color(0xFF293545),
    text: Color(0xFFF5F8FC),
    textMuted: Color(0xFFA8B6C8),
    primary: Color(0xFF45D6A0),
    accent: Color(0xFF61C9E8),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFF43F5E),
    onPrimary: Color(0xFF04130D),
  );

  static const light = AppColors(
    background: Color(0xFFF5F7FA),
    card: Color(0xFFFFFFFF),
    border: Color(0xFFDDE5ED),
    text: Color(0xFF0F172A),
    textMuted: Color(0xFF526176),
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
    // Headings sit tight and body text stays close to its natural spacing;
    // the Material defaults are loose enough to look dated.
    TextStyle? tab(
      TextStyle? s, {
      FontWeight? weight,
      double spacing = 0,
      double? size,
      double? height,
    }) => s?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      fontWeight: weight,
      letterSpacing: spacing,
      fontSize: size,
      height: height,
    );
    const w5 = FontWeight.w500;
    const w6 = FontWeight.w600;
    const w7 = FontWeight.w700;
    const w8 = FontWeight.w800;
    text = text.copyWith(
      displaySmall: tab(text.displaySmall, weight: w8, spacing: -1.2),
      headlineMedium: tab(
        text.headlineMedium,
        weight: w7,
        spacing: -0.8,
        height: 1.15,
      ),
      headlineSmall: tab(
        text.headlineSmall,
        weight: w7,
        spacing: -0.7,
        height: 1.2,
      ),
      titleLarge: tab(
        text.titleLarge,
        weight: w7,
        spacing: -0.3,
        size: 20,
        height: 1.25,
      ),
      titleMedium: tab(
        text.titleMedium,
        weight: w7,
        spacing: -0.2,
        size: 16,
        height: 1.3,
      ),
      titleSmall: tab(
        text.titleSmall,
        weight: w6,
        spacing: -0.1,
        size: 15,
        height: 1.3,
      ),
      bodyLarge: tab(text.bodyLarge, size: 16, height: 1.5),
      bodyMedium: tab(text.bodyMedium, size: 14, height: 1.5),
      bodySmall: tab(
        text.bodySmall,
        size: 13,
        height: 1.4,
      )?.copyWith(color: c.textMuted),
      labelLarge: tab(text.labelLarge, weight: w7, size: 14),
      labelMedium: tab(text.labelMedium, weight: w6),
      labelSmall: tab(text.labelSmall, weight: w5),
    );

    final radius = BorderRadius.circular(Gap.radius);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: color),
    );

    return base.copyWith(
      scaffoldBackgroundColor: c.background,
      visualDensity: VisualDensity.standard,
      textTheme: text,
      extensions: [c],
      splashFactory: InkSparkle.splashFactory,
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
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Gap.m,
          vertical: 18,
        ),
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
          shape: buttonShape,
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          minimumSize: const Size(0, 48),
          side: BorderSide(color: c.border),
          shape: buttonShape,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          shape: buttonShape,
          textStyle: text.labelLarge,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: c.card,
          foregroundColor: c.textMuted,
          selectedBackgroundColor: c.primary.withValues(alpha: 0.16),
          selectedForegroundColor: c.primary,
          side: BorderSide(color: c.border),
          textStyle: text.labelLarge,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.textMuted,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall,
        minVerticalPadding: Gap.card,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.card,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.border),
        ),
        textStyle: text.bodyMedium,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        elevation: 2,
        shape: buttonShape,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.card,
        selectedColor: c.primary.withValues(alpha: 0.16),
        checkmarkColor: c.primary,
        labelStyle: text.labelLarge?.copyWith(color: c.text, fontWeight: w6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        shape: const StadiumBorder(),
        side: WidgetStateBorderSide.resolveWith(
          (s) => BorderSide(
            color: s.contains(WidgetState.selected) ? c.primary : c.border,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.card,
        indicatorColor: c.primary.withValues(alpha: 0.14),
        height: 72,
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
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      dividerColor: c.border,
    );
  }
}
