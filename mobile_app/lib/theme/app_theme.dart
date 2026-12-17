import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// =============================================================
///  InternTrack DESIGN SYSTEM  (docs/SPEC.md section 6) — ONE calm colour system.
///  Every colour of the app lives in this file. Screens use
///  Theme.of(context).colorScheme or context.tokens — never hex values.
///
///  Primary (blue)  light #2563EB · dark #60A5FA  → main buttons, active tab / nav item,
///                   links, stat-card icons, the top header (header uses [AppColors.headerDark] in dark mode).
///  Accent (amber)  #F59E0B → ONLY "needs attention": pending, interview, pinned, unread badges, action counts.
///  Status (chips/badges only): success #16A34A · error #DC2626 · pending = amber.
///  Category colours: ONLY the small category icon (icon tinted, background 12%).
/// =============================================================
class AppColors {
  AppColors._();

  // brand
  static const primary = Color(0xFF2563EB); // blue-600 (light mode)
  static const primaryDarkMode = Color(0xFF60A5FA); // blue-400 (dark mode)
  static const headerDark = Color(0xFF1D4ED8); // blue-700: solid header in dark mode (white text stays readable)
  static const accent = Color(0xFFF59E0B); // amber: needs attention

  // status (small chips / badges only)
  static const success = Color(0xFF16A34A);
  static const error = Color(0xFFDC2626);
  static const pending = accent;
  // dark-mode text tones of the same status colours (readable on #111A2E)
  static const successDarkMode = Color(0xFF4ADE80);
  static const errorDarkMode = Color(0xFFF87171);

  // light neutrals
  static const lightBackground = Color(0xFFF8FAFC);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE2E8F0);
  static const lightText = Color(0xFF0F172A);
  static const lightTextSecondary = Color(0xFF64748B);
  static const lightMuted = Color(0xFFF1F5F9); // input fill / skeleton / neutral chip background
  static const lightOutline = Color(0xFFCBD5E1); // input outline

  // dark neutrals
  static const darkBackground = Color(0xFF0B1220);
  static const darkCard = Color(0xFF111A2E);
  static const darkBorder = Color(0xFF1E293B);
  static const darkText = Color(0xFFF1F5F9);
  static const darkTextSecondary = Color(0xFF94A3B8);
  static const darkMuted = Color(0xFF18233A);
  static const darkOutline = Color(0xFF334155);

  // post reactions (Facebook-style): like = primary blue, love = rose, care = amber
  static const reactionLove = Color(0xFFF43F5E);
  static const reactionCare = accent;

  // fixed colours for things drawn outside the theme (PDF, image overlays)
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
}

/// Colours the Material ColorScheme has no slot for (read with `context.tokens`).
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  /// Solid background of the top header / greeting area (+ white text on it).
  final Color header;
  final Color onHeader;

  /// Status colours for small chips and badges.
  final Color success;
  final Color pending;
  final Color error;

  const AppTokens({
    required this.header,
    required this.onHeader,
    required this.success,
    required this.pending,
    required this.error,
  });

  static const light = AppTokens(
    header: AppColors.primary,
    onHeader: AppColors.white,
    success: AppColors.success,
    pending: AppColors.accent,
    error: AppColors.error,
  );

  static const dark = AppTokens(
    header: AppColors.headerDark,
    onHeader: AppColors.white,
    success: AppColors.successDarkMode,
    pending: AppColors.accent,
    error: AppColors.errorDarkMode,
  );

  @override
  AppTokens copyWith({Color? header, Color? onHeader, Color? success, Color? pending, Color? error}) => AppTokens(
        header: header ?? this.header,
        onHeader: onHeader ?? this.onHeader,
        success: success ?? this.success,
        pending: pending ?? this.pending,
        error: error ?? this.error,
      );

  @override
  AppTokens lerp(AppTokens? other, double t) {
    if (other == null) return this;
    return AppTokens(
      header: Color.lerp(header, other.header, t)!,
      onHeader: Color.lerp(onHeader, other.onHeader, t)!,
      success: Color.lerp(success, other.success, t)!,
      pending: Color.lerp(pending, other.pending, t)!,
      error: Color.lerp(error, other.error, t)!,
    );
  }
}

extension AppTokensX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>() ?? AppTokens.light;
}

/// Spacing scale (8 / 12 / 16 / 24).
class AppSpace {
  AppSpace._();
  static const double xs = 8;
  static const double s = 12;
  static const double m = 16;
  static const double l = 24;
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
  static const double card = 16;
  static const double input = 12;
  static const double button = 12;
  static const double pill = 100;
}

/// Very soft card shadow in light mode, none in dark mode.
List<BoxShadow> softShadow(BuildContext context, {double strength = 1}) {
  if (Theme.of(context).brightness == Brightness.dark) return const [];
  return [
    BoxShadow(
      color: AppColors.lightText.withValues(alpha: 0.04 * strength),
      blurRadius: 8,
      offset: const Offset(0, 2),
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
    onPrimary: AppColors.white,
    primaryContainer: Color(0xFFDBEAFE),
    onPrimaryContainer: Color(0xFF1E3A8A),
    secondary: AppColors.accent,
    onSecondary: AppColors.lightText,
    secondaryContainer: Color(0xFFFEF3C7),
    onSecondaryContainer: Color(0xFF78350F),
    tertiary: AppColors.success,
    onTertiary: AppColors.white,
    error: AppColors.error,
    onError: AppColors.white,
    errorContainer: Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFF7F1D1D),
    surface: AppColors.lightCard,
    onSurface: AppColors.lightText,
    surfaceDim: AppColors.lightMuted,
    surfaceBright: AppColors.lightCard,
    surfaceContainerLowest: AppColors.lightCard,
    surfaceContainerLow: AppColors.lightBackground,
    surfaceContainer: AppColors.lightMuted,
    surfaceContainerHigh: AppColors.lightMuted,
    surfaceContainerHighest: AppColors.lightBorder,
    onSurfaceVariant: AppColors.lightTextSecondary,
    outline: AppColors.lightOutline,
    outlineVariant: AppColors.lightBorder,
    shadow: AppColors.black,
    scrim: AppColors.black,
    inverseSurface: AppColors.lightText,
    onInverseSurface: AppColors.darkText,
    inversePrimary: AppColors.primaryDarkMode,
    surfaceTint: Color(0x00000000),
  );

  static const darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.primaryDarkMode,
    onPrimary: AppColors.darkBackground,
    primaryContainer: AppColors.headerDark,
    onPrimaryContainer: AppColors.white,
    secondary: AppColors.accent,
    onSecondary: AppColors.darkBackground,
    secondaryContainer: Color(0xFF3F2E0C),
    onSecondaryContainer: Color(0xFFFDE68A),
    tertiary: AppColors.successDarkMode,
    onTertiary: AppColors.darkBackground,
    error: AppColors.errorDarkMode,
    onError: AppColors.darkBackground,
    errorContainer: Color(0xFF3F1518),
    onErrorContainer: Color(0xFFFECACA),
    surface: AppColors.darkCard,
    onSurface: AppColors.darkText,
    surfaceDim: AppColors.darkBackground,
    surfaceBright: AppColors.darkMuted,
    surfaceContainerLowest: AppColors.darkBackground,
    surfaceContainerLow: AppColors.darkBackground,
    surfaceContainer: AppColors.darkMuted,
    surfaceContainerHigh: AppColors.darkMuted,
    surfaceContainerHighest: AppColors.darkBorder,
    onSurfaceVariant: AppColors.darkTextSecondary,
    outline: AppColors.darkOutline,
    outlineVariant: AppColors.darkBorder,
    shadow: AppColors.black,
    scrim: AppColors.black,
    inverseSurface: AppColors.darkText,
    onInverseSurface: AppColors.lightText,
    inversePrimary: AppColors.primary,
    surfaceTint: Color(0x00000000),
  );

  /// Tests set this to false (no network font download inside flutter_test).
  static bool useGoogleFonts = true;

  static ThemeData get light => _build(lightScheme, AppColors.lightBackground, AppTokens.light);
  static ThemeData get dark => _build(darkScheme, AppColors.darkBackground, AppTokens.dark);

  static ThemeData _build(ColorScheme cs, Color background, AppTokens tokens) {
    final isLight = cs.brightness == Brightness.light;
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
      extensions: [tokens],
      scaffoldBackgroundColor: background,
      canvasColor: background,
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, fontSize: 22),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 14),
        bodySmall: text.bodySmall?.copyWith(fontSize: 12, color: cs.onSurfaceVariant),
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
        surfaceTintColor: const Color(0x00000000),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: cs.shadow.withValues(alpha: 0.2),
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 19, color: cs.onSurface),
        iconTheme: IconThemeData(color: cs.onSurface),
      ),
      // plain cards: card colour + 1px border + radius 16, very soft shadow in light mode, none in dark
      cardTheme: CardThemeData(
        color: cs.surface,
        surfaceTintColor: const Color(0x00000000),
        elevation: isLight ? 1 : 0,
        shadowColor: AppColors.lightText.withValues(alpha: 0.05),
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
        surfaceTintColor: const Color(0x00000000),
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
        surfaceTintColor: const Color(0x00000000),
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
        surfaceTintColor: const Color(0x00000000),
        showDragHandle: true,
        dragHandleColor: cs.outline,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surface,
        surfaceTintColor: const Color(0x00000000),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 18, color: cs.onSurface),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: cs.surface,
        surfaceTintColor: const Color(0x00000000),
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
            (s) => s.contains(WidgetState.selected) ? const Color(0x00000000) : cs.outline),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? cs.primary : const Color(0x00000000)),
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
        surfaceTintColor: const Color(0x00000000),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }
}
