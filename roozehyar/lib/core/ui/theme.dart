/// Design system: warm cream base, deep emerald/teal, cobalt tiles, gold
/// trim, saffron-red accents (matches the graphic asset pack). Full RTL +
/// Vazirmatn. Dark mode variant included.
library;

import 'package:flutter/material.dart';

class AppTheme {
  static const cream = Color(0xFFF8F6EF);
  static const marble = Color(0xFFFFFEFA);
  static const emerald = Color(0xFF0E5B4F);
  static const emeraldDark = Color(0xFF093F36);
  static const teal = Color(0xFF147D6E);
  static const cobalt = Color(0xFF1D4E89);
  static const gold = Color(0xFFB8860B);
  static const goldLight = Color(0xFFE4C666);
  static const saffron = Color(0xFFC0392B);
  static const ink = Color(0xFF21312C);
  static const mint = Color(0xFFDFF0E6);
  static const peach = Color(0xFFF6E4D1);
  static const sky = Color(0xFFE4EEF4);

  static ThemeData light() => _base(Brightness.light);
  static ThemeData dark() => _base(Brightness.dark);

  /// Text and outline colors for secondary UI content.
  ///
  /// Screens should use these instead of fixed black opacities so the same
  /// content remains readable in both light and dark themes.
  static Color secondaryText(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  static Color tertiaryText(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.82);

  static Color subtleSurface(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.04);

  static Color subtleBorder(BuildContext context) =>
      Theme.of(context).colorScheme.outline.withValues(alpha: 0.55);

  static ThemeData _base(Brightness b) {
    final isDark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: emerald,
      brightness: b,
      primary: isDark ? goldLight : emerald,
      secondary: isDark ? const Color(0xFF97BBED) : cobalt,
      surface: isDark ? const Color(0xFF14201D) : marble,
      error: isDark ? const Color(0xFFFFB4A9) : saffron,
    );
    final bg = isDark ? const Color(0xFF0E1715) : cream;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      scaffoldBackgroundColor: bg,
      colorScheme: scheme,
      fontFamily: 'Vazirmatn',
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: isDark ? const Color(0xFFEDE6D4) : ink,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontWeight: FontWeight.w700,
          fontSize: 18,
          color: isDark ? const Color(0xFFEDE6D4) : ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? const Color(0xFF182622) : marble,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: scheme.onSurface.withValues(alpha: isDark ? 0.10 : 0.07),
            width: 0.8,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? goldLight : emerald,
          foregroundColor: isDark ? ink : Colors.white,
          textStyle: const TextStyle(
            fontFamily: 'Vazirmatn',
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: isDark ? goldLight : emerald,
          side: BorderSide(color: isDark ? goldLight : emerald),
          textStyle: const TextStyle(
            fontFamily: 'Vazirmatn',
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? goldLight : teal,
          textStyle: const TextStyle(
            fontFamily: 'Vazirmatn',
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1B2A26) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: goldLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isDark ? gold.withValues(alpha: 0.3) : goldLight,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.35),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF16221F) : Colors.white,
        indicatorColor: cobalt.withValues(alpha: isDark ? 0.22 : 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? cobalt
                : (isDark
                      ? const Color(0xFFCFC7B2)
                      : ink.withValues(alpha: 0.7)),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? cobalt
                : (isDark
                      ? const Color(0xFFCFC7B2)
                      : ink.withValues(alpha: 0.6)),
            size: 24,
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: isDark ? goldLight : emerald,
        inactiveTrackColor: goldLight.withValues(alpha: 0.3),
        thumbColor: saffron,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: (isDark ? goldLight : emerald).withValues(alpha: 0.12),
        side: BorderSide(color: isDark ? goldLight : emerald, width: 0.6),
        labelStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          color: isDark ? goldLight : emeraldDark,
          fontSize: 13,
        ),
      ),
      dividerTheme: DividerThemeData(color: goldLight.withValues(alpha: 0.35)),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF2A3A34) : emerald,
        contentTextStyle: const TextStyle(
          fontFamily: 'Vazirmatn',
          color: Colors.white,
        ),
        behavior: SnackBarBehavior.floating,
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontWeight: FontWeight.w600,
          fontSize: 15,
          color: isDark ? const Color(0xFFEDE6D4) : ink,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 13,
          color: (isDark ? const Color(0xFFBDB5A0) : ink).withValues(
            alpha: 0.75,
          ),
        ),
      ),
    );
  }
}

class Assets {
  static String img(String name) {
    // names: some assets are jpg (opaque backgrounds), rest png
    const jpgs = {
      'persian_garden_archway_background',
      'ramadan_night_mosque_background',
      'app_icon_crescent_bowl',
      'page_scene_dashboard',
      'page_scene_fasting',
      'page_scene_food',
      'page_scene_progress',
      'page_scene_wellbeing',
      'page_scene_missions',
      'page_scene_learning',
      'page_scene_features',
    };
    return 'assets/img/$name.${jpgs.contains(name) ? 'jpg' : 'png'}';
  }
}
