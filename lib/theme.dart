import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppSpacing {
  // Spacing values
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;

  // Edge insets shortcuts
  static const EdgeInsets paddingXs = EdgeInsets.all(xs);
  static const EdgeInsets paddingSm = EdgeInsets.all(sm);
  static const EdgeInsets paddingMd = EdgeInsets.all(md);
  static const EdgeInsets paddingLg = EdgeInsets.all(lg);
  static const EdgeInsets paddingXl = EdgeInsets.all(xl);

  // Horizontal padding
  static const EdgeInsets horizontalXs = EdgeInsets.symmetric(horizontal: xs);
  static const EdgeInsets horizontalSm = EdgeInsets.symmetric(horizontal: sm);
  static const EdgeInsets horizontalMd = EdgeInsets.symmetric(horizontal: md);
  static const EdgeInsets horizontalLg = EdgeInsets.symmetric(horizontal: lg);
  static const EdgeInsets horizontalXl = EdgeInsets.symmetric(horizontal: xl);

  // Vertical padding
  static const EdgeInsets verticalXs = EdgeInsets.symmetric(vertical: xs);
  static const EdgeInsets verticalSm = EdgeInsets.symmetric(vertical: sm);
  static const EdgeInsets verticalMd = EdgeInsets.symmetric(vertical: md);
  static const EdgeInsets verticalLg = EdgeInsets.symmetric(vertical: lg);
  static const EdgeInsets verticalXl = EdgeInsets.symmetric(vertical: xl);
}

/// Border radius constants for consistent rounded corners
class AppRadius {
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
}

// =============================================================================
// TEXT STYLE EXTENSIONS
// =============================================================================

/// Extension to add text style utilities to BuildContext
/// Access via context.textStyles
extension TextStyleContext on BuildContext {
  TextTheme get textStyles => Theme.of(this).textTheme;
}

/// Helper methods for common text style modifications
extension TextStyleExtensions on TextStyle {
  /// Make text bold
  TextStyle get bold => copyWith(fontWeight: FontWeight.bold);

  /// Make text semi-bold
  TextStyle get semiBold => copyWith(fontWeight: FontWeight.w600);

  /// Make text medium weight
  TextStyle get medium => copyWith(fontWeight: FontWeight.w500);

  /// Make text normal weight
  TextStyle get normal => copyWith(fontWeight: FontWeight.w400);

  /// Make text light
  TextStyle get light => copyWith(fontWeight: FontWeight.w300);

  /// Add custom color
  TextStyle withColor(Color color) => copyWith(color: color);

  /// Add custom size
  TextStyle withSize(double size) => copyWith(fontSize: size);
}

// =============================================================================
// COLORS
// =============================================================================

/// Brand palette inspired by leading financial apps (trust, growth, clarity)
class BrandColors {
  // Primary blue (trust, stability, finance) - más vibrante
  static const blue = Color(0xFF0066FF); // Azul financiero moderno
  static const blueDark = Color(0xFF0052CC);
  static const blueLight = Color(0xFF4D94FF);

  // Success/positive green (money, growth, profits)
  static const green = Color(0xFF00C853); // Verde éxito más brillante
  static const greenDark = Color(0xFF00A843);
  static const greenLight = Color(0xFF69F0AE);

  // Warning/pending orange (alertas, pendientes)
  static const orange = Color(0xFFFF9500);
  static const orangeLight = Color(0xFFFFB84D);
  
  // Error/debt red (deudas, errores)
  static const red = Color(0xFFFF3B30);
  static const redLight = Color(0xFFFF6259);

  // Neutral grays
  static const gray50 = Color(0xFFFAFAFA);
  static const gray100 = Color(0xFFF5F5F5);
  static const gray200 = Color(0xFFEEEEEE);
  static const gray300 = Color(0xFFE0E0E0);
  static const gray400 = Color(0xFFBDBDBD);
  static const gray500 = Color(0xFF9E9E9E);
  static const gray600 = Color(0xFF757575);
  static const gray700 = Color(0xFF616161);
  static const gray800 = Color(0xFF424242);
  static const gray900 = Color(0xFF212121);
}

/// Modern light mode colors inspired by top financial apps
class LightModeColors {
  // Primary: Azul financiero vibrante
  static const lightPrimary = BrandColors.blue;
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightPrimaryContainer = Color(0xFFE3F2FD);
  static const lightOnPrimaryContainer = Color(0xFF001D35);

  // Secondary: Gris neutro profesional
  static const lightSecondary = BrandColors.gray600;
  static const lightOnSecondary = Color(0xFFFFFFFF);

  // Tertiary: Verde para éxito/balance positivo
  static const lightTertiary = BrandColors.green;
  static const lightOnTertiary = Color(0xFFFFFFFF);

  // Error colors
  static const lightError = BrandColors.red;
  static const lightOnError = Color(0xFFFFFFFF);
  static const lightErrorContainer = Color(0xFFFFEBEE);
  static const lightOnErrorContainer = Color(0xFF410002);

  // Surface and background: Blanco puro con sutiles grises
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightOnSurface = BrandColors.gray900;
  static const lightBackground = BrandColors.gray50;
  static const lightSurfaceVariant = BrandColors.gray100;
  static const lightOnSurfaceVariant = BrandColors.gray600;

  // Outline and shadow
  static const lightOutline = BrandColors.gray300;
  static const lightShadow = Color(0xFF000000);
  static const lightInversePrimary = BrandColors.blueLight;
}

/// Dark mode colors - profesional y moderno
class DarkModeColors {
  // Primary blue - más brillante en dark mode
  static const darkPrimary = BrandColors.blueLight;
  static const darkOnPrimary = Color(0xFF001D35);
  static const darkPrimaryContainer = Color(0xFF1A3A52);
  static const darkOnPrimaryContainer = Color(0xFFB3E5FC);

  // Secondary: gris neutro
  static const darkSecondary = BrandColors.gray400;
  static const darkOnSecondary = BrandColors.gray900;

  // Tertiary: verde éxito
  static const darkTertiary = BrandColors.greenLight;
  static const darkOnTertiary = Color(0xFF003912);

  // Error colors
  static const darkError = BrandColors.redLight;
  static const darkOnError = Color(0xFF370001);
  static const darkErrorContainer = Color(0xFF5F1314);
  static const darkOnErrorContainer = Color(0xFFFFDAD6);

  // Surface and background: Negro profundo profesional
  static const darkSurface = Color(0xFF121212);
  static const darkOnSurface = Color(0xFFE6E6E6);
  static const darkSurfaceVariant = Color(0xFF1E1E1E);
  static const darkOnSurfaceVariant = BrandColors.gray400;

  // Outline and shadow
  static const darkOutline = BrandColors.gray700;
  static const darkShadow = Color(0xFF000000);
  static const darkInversePrimary = BrandColors.blue;
}

/// Font size constants
class FontSizes {
  static const double displayLarge = 57.0;
  static const double displayMedium = 45.0;
  static const double displaySmall = 36.0;
  static const double headlineLarge = 32.0;
  static const double headlineMedium = 28.0;
  static const double headlineSmall = 24.0;
  static const double titleLarge = 22.0;
  static const double titleMedium = 16.0;
  static const double titleSmall = 14.0;
  static const double labelLarge = 14.0;
  static const double labelMedium = 12.0;
  static const double labelSmall = 11.0;
  static const double bodyLarge = 16.0;
  static const double bodyMedium = 14.0;
  static const double bodySmall = 12.0;
}

// =============================================================================
// THEMES
// =============================================================================

/// Light theme with modern, neutral aesthetic
ThemeData get lightTheme => ThemeData(
  useMaterial3: true,
  // No splash effects for a crisp, modern feel
  splashFactory: NoSplash.splashFactory,
  colorScheme: ColorScheme.light(
    primary: LightModeColors.lightPrimary,
    onPrimary: LightModeColors.lightOnPrimary,
    primaryContainer: LightModeColors.lightPrimaryContainer,
    onPrimaryContainer: LightModeColors.lightOnPrimaryContainer,
    secondary: LightModeColors.lightSecondary,
    onSecondary: LightModeColors.lightOnSecondary,
    tertiary: LightModeColors.lightTertiary,
    onTertiary: LightModeColors.lightOnTertiary,
    error: LightModeColors.lightError,
    onError: LightModeColors.lightOnError,
    errorContainer: LightModeColors.lightErrorContainer,
    onErrorContainer: LightModeColors.lightOnErrorContainer,
    surface: LightModeColors.lightSurface,
    onSurface: LightModeColors.lightOnSurface,
    surfaceContainerHighest: LightModeColors.lightSurfaceVariant,
    onSurfaceVariant: LightModeColors.lightOnSurfaceVariant,
    outline: LightModeColors.lightOutline,
    shadow: LightModeColors.lightShadow,
    inversePrimary: LightModeColors.lightInversePrimary,
  ),
  brightness: Brightness.light,
  scaffoldBackgroundColor: LightModeColors.lightBackground,
  appBarTheme: AppBarTheme(
    backgroundColor: LightModeColors.lightSurfaceVariant,
    foregroundColor: LightModeColors.lightOnSurface,
    elevation: 0,
    scrolledUnderElevation: 0,
    toolbarHeight: 60,
    titleTextStyle: GoogleFonts.inter(
      fontSize: FontSizes.titleLarge,
      fontWeight: FontWeight.w700,
      color: LightModeColors.lightOnSurface,
    ),
    iconTheme: const IconThemeData(color: BrandColors.blue),
  ),
  cardTheme: CardThemeData(
    elevation: 0,
    color: LightModeColors.lightSurface,
    shadowColor: Colors.black.withValues(alpha: 0.05),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: LightModeColors.lightOutline.withValues(alpha: 0.15),
        width: 1,
      ),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: ButtonStyle(
      minimumSize: const MaterialStatePropertyAll(Size(48, 48)),
      padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
      shape: MaterialStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      backgroundColor: MaterialStateProperty.resolveWith((states) {
        final base = BrandColors.blue;
        if (states.contains(MaterialState.pressed) || states.contains(MaterialState.hovered)) {
          return BrandColors.blueDark;
        }
        return base;
      }),
      foregroundColor: const MaterialStatePropertyAll(Colors.white),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.12)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: ButtonStyle(
      minimumSize: const MaterialStatePropertyAll(Size(48, 48)),
      padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
      shape: MaterialStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      side: MaterialStatePropertyAll(BorderSide(color: LightModeColors.lightOnSurfaceVariant.withValues(alpha: 0.4))),
      foregroundColor: MaterialStatePropertyAll(LightModeColors.lightOnSurface),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.08)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: ButtonStyle(
      minimumSize: const MaterialStatePropertyAll(Size(48, 48)),
      padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
      shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl))),
      foregroundColor: const MaterialStatePropertyAll(BrandColors.blue),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.08)),
    ),
  ),
  iconButtonTheme: IconButtonThemeData(
    style: ButtonStyle(
      foregroundColor: MaterialStatePropertyAll(LightModeColors.lightOnSurfaceVariant),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.12)),
      shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: LightModeColors.lightSurfaceVariant.withValues(alpha: 0.5),
    labelStyle: const TextStyle(color: LightModeColors.lightOnSurfaceVariant),
    hintStyle: TextStyle(color: LightModeColors.lightOnSurfaceVariant.withValues(alpha: 0.7)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide(color: LightModeColors.lightOutline.withValues(alpha: 0.2)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide(color: LightModeColors.lightOutline.withValues(alpha: 0.25)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: const BorderSide(color: BrandColors.blue, width: 1.4),
    ),
  ),
  listTileTheme: ListTileThemeData(
    iconColor: LightModeColors.lightOnSurfaceVariant,
    textColor: LightModeColors.lightOnSurface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
  ),
  textTheme: _buildTextTheme(Brightness.light),
);

/// Dark theme with financial, modern aesthetic
ThemeData get darkTheme => ThemeData(
  useMaterial3: true,
  // Smooth interactions without ripples (no splash effects)
  splashFactory: NoSplash.splashFactory,
  colorScheme: ColorScheme.dark(
    primary: DarkModeColors.darkPrimary,
    onPrimary: DarkModeColors.darkOnPrimary,
    primaryContainer: DarkModeColors.darkPrimaryContainer,
    onPrimaryContainer: DarkModeColors.darkOnPrimaryContainer,
    secondary: DarkModeColors.darkSecondary,
    onSecondary: DarkModeColors.darkOnSecondary,
    tertiary: DarkModeColors.darkTertiary,
    onTertiary: DarkModeColors.darkOnTertiary,
    error: DarkModeColors.darkError,
    onError: DarkModeColors.darkOnError,
    errorContainer: DarkModeColors.darkErrorContainer,
    onErrorContainer: DarkModeColors.darkOnErrorContainer,
    surface: DarkModeColors.darkSurface,
    onSurface: DarkModeColors.darkOnSurface,
    surfaceContainerHighest: DarkModeColors.darkSurfaceVariant,
    onSurfaceVariant: DarkModeColors.darkOnSurfaceVariant,
    outline: DarkModeColors.darkOutline,
    shadow: DarkModeColors.darkShadow,
    inversePrimary: DarkModeColors.darkInversePrimary,
  ),
  brightness: Brightness.dark,
  scaffoldBackgroundColor: DarkModeColors.darkSurface,
  appBarTheme: AppBarTheme(
    backgroundColor: DarkModeColors.darkSurfaceVariant,
    foregroundColor: DarkModeColors.darkOnSurface,
    elevation: 0,
    scrolledUnderElevation: 0,
    toolbarHeight: 60,
    titleTextStyle: GoogleFonts.inter(
      fontSize: FontSizes.titleLarge,
      fontWeight: FontWeight.w700,
      color: DarkModeColors.darkOnSurface,
    ),
    iconTheme: const IconThemeData(color: BrandColors.blue),
  ),
  cardTheme: CardThemeData(
    elevation: 0,
    color: DarkModeColors.darkSurfaceVariant,
    shadowColor: Colors.black.withValues(alpha: 0.3),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: DarkModeColors.darkOutline.withValues(alpha: 0.2),
        width: 1,
      ),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: ButtonStyle(
      minimumSize: const MaterialStatePropertyAll(Size(48, 48)),
      padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
      shape: MaterialStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      backgroundColor: MaterialStateProperty.resolveWith((states) {
        final base = DarkModeColors.darkPrimary;
        if (states.contains(MaterialState.pressed) || states.contains(MaterialState.hovered)) {
          return BrandColors.blueDark;
        }
        return base;
      }),
      foregroundColor: const MaterialStatePropertyAll(Colors.white),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.12)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: ButtonStyle(
      minimumSize: const MaterialStatePropertyAll(Size(48, 48)),
      padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)),
      shape: MaterialStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      side: MaterialStatePropertyAll(BorderSide(color: DarkModeColors.darkOnSurfaceVariant.withValues(alpha: 0.4))),
      foregroundColor: MaterialStatePropertyAll(DarkModeColors.darkOnSurface),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.08)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: ButtonStyle(
      minimumSize: const MaterialStatePropertyAll(Size(48, 48)),
      padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
      shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl))),
      foregroundColor: const MaterialStatePropertyAll(BrandColors.blue),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.08)),
    ),
  ),
  iconButtonTheme: IconButtonThemeData(
    style: ButtonStyle(
      foregroundColor: MaterialStatePropertyAll(DarkModeColors.darkOnSurfaceVariant),
      overlayColor: MaterialStatePropertyAll(BrandColors.blue.withValues(alpha: 0.12)),
      shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    ),
  ),
  floatingActionButtonTheme: const FloatingActionButtonThemeData(
    backgroundColor: BrandColors.blue,
    foregroundColor: Colors.white,
    elevation: 0,
    shape: StadiumBorder(),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: DarkModeColors.darkSurfaceVariant.withValues(alpha: 0.6),
    labelStyle: TextStyle(color: DarkModeColors.darkOnSurfaceVariant),
    hintStyle: TextStyle(color: DarkModeColors.darkOnSurfaceVariant.withValues(alpha: 0.7)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide(color: DarkModeColors.darkOutline.withValues(alpha: 0.2)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide(color: DarkModeColors.darkOutline.withValues(alpha: 0.25)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: const BorderSide(color: BrandColors.blue, width: 1.4),
    ),
  ),
  chipTheme: ChipThemeData(
    labelStyle: TextStyle(color: DarkModeColors.darkOnSurface),
    backgroundColor: DarkModeColors.darkSurfaceVariant.withValues(alpha: 0.5),
    selectedColor: BrandColors.blue.withValues(alpha: 0.25),
    side: BorderSide(color: DarkModeColors.darkOutline.withValues(alpha: 0.2)),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  ),
  listTileTheme: ListTileThemeData(
    iconColor: DarkModeColors.darkOnSurfaceVariant,
    textColor: DarkModeColors.darkOnSurface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
  ),
  dividerTheme: DividerThemeData(color: DarkModeColors.darkOutline.withValues(alpha: 0.2), thickness: 0.7, space: 0),
  textTheme: _buildTextTheme(Brightness.dark),
);

/// Build text theme using Inter font family
TextTheme _buildTextTheme(Brightness brightness) {
  return TextTheme(
    displayLarge: GoogleFonts.inter(
      fontSize: FontSizes.displayLarge,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.25,
    ),
    displayMedium: GoogleFonts.inter(
      fontSize: FontSizes.displayMedium,
      fontWeight: FontWeight.w400,
    ),
    displaySmall: GoogleFonts.inter(
      fontSize: FontSizes.displaySmall,
      fontWeight: FontWeight.w400,
    ),
    headlineLarge: GoogleFonts.inter(
      fontSize: FontSizes.headlineLarge,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
    ),
    headlineMedium: GoogleFonts.inter(
      fontSize: FontSizes.headlineMedium,
      fontWeight: FontWeight.w600,
    ),
    headlineSmall: GoogleFonts.inter(
      fontSize: FontSizes.headlineSmall,
      fontWeight: FontWeight.w600,
    ),
    titleLarge: GoogleFonts.inter(
      fontSize: FontSizes.titleLarge,
      fontWeight: FontWeight.w600,
    ),
    titleMedium: GoogleFonts.inter(
      fontSize: FontSizes.titleMedium,
      fontWeight: FontWeight.w500,
    ),
    titleSmall: GoogleFonts.inter(
      fontSize: FontSizes.titleSmall,
      fontWeight: FontWeight.w500,
    ),
    labelLarge: GoogleFonts.inter(
      fontSize: FontSizes.labelLarge,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
    ),
    labelMedium: GoogleFonts.inter(
      fontSize: FontSizes.labelMedium,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
    ),
    labelSmall: GoogleFonts.inter(
      fontSize: FontSizes.labelSmall,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
    ),
    bodyLarge: GoogleFonts.inter(
      fontSize: FontSizes.bodyLarge,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.15,
    ),
    bodyMedium: GoogleFonts.inter(
      fontSize: FontSizes.bodyMedium,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.25,
    ),
    bodySmall: GoogleFonts.inter(
      fontSize: FontSizes.bodySmall,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.4,
    ),
  );
}
