import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/theme/numriddle_colors.dart';

/// Usage: MaterialApp(theme: buildAppTheme(Brightness.light),
///                    darkTheme: buildAppTheme(Brightness.dark), ...)
/// Requires Flutter 3.27+ (CardThemeData / DialogThemeData).
ThemeData buildAppTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? NumRiddleColors.dark : NumRiddleColors.light;
  const charcoal = Color(0xFF171A18);
  const paper = Color(0xFFFBF8F1);
  final bg = dark ? charcoal : paper;
  final surface = dark ? const Color(0xFF222723) : Colors.white;
  final text = dark ? paper : charcoal;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.primaryStart,
    onPrimary: charcoal,
    secondary: c.logic,
    onSecondary: dark ? charcoal : Colors.white,
    tertiary: c.reward,
    onTertiary: charcoal,
    error: c.streak,
    onError: dark ? charcoal : Colors.white,
    surface: surface,
    onSurface: text,
    surfaceContainerHighest: c.raised,
    outline: c.outline,
    onSurfaceVariant: c.textSecondary,
  );

  final fredoka = GoogleFonts.fredoka().fontFamily;
  final nunito = GoogleFonts.nunito().fontFamily;
  final base = ThemeData(brightness: brightness).textTheme
      .apply(fontFamily: nunito, bodyColor: text, displayColor: text);
  final textTheme = base.copyWith(
    displayLarge: base.displayLarge?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    displayMedium: base.displayMedium?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    headlineLarge: base.headlineLarge?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    headlineMedium: base.headlineMedium?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    headlineSmall: base.headlineSmall?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: base.titleLarge?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: base.titleMedium?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    titleSmall: base.titleSmall?.copyWith(
      fontFamily: nunito,
      fontWeight: FontWeight.w800,
    ),
    bodyLarge: base.bodyLarge?.copyWith(
      fontFamily: nunito,
      fontWeight: FontWeight.w700,
    ),
    bodyMedium: base.bodyMedium?.copyWith(
      fontFamily: nunito,
      fontWeight: FontWeight.w700,
    ),
    bodySmall: base.bodySmall?.copyWith(
      fontFamily: nunito,
      fontWeight: FontWeight.w700,
    ),
    labelLarge: base.labelLarge?.copyWith(
      fontFamily: fredoka,
      fontWeight: FontWeight.w700,
    ),
    labelMedium: base.labelMedium?.copyWith(
      fontFamily: nunito,
      fontWeight: FontWeight.w800,
    ),
    labelSmall: base.labelSmall?.copyWith(
      fontFamily: nunito,
      fontWeight: FontWeight.w800,
    ),
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: textTheme,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.outline, width: 1.5),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: c.raised, shape: shape),
    dividerTheme: DividerThemeData(color: c.outline, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: c.primaryStart.withAlpha(dark ? 60 : 50),
      labelTextStyle: WidgetStatePropertyAll(
        textTheme.labelMedium!.copyWith(
          fontFamily: nunito,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(dark ? charcoal : Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.exact : c.outline,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.raised,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.primaryStart, width: 2),
      ),
    ),
  );
}
