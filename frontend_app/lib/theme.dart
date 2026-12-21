import 'package:flutter/material.dart';

class HomiesColors {
  // ── Surfaces (light) ──────────────────────────────────────────────────────
  static const bg       = Color(0xFFF0EEE8);  // warm linen — earthy, not clinical
  static const surface  = Color(0xFFFEFDF9);  // warm white
  static const surface2 = Color(0xFFF3F1EB);  // recessed warm surface

  // ── Surfaces (dark) ───────────────────────────────────────────────────────
  static const bgDark       = Color(0xFF1C1A17);
  static const surfaceDark  = Color(0xFF252320);
  static const surface2Dark = Color(0xFF2E2C28);

  // ── Text (dark) ───────────────────────────────────────────────────────────
  static const textDark      = Color(0xFFEDEAE2);
  static const textDimDark   = Color(0xFF9B948A);
  static const borderDark    = Color(0xFF3A3730);

  // ── Text ──────────────────────────────────────────────────────────────────
  static const text      = Color(0xFF1C1A16);  // warm near-black
  static const textDim   = Color(0xFF6B6258);  // warm stone
  static const textFaint = Color(0xFFACA49A);  // warm muted

  // ── Borders ───────────────────────────────────────────────────────────────
  static const border       = Color(0xFFDDD6CC);
  static const borderStrong = Color(0xFFC2BAAE);

  // ── Accent: terracotta coral ────────────────────────────────────────────────
  // Matches the marketing site's brand color exactly (frontend_web
  // index.css --accent/--accent-strong) so the app and the landing page
  // read as the same product instead of two different palettes.
  static const accent       = Color(0xFFE85A4F);
  static const accentSoft   = Color(0x1AE85A4F);
  static const accentBorder = Color(0x44E85A4F);
  static const accentStrong = Color(0xFFC8473D);
  // Your own chat bubbles: a soft coral tint with ink text.
  static const bubbleMine   = Color(0xFFF7DCD6);

  // ── OK / success: vivid forest (distinct shade from accent) ───────────────
  static const ok       = Color(0xFF27784B);
  static const okSoft   = Color(0x1627784B);
  static const okBorder = Color(0x4427784B);

  // ── Warning: warm amber ───────────────────────────────────────────────────
  static const warn       = Color(0xFFA07320);
  static const warnSoft   = Color(0x16A07320);
  static const warnBorder = Color(0x44A07320);

  // ── Danger: purple (was muted brick red — swapped app-wide on request) ────
  // Same hue as the decorative `purple` below, used deliberately so danger
  // and web-brand purple read as one consistent color rather than two.
  static const danger       = Color(0xFF8B5CF6);
  static const dangerSoft   = Color(0x168B5CF6);
  static const dangerBorder = Color(0x448B5CF6);

  // ── Decorative multi-color accents ─────────────────────────────────────────
  // Warm & calm redesign: the hues are muted (sage, ochre, rose, slate) so
  // category colours sit quietly beside the single coral brand accent.
  // Same 6-color set as the marketing site's --lp-1..--lp-6 (Landing.css):
  // lp-1 is `accent` above (coral), the rest are named here. Used to tell
  // sections/categories apart by color (Finance
  // categories, Home dashboard modules) — ok/warn/danger stay reserved for
  // actual status meaning, never repurposed for decoration.
  static const teal       = Color(0xFF4F8A78); // lp-2
  static const tealSoft   = Color(0x164F8A78);
  static const tealBorder = Color(0x444F8A78);

  static const purple       = Color(0xFF8B5CF6); // lp-3
  static const purpleSoft   = Color(0x168B5CF6);
  static const purpleBorder = Color(0x448B5CF6);

  static const gold       = Color(0xFFC0892F); // lp-4
  static const goldSoft   = Color(0x16C0892F);
  static const goldBorder = Color(0x44C0892F);

  static const pink       = Color(0xFFC4677D); // lp-5
  static const pinkSoft   = Color(0x16C4677D);
  static const pinkBorder = Color(0x44C4677D);

  static const blue       = Color(0xFF5D7C9E); // lp-6
  static const blueSoft   = Color(0x165D7C9E);
  static const blueBorder = Color(0x445D7C9E);
}

ThemeData buildHomiesTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: HomiesColors.accent,
    primary: HomiesColors.accent,
    surface: HomiesColors.surface,
    onSurface: HomiesColors.text,
    // Material 3 otherwise derives its own `error` role from the seed color,
    // ignoring HomiesColors.danger entirely — that default is a baked-in red
    // regardless of seed, and it's what things like a TextField's error
    // message color fall back to unless pinned here.
    error: HomiesColors.danger,
    onError: Colors.white,
    errorContainer: HomiesColors.dangerSoft,
    onErrorContainer: HomiesColors.danger,
    brightness: Brightness.light,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: HomiesColors.bg,

    textTheme: const TextTheme(
      headlineLarge:  TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: HomiesColors.text,    letterSpacing: -0.6, height: 1.2),
      headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: HomiesColors.text,    letterSpacing: -0.4, height: 1.25),
      titleLarge:     TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: HomiesColors.text,    letterSpacing: -0.2),
      titleMedium:    TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: HomiesColors.text),
      bodyLarge:      TextStyle(fontSize: 15, color: HomiesColors.text,    height: 1.55),
      bodyMedium:     TextStyle(fontSize: 14, color: HomiesColors.text,    height: 1.5),
      bodySmall:      TextStyle(fontSize: 12, color: HomiesColors.textDim, height: 1.45),
      labelLarge:     TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: HomiesColors.text),
      labelMedium:    TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: HomiesColors.textDim),
      labelSmall:     TextStyle(fontSize: 11, color: HomiesColors.textFaint, letterSpacing: 0.2),
    ),

    cardTheme: CardThemeData(
      color: HomiesColors.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: HomiesColors.border),
      ),
      margin: const EdgeInsets.symmetric(vertical: 3),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: HomiesColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.danger, width: 1.5),
      ),
      hintStyle: const TextStyle(color: HomiesColors.textFaint, fontSize: 14),
      labelStyle: const TextStyle(color: HomiesColors.textDim, fontSize: 13),
    ),

    appBarTheme: const AppBarTheme(
      backgroundColor: HomiesColors.bg,
      foregroundColor: HomiesColors.text,
      titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: HomiesColors.text, letterSpacing: -0.2),
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: HomiesColors.text, size: 22),
      titleSpacing: 0,
    ),

    dividerTheme: const DividerThemeData(color: HomiesColors.border, thickness: 1, space: 16),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: HomiesColors.accent,
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: HomiesColors.text,
        backgroundColor: HomiesColors.surface2,
        side: const BorderSide(color: HomiesColors.borderStrong),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: HomiesColors.accent,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),

    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: HomiesColors.surface,
      selectedItemColor: HomiesColors.accent,
      unselectedItemColor: HomiesColors.textFaint,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
      selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      unselectedLabelStyle: TextStyle(fontSize: 11),
    ),

    chipTheme: const ChipThemeData(
      labelPadding: EdgeInsets.symmetric(horizontal: 4),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      shape: StadiumBorder(),
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: HomiesColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 8,
      shadowColor: const Color(0x28000000),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: HomiesColors.surface,
      elevation: 0,
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: HomiesColors.text,
      contentTextStyle: const TextStyle(color: Color(0xFFEFEDE8), fontSize: 13, height: 1.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? HomiesColors.accent : HomiesColors.textFaint),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? HomiesColors.accentSoft : const Color(0xFFE0DDD8)),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

ThemeData buildHomiesDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: HomiesColors.accent,
    primary: HomiesColors.accent,
    surface: HomiesColors.surfaceDark,
    onSurface: HomiesColors.textDark,
    // Same override as the light theme — pin Material's auto-derived error
    // role to our purple danger color instead of its default red.
    error: HomiesColors.danger,
    onError: Colors.white,
    errorContainer: HomiesColors.dangerSoft,
    onErrorContainer: HomiesColors.danger,
    brightness: Brightness.dark,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: HomiesColors.bgDark,

    textTheme: const TextTheme(
      headlineLarge:  TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: HomiesColors.textDark,    letterSpacing: -0.6, height: 1.2),
      headlineMedium: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: HomiesColors.textDark,    letterSpacing: -0.4, height: 1.25),
      titleLarge:     TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: HomiesColors.textDark,    letterSpacing: -0.2),
      titleMedium:    TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: HomiesColors.textDark),
      bodyLarge:      TextStyle(fontSize: 15, color: HomiesColors.textDark,    height: 1.55),
      bodyMedium:     TextStyle(fontSize: 14, color: HomiesColors.textDark,    height: 1.5),
      bodySmall:      TextStyle(fontSize: 12, color: HomiesColors.textDimDark, height: 1.45),
      labelLarge:     TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: HomiesColors.textDark),
      labelMedium:    TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: HomiesColors.textDimDark),
      labelSmall:     TextStyle(fontSize: 11, color: HomiesColors.textDimDark, letterSpacing: 0.2),
    ),

    cardTheme: CardThemeData(
      color: HomiesColors.surfaceDark,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: HomiesColors.borderDark),
      ),
      margin: const EdgeInsets.symmetric(vertical: 3),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: HomiesColors.surface2Dark,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.borderDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HomiesColors.danger, width: 1.5),
      ),
      hintStyle: const TextStyle(color: HomiesColors.textDimDark, fontSize: 14),
      labelStyle: const TextStyle(color: HomiesColors.textDimDark, fontSize: 13),
    ),

    appBarTheme: const AppBarTheme(
      backgroundColor: HomiesColors.surfaceDark,
      foregroundColor: HomiesColors.textDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: HomiesColors.textDark, size: 22),
      titleSpacing: 0,
    ),

    dividerTheme: const DividerThemeData(color: HomiesColors.borderDark, thickness: 1, space: 16),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: HomiesColors.accent,
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: HomiesColors.textDark,
        side: const BorderSide(color: HomiesColors.borderDark),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: HomiesColors.accent,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),

    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: HomiesColors.surfaceDark,
      selectedItemColor: HomiesColors.accent,
      unselectedItemColor: HomiesColors.textDimDark,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
      selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      unselectedLabelStyle: TextStyle(fontSize: 11),
    ),

    chipTheme: const ChipThemeData(
      labelPadding: EdgeInsets.symmetric(horizontal: 4),
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      shape: StadiumBorder(),
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: HomiesColors.surfaceDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 8,
      shadowColor: const Color(0x50000000),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: HomiesColors.surfaceDark,
      elevation: 0,
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: HomiesColors.textDark,
      contentTextStyle: const TextStyle(color: HomiesColors.bgDark, fontSize: 13, height: 1.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 4,
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? HomiesColors.accent : HomiesColors.textDimDark),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? HomiesColors.accentSoft : HomiesColors.borderDark),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
