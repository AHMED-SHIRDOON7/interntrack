import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// =============================================================
///  InternTrack DESIGN SYSTEM  (docs/SPEC.md section 6)
///  Brand (UI chrome): Primary #1565C0 · Secondary #F59E0B
///  Category palette: ONLY for category icons, chips, card accents, charts.
///  Error red: only validation errors + destructive actions.
///  Screens use Theme.of(context).colorScheme — no hardcoded colors.
/// =============================================================
class AppColors {
  AppColors._();

  // brand
  static const primary = Color(0xFF1565C0);
  static const primaryDark = Color(0xFF0D47A1);
  static const primaryLightTone = Color(0xFF5B9BF0); // same blue, lighter (dark-mode contrast)
  static const secondary = Color(0xFFF59E0B);

  // neutrals (slate)
  static const slate50 = Color(0xFFF8FAFC);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
  static const slate800 = Color(0xFF1E293B);
  static const slate900 = Color(0xFF0F172A);

  // dark mode (SPEC): background #0B1220, surface #151E2E
  static const darkBackground = Color(0xFF0B1220);
  static const darkSurface = Color(0xFF151E2E);
  static const darkSurfaceHigh = Color(0xFF1F2A3D);
  static const darkSurfaceHighest = Color(0xFF2A3650);

  // post reactions (Facebook-style): like = primary blue, love = rose, care = amber
  static const reactionLove = Color(0xFFF43F5E);
  static const reactionCare = Color(0xFFF59E0B);

  // error (validation + destructive only)
  static const error = Color(0xFFD32F2F);
  static const errorDarkMode = Color(0xFFF87171);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryDark],
  );
  static const accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, secondary],
  );
}

/// Vibrant category accents (SPEC section 6).
class CategoryPalette {
  CategoryPalette._();
  static const it = Color(0xFF6366F1);
  static const finance = Color(0xFF10B981);
  static const health = Color(0xFFEC4899);
  static const engineering = Color(0xFFF97316);
  static const telecom = Color(0xFF0EA5E9);
  static const ngo = Color(0xFF8B5CF6);
  static const media = Color(0xFFF43F5E);
  static const education = Color(0xFF14B8A6);

  static const all = [it, finance, health, engineering, telecom, ngo, media, education];

  /// Colour choices in the coordinator's category form: the 8 defaults + extra category tones.
  static const picker = [
    ...all,
    Color(0xFF84CC16), // lime
    Color(0xFF06B6D4), // cyan
    Color(0xFF3B82F6), // blue
    Color(0xFFA855F7), // purple
    Color(0xFFD946EF), // fuchsia
    Color(0xFFEAB308), // yellow
    Color(0xFF78716C), // stone
    Color(0xFF0D9488), // dark teal
  ];

  static String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// "#6366F1" → Color (falls back to primary).
  static Color parse(String? hex) {
    final h = (hex ?? '').replaceFirst('#', '');
    final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
    return v == null ? AppColors.primary : Color(v);
  }
}

class AppRadius {
  AppRadius._();
  static const double card = 20;
  static const double input = 14;
  static const double button = 14;
  static const double pill = 100;
}

/// Soft shadow used by cards.
List<BoxShadow> softShadow(BuildContext context, {double strength = 1}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return [
    BoxShadow(
      color: (dark ? Colors.black : AppColors.slate900).withValues(alpha: (dark ? 0.35 : 0.06) * strength),
      blurRadius: 18,
      offset: const Offset(0, 6),
    ),
  ];
}

/// Fade + slight slide page transition (all platforms).
class FadeSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

class AppTheme {
  AppTheme._();

  static const lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFDCE8F8),
    onPrimaryContainer: AppColors.primaryDark,
    secondary: AppColors.secondary,
    onSecondary: AppColors.slate900,
    secondaryContainer: Color(0xFFFEF3C7),
    onSecondaryContainer: Color(0xFF78350F),
    tertiary: AppColors.primary,
    onTertiary: Colors.white,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: Color(0xFFFDECEC),
    onErrorContainer: Color(0xFF8C1D1D),
    surface: Colors.white,
    onSurface: AppColors.slate900,
    surfaceDim: AppColors.slate100,
    surfaceBright: Colors.white,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: AppColors.slate50,
    surfaceContainer: AppColors.slate100,
    surfaceContainerHigh: AppColors.slate100,
    surfaceContainerHighest: AppColors.slate200,
    onSurfaceVariant: AppColors.slate500,
    outline: AppColors.slate300,
    outlineVariant: AppColors.slate200,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: AppColors.slate800,
    onInverseSurface: AppColors.slate100,
    inversePrimary: Color(0xFF90CAF9),
    surfaceTint: Colors.transparent,
  );

  static const darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.primaryLightTone,
    onPrimary: AppColors.darkBackground,
    primaryContainer: AppColors.primary,
    onPrimaryContainer: Colors.white,
    secondary: AppColors.secondary,
    onSecondary: AppColors.darkBackground,
    secondaryContainer: Color(0xFF4A3410),
    onSecondaryContainer: Color(0xFFFDE68A),
    tertiary: AppColors.primaryLightTone,
    onTertiary: AppColors.darkBackground,
    error: AppColors.errorDarkMode,
    onError: AppColors.darkBackground,
    errorContainer: Color(0xFF4C1D1D),
    onErrorContainer: Color(0xFFFFCDD2),
    surface: AppColors.darkSurface,
    onSurface: AppColors.slate50,
    surfaceDim: AppColors.darkBackground,
    surfaceBright: AppColors.darkSurfaceHighest,
    surfaceContainerLowest: AppColors.darkBackground,
    surfaceContainerLow: AppColors.darkBackground,
    surfaceContainer: AppColors.darkSurfaceHigh,
    surfaceContainerHigh: AppColors.darkSurfaceHigh,
    surfaceContainerHighest: AppColors.darkSurfaceHighest,
    onSurfaceVariant: AppColors.slate400,
    outline: AppColors.slate600,
    outlineVariant: Color(0xFF26324A),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: AppColors.slate100,
    onInverseSurface: AppColors.slate900,
    inversePrimary: AppColors.primary,
    surfaceTint: Colors.transparent,
  );

  /// Tests set this to false (no network font download inside flutter_test).
  static bool useGoogleFonts = true;

  static ThemeData get light => _build(lightScheme, AppColors.slate50);
  static ThemeData get dark => _build(darkScheme, AppColors.darkBackground);

  static ThemeData _build(ColorScheme cs, Color background) {
    final base = ThemeData(useMaterial3: true, colorScheme: cs, brightness: cs.brightness);
    final text = (useGoogleFonts ? GoogleFonts.poppinsTextTheme(base.textTheme) : base.textTheme)
        .apply(bodyColor: cs.onSurface, displayColor: cs.onSurface);
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: BorderSide(color: cs.outline),
    );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button));
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
    final buttonText = text.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 14.5);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      canvasColor: background,
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeSlidePageTransitionsBuilder(),
        TargetPlatform.iOS: FadeSlidePageTransitionsBuilder(),
        TargetPlatform.windows: FadeSlidePageTransitionsBuilder(),
        TargetPlatform.linux: FadeSlidePageTransitionsBuilder(),
        TargetPlatform.macOS: FadeSlidePageTransitionsBuilder(),
      }),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: cs.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: cs.shadow.withValues(alpha: 0.2),
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 19, color: cs.onSurface),
        iconTheme: IconThemeData(color: cs.onSurface),
      ),
      cardTheme: CardThemeData(
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: cs.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(borderSide: BorderSide(color: cs.primary, width: 2)),
        errorBorder: inputBorder.copyWith(borderSide: BorderSide(color: cs.error)),
        focusedErrorBorder: inputBorder.copyWith(borderSide: BorderSide(color: cs.error, width: 2)),
        disabledBorder: inputBorder.copyWith(borderSide: BorderSide(color: cs.outlineVariant)),
        prefixIconColor: cs.onSurfaceVariant,
        suffixIconColor: cs.onSurfaceVariant,
        labelStyle: TextStyle(color: cs.onSurfaceVariant),
        hintStyle: TextStyle(color: cs.onSurfaceVariant.withValues(alpha: 0.8)),
        errorMaxLines: 2,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          minimumSize: const Size(64, 48),
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          minimumSize: const Size(64, 48),
          textStyle: buttonText,
          foregroundColor: cs.primary,
          side: BorderSide(color: cs.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: buttonShape, textStyle: buttonText?.copyWith(fontSize: 13.5)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        extendedTextStyle: buttonText,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: cs.primary,
          selectedForegroundColor: cs.onPrimary,
          foregroundColor: cs.onSurface,
          side: BorderSide(color: cs.outline),
          shape: buttonShape,
          minimumSize: const Size(0, 46),
          textStyle: buttonText?.copyWith(fontSize: 13),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: cs.primary.withValues(alpha: cs.brightness == Brightness.light ? 0.12 : 0.22),
        indicatorShape: const StadiumBorder(),
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? cs.primary : cs.onSurfaceVariant),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? cs.primary : cs.onSurfaceVariant,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: cs.primary,
        unselectedLabelColor: cs.onSurfaceVariant,
        indicatorColor: cs.primary,
        dividerColor: cs.outlineVariant,
        labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w500),
        tabAlignment: TabAlignment.start,
        indicatorSize: TabBarIndicatorSize.label,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(topRight: Radius.circular(28), bottomRight: Radius.circular(28)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: cs.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        selectedColor: cs.primary,
        selectedTileColor: cs.primary.withValues(alpha: 0.10),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: cs.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: cs.onInverseSurface),
        actionTextColor: cs.secondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        elevation: 2,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: cs.outlineVariant),
        backgroundColor: cs.surface,
        selectedColor: cs.primary,
        checkmarkColor: cs.onPrimary,
        labelStyle: text.labelMedium?.copyWith(
          color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? cs.onPrimary : cs.onSurface),
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w600, fontSize: 13),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        showCheckmark: false,
      ),
      badgeTheme: BadgeThemeData(backgroundColor: cs.secondary, textColor: cs.onSecondary),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: cs.outline,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 18, color: cs.onSurface),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: cs.primary,
        linearTrackColor: cs.surfaceContainerHighest,
        circularTrackColor: cs.surfaceContainerHighest,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cs.onPrimary : cs.outline),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? cs.primary : cs.surfaceContainerHighest),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Colors.transparent : cs.outline),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cs.primary : Colors.transparent),
        checkColor: WidgetStatePropertyAll(cs.onPrimary),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: cs.primary,
        thumbColor: cs.primary,
        inactiveTrackColor: cs.surfaceContainerHighest,
        valueIndicatorColor: cs.primary,
        valueIndicatorTextStyle: TextStyle(color: cs.onPrimary),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: cs.primary,
        collapsedIconColor: cs.onSurfaceVariant,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }
}
