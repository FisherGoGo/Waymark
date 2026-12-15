import 'package:material_ui/material_ui.dart';

@immutable
class WaymarkColors extends ThemeExtension<WaymarkColors> {
  const WaymarkColors({
    required this.canvas,
    required this.surface,
    required this.surfaceAlt,
    required this.hover,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textMuted,
    required this.textQuiet,
    required this.accent,
    required this.accentSecondary,
    required this.accentBg,
    required this.success,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
    required this.violet,
    required this.violetBg,
    required this.isDark,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceAlt;
  final Color hover;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textMuted;
  final Color textQuiet;
  final Color accent;
  final Color accentSecondary;
  final Color accentBg;
  final Color success;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;
  final Color violet;
  final Color violetBg;
  final bool isDark;

  static const light = WaymarkColors(
    canvas: Color(0xFFFAF9F6),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF4F3F0),
    hover: Color(0xFFEDEBE6),
    border: Color(0xFFE4E2DD),
    borderStrong: Color(0xFFC9C6BE),
    textPrimary: Color(0xFF212321),
    textMuted: Color(0xFF535451),
    textQuiet: Color(0xFF707069),
    accent: Color(0xFFBD4025),
    accentSecondary: Color(0xFF94361E),
    accentBg: Color(0xFFFAE9E2),
    success: Color(0xFF0F7651),
    successBg: Color(0xFFE6F7EF),
    warning: Color(0xFFB45309),
    warningBg: Color(0xFFFEF3DC),
    danger: Color(0xFFBE123C),
    dangerBg: Color(0xFFFFE4E8),
    violet: Color(0xFF4D627E),
    violetBg: Color(0xFFE9EEF4),
    isDark: false,
  );

  static const dark = WaymarkColors(
    canvas: Color(0xFF191A1B),
    surface: Color(0xFF212224),
    surfaceAlt: Color(0xFF2B2C2D),
    hover: Color(0xFF343536),
    border: Color(0x2494A3B8),
    borderStrong: Color(0x4294A3B8),
    textPrimary: Color(0xFFF4F2EC),
    textMuted: Color(0xFFCBC9C4),
    textQuiet: Color(0xFFA3A29F),
    accent: Color(0xFFFF9479),
    accentSecondary: Color(0xFFFFBDA5),
    accentBg: Color(0x38EC744D),
    success: Color(0xFF6EE7B7),
    successBg: Color(0x2610B981),
    warning: Color(0xFFFCD34D),
    warningBg: Color(0x29F59E0B),
    danger: Color(0xFFFDA4AF),
    dangerBg: Color(0x26F43F5E),
    violet: Color(0xFFC4B5FD),
    violetBg: Color(0x2E8B5CF6),
    isDark: true,
  );

  @override
  WaymarkColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceAlt,
    Color? hover,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textMuted,
    Color? textQuiet,
    Color? accent,
    Color? accentSecondary,
    Color? accentBg,
    Color? success,
    Color? successBg,
    Color? warning,
    Color? warningBg,
    Color? danger,
    Color? dangerBg,
    Color? violet,
    Color? violetBg,
    bool? isDark,
  }) {
    return WaymarkColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      hover: hover ?? this.hover,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      textQuiet: textQuiet ?? this.textQuiet,
      accent: accent ?? this.accent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      accentBg: accentBg ?? this.accentBg,
      success: success ?? this.success,
      successBg: successBg ?? this.successBg,
      warning: warning ?? this.warning,
      warningBg: warningBg ?? this.warningBg,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      violet: violet ?? this.violet,
      violetBg: violetBg ?? this.violetBg,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  WaymarkColors lerp(ThemeExtension<WaymarkColors>? other, double t) {
    if (other is! WaymarkColors) return this;
    return WaymarkColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      hover: Color.lerp(hover, other.hover, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textQuiet: Color.lerp(textQuiet, other.textQuiet, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      accentBg: Color.lerp(accentBg, other.accentBg, t)!,
      success: Color.lerp(success, other.success, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      violet: Color.lerp(violet, other.violet, t)!,
      violetBg: Color.lerp(violetBg, other.violetBg, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension WaymarkThemeContext on BuildContext {
  WaymarkColors get wm =>
      Theme.of(this).extension<WaymarkColors>() ?? WaymarkColors.light;
}

class WaymarkTheme {
  static const double cardRadius = 8;
  static const double pillRadius = 4;
  static const double sheetRadius = 12;

  static TextStyle tabular(TextStyle base) =>
      base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static ThemeData buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colors = isDark ? WaymarkColors.dark : WaymarkColors.light;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.accent,
      onPrimary: isDark ? const Color(0xFF09152B) : Colors.white,
      primaryContainer: colors.accentBg,
      onPrimaryContainer: colors.accent,
      secondaryContainer: colors.accentBg,
      onSecondaryContainer: colors.accent,
      outline: colors.borderStrong,
      outlineVariant: colors.border,
      surfaceContainer: colors.surface,
      onSurfaceVariant: colors.textMuted,
      secondary: colors.accentSecondary,
      onSecondary: Colors.white,
      error: colors.danger,
      onError: Colors.white,
      surface: colors.surface,
      onSurface: colors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Segoe UI',
      fontFamilyFallback: const [
        'Microsoft YaHei UI',
        'PingFang SC',
        'Waymark Han',
        'Noto Sans CJK SC',
        'Roboto',
      ],
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        backgroundColor: colors.canvas,
        selectedColor: colors.accentBg,
        side: BorderSide.none,
        showCheckmark: false,
        labelStyle: TextStyle(color: colors.textPrimary, fontSize: 13),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          side: BorderSide(color: colors.border),
          selectedBackgroundColor: colors.textPrimary,
          selectedForegroundColor: colors.canvas,
          foregroundColor: colors.textMuted,
        ),
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 380),
      ),
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.canvas,
      dividerColor: colors.border,
      extensions: [colors],
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: colors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sheetRadius),
          side: BorderSide(color: colors.borderStrong),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(sheetRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceAlt,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: colors.accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.accent,
          foregroundColor: isDark ? const Color(0xFF09152B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          side: BorderSide(color: colors.borderStrong),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.accentBg,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colors.accent
                : colors.textMuted,
          ),
        ),
      ),
    );
  }
}
