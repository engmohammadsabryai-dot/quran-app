import 'package:flutter/material.dart';

class AdultColors {
  // Classical Islamic Palette
  static const Color primaryGreen = Color(0xFF1B4D3E); // Deep emerald
  static const Color primaryGreenLight = Color(0xFF1E7E4E);
  static const Color goldAccent = Color(0xFFD4AF37); // Classical gold
  static const Color goldAccentLight = Color(0xFFE2B743);
  static const Color parchmentBackground = Color(
    0xFFFDFBF7,
  ); // Antique book page
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF1A261D);
  static const Color textSecondary = Color(0xFF556B5D);
  static const Color borderLight = Color(0xFFE5DECF);
  static const Color highlightBg = Color(0xFFFFF7E6);
  static const Color completedGreen = Color(0xFF2E7D32);
  static const Color missedRed = Color(0xFFC62828);
  static const Color pendingOrange = Color(0xFFEF6C00);

  // Dark variant
  static const Color darkBackground = Color(0xFF0D1410);
  static const Color darkSurface = Color(0xFF17221C);
  static const Color darkBorder = Color(0xFF2C3D32);
  static const Color darkTextPrimary = Color(0xFFF1F5F2);
  static const Color darkTextSecondary = Color(0xFFA2B5A8);
}

class KidsColors {
  // Vibrant, high-contrast gamified pastels
  static const Color primaryPurple = Color(0xFF7B2CBF);
  static const Color playfulSky = Color(0xFF00B4D8);
  static const Color sunnyOrange = Color(0xFFFF9E00);
  static const Color grassGreen = Color(0xFF38B000);
  static const Color berryPink = Color(0xFFFF5D8F);
  static const Color softBackground = Color(0xFFFDFBF7);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color cardShadow = Color(0x1F7B2CBF);
  static const Color gardenStage1 = Color(0xFF8B5A2B); // Seed / Earth
  static const Color gardenStage2 = Color(0xFF90BE6D); // Sprout
  static const Color gardenStage3 = Color(0xFF43AA8B); // Sapling
  static const Color gardenStage4 = Color(0xFFF9C74F); // Blossoming
  static const Color gardenStage5 = Color(0xFFFFD166); // Golden Fruit
  static const Color starGold = Color(0xFFFFB703);
}

class AppTheme {
  // ADULT CLASSICAL THEME
  static ThemeData adultTheme({bool isDark = false}) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      fontFamily: 'Cairo',
      fontFamilyFallback: const ['NotoEmoji'],
    );
    final bgColor = isDark
        ? AdultColors.darkBackground
        : AdultColors.parchmentBackground;
    final surfaceColor = isDark
        ? AdultColors.darkSurface
        : AdultColors.surfaceCard;
    final textColor = isDark
        ? AdultColors.darkTextPrimary
        : AdultColors.textPrimary;
    final secondaryTextColor = isDark
        ? AdultColors.darkTextSecondary
        : AdultColors.textSecondary;
    final borderColor = isDark
        ? AdultColors.darkBorder
        : AdultColors.borderLight;

    return base.copyWith(
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bgColor,
      primaryColor: AdultColors.primaryGreen,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: AdultColors.primaryGreen,
        onPrimary: Colors.white,
        secondary: AdultColors.goldAccent,
        onSecondary: Colors.white,
        error: AdultColors.missedRed,
        onError: Colors.white,
        surface: surfaceColor,
        onSurface: textColor,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceColor,
        foregroundColor: textColor,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Amiri',
          fontFamilyFallback: const ['NotoEmoji'],
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceColor,
        elevation: 1.5,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor, width: 0.8),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      textTheme: base.textTheme.copyWith(
        displayLarge: TextStyle(
          fontFamily: 'Amiri',
          fontFamilyFallback: const ['NotoEmoji'],
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
        displayMedium: TextStyle(
          fontFamily: 'Amiri',
          fontFamilyFallback: const ['NotoEmoji'],
          fontSize: 26,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: const ['NotoEmoji'],
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: const ['NotoEmoji'],
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Amiri',
          fontFamilyFallback: const ['NotoEmoji'],
          fontSize: 19,
          height: 1.9,
          color: textColor,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: const ['NotoEmoji'],
          fontSize: 14,
          color: secondaryTextColor,
        ),
        labelLarge: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AdultColors.primaryGreen,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      // Fields and chips carry the same soft gold outline as the cards; the
      // Material default drew a hard black box around every one of them.
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: borderColor, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AdultColors.goldAccent,
            width: 1.6,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: borderColor, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: borderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
    );
  }

  // KIDS PLAYFUL THEME (KIDS FUN THEME)
  static ThemeData kidsFunTheme() {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Cairo',
      fontFamilyFallback: const ['NotoEmoji'],
    );
    return ThemeData(
      fontFamily: 'Cairo',
      fontFamilyFallback: const ['NotoEmoji'],
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: KidsColors.softBackground,
      primaryColor: KidsColors.primaryPurple,
      colorScheme: const ColorScheme.light(
        primary: KidsColors.primaryPurple,
        onPrimary: Colors.white,
        secondary: KidsColors.sunnyOrange,
        onSecondary: Colors.white,
        tertiary: KidsColors.playfulSky,
        surface: KidsColors.cardBg,
        onSurface: Color(0xFF2B2D42),
        error: KidsColors.berryPink,
        onError: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: KidsColors.primaryPurple,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: KidsColors.primaryPurple,
        ),
      ),
      cardTheme: CardThemeData(
        color: KidsColors.cardBg,
        elevation: 4,
        shadowColor: KidsColors.cardShadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFFF0E6FF), width: 2),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      textTheme: base.textTheme.copyWith(
        displayLarge: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 30,
          fontWeight: FontWeight.w900,
          color: KidsColors.primaryPurple,
        ),
        displayMedium: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: KidsColors.primaryPurple,
        ),
        titleLarge: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: Color(0xFF2B2D42),
        ),
        titleMedium: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: Color(0xFF4A4E69),
        ),
        bodyLarge: const TextStyle(
          fontFamily: 'Amiri',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 22,
          height: 2.0,
          color: Color(0xFF1D2D44),
        ),
        bodyMedium: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF6C757D),
        ),
        labelLarge: const TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: ['NotoEmoji'],
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: KidsColors.sunnyOrange,
          foregroundColor: Colors.white,
          elevation: 5,
          shadowColor: KidsColors.sunnyOrange.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
    );
  }
}
