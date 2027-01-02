import 'package:flutter/material.dart';

/// CalyxChat Design System v1.0 color palette extension supporting
/// seamless Light and Dark adaptive modes matching the brand mockups.
@immutable
class CalyxColors extends ThemeExtension<CalyxColors> {
  const CalyxColors({
    required this.canvas,
    required this.sidebar,
    required this.surface,
    required this.surfaceElevated,
    required this.cardBorder,
    required this.accent,
    required this.accentSoft,
    required this.accentGlow,
    required this.outgoingBubble,
    required this.outgoingText,
    required this.incomingBubble,
    required this.incomingText,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.danger,
    required this.bannerBg,
    required this.bannerText,
  });

  final Color canvas;
  final Color sidebar;
  final Color surface;
  final Color surfaceElevated;
  final Color cardBorder;
  final Color accent;
  final Color accentSoft;
  final Color accentGlow;
  final Color outgoingBubble;
  final Color outgoingText;
  final Color incomingBubble;
  final Color incomingText;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color danger;
  final Color bannerBg;
  final Color bannerText;

  static const CalyxColors dark = CalyxColors(
    canvas: Color(0xFF0A1714),
    sidebar: Color(0xFF0D1E19),
    surface: Color(0xFF122520),
    surfaceElevated: Color(0xFF1A322B),
    cardBorder: Color(0xFF213D34),
    accent: Color(0xFF22C57B),
    accentSoft: Color(0xFF164334),
    accentGlow: Color(0xFF34E89E),
    outgoingBubble: Color(0xFF1E6E52),
    outgoingText: Color(0xFFF3FBF7),
    incomingBubble: Color(0xFF172B25),
    incomingText: Color(0xFFECF7F2),
    textPrimary: Color(0xFFF2FBF7),
    textSecondary: Color(0xFFA0B8B0),
    textMuted: Color(0xFF6B857C),
    danger: Color(0xFFEF5350),
    bannerBg: Color(0xFF132D25),
    bannerText: Color(0xFF6EE7B7),
  );

  static const CalyxColors light = CalyxColors(
    canvas: Color(0xFFF3FAF6),
    sidebar: Color(0xFFF8FCFA),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEAF3EE),
    cardBorder: Color(0xFFD9EAE1),
    accent: Color(0xFF188E55),
    accentSoft: Color(0xFFDDF4E7),
    accentGlow: Color(0xFF26B872),
    outgoingBubble: Color(0xFF279563),
    outgoingText: Color(0xFFFFFFFF),
    incomingBubble: Color(0xFFFFFFFF),
    incomingText: Color(0xFF10251E),
    textPrimary: Color(0xFF0E211B),
    textSecondary: Color(0xFF536B62),
    textMuted: Color(0xFF7E968D),
    danger: Color(0xFFD93B3B),
    bannerBg: Color(0xFFE3F4EC),
    bannerText: Color(0xFF146B42),
  );

  @override
  CalyxColors copyWith({
    Color? canvas,
    Color? sidebar,
    Color? surface,
    Color? surfaceElevated,
    Color? cardBorder,
    Color? accent,
    Color? accentSoft,
    Color? accentGlow,
    Color? outgoingBubble,
    Color? outgoingText,
    Color? incomingBubble,
    Color? incomingText,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? danger,
    Color? bannerBg,
    Color? bannerText,
  }) {
    return CalyxColors(
      canvas: canvas ?? this.canvas,
      sidebar: sidebar ?? this.sidebar,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      cardBorder: cardBorder ?? this.cardBorder,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentGlow: accentGlow ?? this.accentGlow,
      outgoingBubble: outgoingBubble ?? this.outgoingBubble,
      outgoingText: outgoingText ?? this.outgoingText,
      incomingBubble: incomingBubble ?? this.incomingBubble,
      incomingText: incomingText ?? this.incomingText,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      danger: danger ?? this.danger,
      bannerBg: bannerBg ?? this.bannerBg,
      bannerText: bannerText ?? this.bannerText,
    );
  }

  @override
  CalyxColors lerp(ThemeExtension<CalyxColors>? other, double t) {
    if (other is! CalyxColors) return this;
    return CalyxColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
      outgoingBubble: Color.lerp(outgoingBubble, other.outgoingBubble, t)!,
      outgoingText: Color.lerp(outgoingText, other.outgoingText, t)!,
      incomingBubble: Color.lerp(incomingBubble, other.incomingBubble, t)!,
      incomingText: Color.lerp(incomingText, other.incomingText, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      bannerBg: Color.lerp(bannerBg, other.bannerBg, t)!,
      bannerText: Color.lerp(bannerText, other.bannerText, t)!,
    );
  }
}

extension CalyxThemeContext on BuildContext {
  CalyxColors get calyx => Theme.of(this).extension<CalyxColors>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  List<Shadow> get floatingShadows => isDark
      ? <Shadow>[
          Shadow(
            color: Colors.black.withValues(alpha: 0.72),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
          Shadow(
            color: calyx.accent.withValues(alpha: 0.16),
            blurRadius: 14,
          ),
        ]
      : <Shadow>[
          Shadow(
            color: const Color(0xFF0E211B).withValues(alpha: 0.18),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
          Shadow(
            color: const Color(0xFF0E211B).withValues(alpha: 0.08),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ];
}

Widget calyxFloatingTextLayer(BuildContext context, Widget child) {
  final List<Shadow> shadows = context.floatingShadows;
  return IconTheme.merge(
    data: IconThemeData(shadows: shadows),
    child: DefaultTextStyle.merge(
      style: TextStyle(shadows: shadows),
      child: child,
    ),
  );
}

InputDecoration calyxTransparentSearchDecoration(
  BuildContext context, {
  required String hintText,
  IconData prefixIcon = Icons.search_rounded,
  bool isDense = false,
}) {
  final CalyxColors c = context.calyx;
  return InputDecoration(
    hintText: hintText,
    isDense: isDense,
    filled: true,
    fillColor: Colors.transparent,
    hintStyle: TextStyle(
      color: c.textMuted,
      fontSize: 14,
      shadows: context.floatingShadows,
    ),
    prefixIcon: Icon(
      prefixIcon,
      color: c.textMuted,
      size: isDense ? 18 : 20,
      shadows: context.floatingShadows,
    ),
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: c.accent.withValues(alpha: 0.45), width: 1.2),
    ),
  );
}

class CalyxTheme {
  static ThemeData build(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final CalyxColors palette = isDark ? CalyxColors.dark : CalyxColors.light;

    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: Colors.white,
      secondary: palette.accentGlow,
      onSecondary: const Color(0xFF062118),
      error: palette.danger,
      onError: Colors.white,
      surface: palette.surface,
      onSurface: palette.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.canvas,
      canvasColor: palette.canvas,
      cardColor: palette.surface,
      dividerColor: palette.cardBorder,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          return Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          if (states.contains(WidgetState.selected)) return palette.accent;
          return palette.cardBorder;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceElevated,
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: palette.cardBorder.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.accent, width: 1.4),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
    );
  }
}
