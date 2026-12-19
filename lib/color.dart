
import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  /// Main warm cream background
  static const Color cream = Color(0xFFFAF6ED);

  /// Champagne gold — primary brand accent
  static const Color gold = Color(0xFFD6AD55);

  /// Slightly deeper gold for buttons and emphasis
  static const Color goldDark = Color(0xFFB8862F);

  /// Soft pale gold for backgrounds and highlights
  static const Color goldLight = Color(0xFFF2E4BF);

  /// Restrained deep green for selected navigation and icons
  static const Color deepGreen = Color(0xFF24483B);

  /// Secondary sage green
  static const Color sage = Color(0xFF879584);

  static const Color white = Color(0xFFFFFFFF);

  /// Main text color
  static const Color charcoal = Color(0xFF292923);

  /// Secondary text color
  static const Color secondaryText = Color(0xFF6E6A60);

  /// Muted labels and hints
  static const Color mutedText = Color(0xFF999387);

  /// Thin beige borders
  static const Color border = Color(0xFFE5DCCB);

  /// Subtle divider color
  static const Color divider = Color(0xFFEAE2D4);

  /// Slightly darker cream for secondary surfaces
  static const Color creamSurface = Color(0xFFF4EEE2);

  /// Disabled controls and icons
  static const Color disabled = Color(0xFFBDB7AA);

  /// Main dark-mode background
  static const Color darkBackground = Color(0xFF171B18);

  /// Cards and elevated surfaces in dark mode
  static const Color darkSurface = Color(0xFF222923);

  /// Secondary dark surface
  static const Color darkSurfaceAlt = Color(0xFF2B332D);

  /// Dark-mode borders
  static const Color darkBorder = Color(0xFF3B443C);

  /// Primary dark-mode text
  static const Color ivory = Color(0xFFF8F4E9);

  /// Secondary dark-mode text
  static const Color darkSecondaryText = Color(0xFFC1C4B9);

  /// Muted text in dark mode
  static const Color darkMutedText = Color(0xFF92998F);

  /// Dark viewing area behind tiger photos
  static const Color scannerBackground = Color(0xFF101713);

  /// Gold face-detection and scanning frame
  static const Color scannerGold = Color(0xFFE2B653);

  /// Successful tiger match
  static const Color success = Color(0xFF367653);

  /// Warning and review-required state
  static const Color warning = Color(0xFFE6A817);

  /// Error state
  static const Color error = Color(0xFFB84438);

  /// Informational state
  static const Color info = Color(0xFF527C91);

  /// GPS pin and location marker
  static const Color mapMarker = Color(0xFFD6AD55);

  /// Active movement path
  static const Color movementPath = Color(0xFF24483B);

  /// Territory outline
  static const Color territoryBorder = Color(0xFF879584);

  /// Selected location surface
  static const Color mapSelected = Color(0xFFF2E4BF);

  static const Color forestGreen = deepGreen;
  static const Color tigerGold = Color(0xFFD4AF37);
  static const Color ivoryWhite = ivory;
  static const Color mutedSage = sage;
  static const Color alertAmber = warning;

  static const Color lightBackground = cream;
  static const Color lightSurface = white;
  static const Color lightCard = white;
  static const Color lightInput = Color(0xFFFFFCF6);
  static const Color lightSelected = goldLight;

  static const Color darkCard = darkSurface;
  static const Color darkInput = darkSurfaceAlt;
  static const Color darkSelected = Color(0xFF514329);
}

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final colorScheme = const ColorScheme.light(
      primary: AppColors.goldDark,
      onPrimary: AppColors.white,
      secondary: AppColors.deepGreen,
      onSecondary: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.charcoal,
      error: AppColors.error,
      onError: AppColors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,

      primaryColor: AppColors.goldDark,
      scaffoldBackgroundColor: AppColors.cream,
      canvasColor: AppColors.cream,
      dividerColor: AppColors.divider,

      cardColor: AppColors.white,

      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.charcoal,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(
          color: AppColors.charcoal,
        ),
        titleTextStyle: TextStyle(
          color: AppColors.charcoal,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),

      cardTheme: const CardThemeData(
        color: AppColors.white,
        elevation: 1,
        shadowColor: Color(0x14000000),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(18),
          ),
          side: BorderSide(
            color: AppColors.border,
            width: 0.7,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightInput,
        hintStyle: const TextStyle(
          color: AppColors.mutedText,
          fontSize: 14,
        ),
        labelStyle: const TextStyle(
          color: AppColors.secondaryText,
        ),
        prefixIconColor: AppColors.deepGreen,
        suffixIconColor: AppColors.secondaryText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.goldDark,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.error,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.error,
            width: 1.5,
          ),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.charcoal,
          disabledBackgroundColor: AppColors.border,
          disabledForegroundColor: AppColors.mutedText,
          elevation: 0,
          minimumSize: const Size(double.infinity, 50),
          padding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 14,
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.deepGreen,
          side: const BorderSide(
            color: AppColors.border,
          ),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.deepGreen,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      iconTheme: const IconThemeData(
        color: AppColors.deepGreen,
        size: 22,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.goldLight,
        elevation: 2,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: const WidgetStatePropertyAll(
          IconThemeData(
            size: 22,
            color: AppColors.secondaryText,
          ),
        ),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.white;
          }
          return AppColors.mutedText;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.deepGreen;
          }
          return AppColors.border;
        }),
      ),

      checkboxTheme: CheckboxThemeData(
        checkColor: const WidgetStatePropertyAll(
          AppColors.white,
        ),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.deepGreen;
          }
          return Colors.transparent;
        }),
        side: const BorderSide(
          color: AppColors.sage,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.goldDark,
        linearTrackColor: AppColors.goldLight,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.charcoal,
        contentTextStyle: const TextStyle(
          color: AppColors.white,
          fontSize: 14,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 0.8,
        space: 1,
      ),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = const ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: AppColors.charcoal,
      secondary: AppColors.sage,
      onSecondary: AppColors.charcoal,
      surface: AppColors.darkSurface,
      onSurface: AppColors.ivory,
      error: Color(0xFFFF8A80),
      onError: AppColors.charcoal,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,

      primaryColor: AppColors.gold,
      scaffoldBackgroundColor: AppColors.darkBackground,
      canvasColor: AppColors.darkBackground,
      dividerColor: AppColors.darkBorder,

      cardColor: AppColors.darkSurface,

      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        foregroundColor: AppColors.ivory,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(
          color: AppColors.ivory,
        ),
        titleTextStyle: TextStyle(
          color: AppColors.ivory,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),

      cardTheme: const CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(18),
          ),
          side: BorderSide(
            color: AppColors.darkBorder,
            width: 0.7,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkInput,
        hintStyle: const TextStyle(
          color: AppColors.darkMutedText,
          fontSize: 14,
        ),
        labelStyle: const TextStyle(
          color: AppColors.darkSecondaryText,
        ),
        prefixIconColor: AppColors.gold,
        suffixIconColor: AppColors.darkSecondaryText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.darkBorder,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.darkBorder,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: AppColors.gold,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFFF8A80),
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFFF8A80),
            width: 1.5,
          ),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.charcoal,
          disabledBackgroundColor: AppColors.darkBorder,
          disabledForegroundColor: AppColors.darkMutedText,
          elevation: 0,
          minimumSize: const Size(double.infinity, 50),
          padding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 14,
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.gold,
          side: const BorderSide(
            color: AppColors.darkBorder,
          ),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.gold,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      iconTheme: const IconThemeData(
        color: AppColors.gold,
        size: 22,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.darkSelected,
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: const WidgetStatePropertyAll(
          IconThemeData(
            size: 22,
            color: AppColors.darkSecondaryText,
          ),
        ),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(
            color: AppColors.darkBorder,
          ),
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.charcoal;
          }
          return AppColors.darkSecondaryText;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.gold;
          }
          return AppColors.darkBorder;
        }),
      ),

      checkboxTheme: CheckboxThemeData(
        checkColor: const WidgetStatePropertyAll(
          AppColors.charcoal,
        ),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.gold;
          }
          return Colors.transparent;
        }),
        side: const BorderSide(
          color: AppColors.darkSecondaryText,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.gold,
        linearTrackColor: AppColors.darkBorder,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.darkSurfaceAlt,
        contentTextStyle: const TextStyle(
          color: AppColors.ivory,
          fontSize: 14,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.darkBorder,
        thickness: 0.8,
        space: 1,
      ),
    );
  }
}

const Color forestGreen = AppColors.forestGreen;
const Color tigerGold = AppColors.tigerGold;
const Color ivory = AppColors.ivory;
const Color mutedSage = AppColors.mutedSage;
const Color alertAmber = AppColors.alertAmber;
