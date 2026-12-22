// ignore: deprecated_member_use
import 'package:flutter/material.dart';

// Tender Mate brand colours
const dashboardNavy = Color(0xFF172D50);
const dashboardYellow = Color(0xFFFFD641);
const dashboardLightNavy = Color(0xFFE8EDF5);
const dashboardLightYellow = Color(0xFFFFF2BE);
const dashboardBackground = Color(0xFFF5F7FB);
const dashboardBorder = Color(0xFFDCE5F0);
const dashboardMuted = Color(0xFF62748A);

/// Tender Mate Navy & Yellow theme.
/// Scoped to the dashboard route and sheets.
ThemeData dashboardTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: dashboardNavy,
    brightness: Brightness.light,
  );

  return ThemeData(
    useMaterial3: true,

    // GLOBAL COLOUR SCHEME
    colorScheme: scheme.copyWith(
      primary: dashboardNavy,
      onPrimary: Colors.white,
      primaryContainer: dashboardLightNavy,
      onPrimaryContainer: dashboardNavy,
      secondary: dashboardYellow,
      onSecondary: dashboardNavy,
      secondaryContainer: dashboardLightYellow,
      onSecondaryContainer: dashboardNavy,
      surface: Colors.white,
      onSurface: dashboardNavy,
      onSurfaceVariant: dashboardMuted,
      surfaceTint: Colors.transparent,
      outlineVariant: dashboardBorder,
    ),

    // PAGE BACKGROUND
    scaffoldBackgroundColor: dashboardBackground,

    // TOP NAVIGATION BAR
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: dashboardNavy,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      scrolledUnderElevation: 2,
      shadowColor: Color(0x3325364D),
      centerTitle: false,
    ),

    // TEXT INPUTS AND SEARCH FIELDS
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      hintStyle: const TextStyle(
        color: dashboardMuted,
      ),
      prefixIconColor: dashboardMuted,
      suffixIconColor: dashboardNavy,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: dashboardBorder,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: dashboardBorder,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: dashboardNavy,
          width: 1.5,
        ),
      ),
    ),

    // PRIMARY BUTTONS - YELLOW
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dashboardYellow,
        foregroundColor: dashboardNavy,
        disabledBackgroundColor: dashboardLightNavy,
        disabledForegroundColor: dashboardMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        minimumSize: const Size(44, 46),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    ),

    // ELEVATED BUTTONS - YELLOW
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: dashboardYellow,
        foregroundColor: dashboardNavy,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        minimumSize: const Size(44, 46),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
        ),
      ),
    ),

    // TEXT BUTTONS - NAVY
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dashboardNavy,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
      ),
    ),

    // OUTLINED BUTTONS
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dashboardNavy,
        side: const BorderSide(
          color: dashboardBorder,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        minimumSize: const Size(44, 46),
      ),
    ),

    // ICONS
    iconTheme: const IconThemeData(
      color: dashboardNavy,
    ),

    // BADGES
    badgeTheme: const BadgeThemeData(
      backgroundColor: dashboardYellow,
      textColor: dashboardNavy,
    ),

    // TABS
    tabBarTheme: const TabBarThemeData(
      labelColor: dashboardNavy,
      unselectedLabelColor: dashboardMuted,
      indicatorColor: dashboardYellow,
      dividerColor: dashboardBorder,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w700,
      ),
    ),

    // FILTER CHIPS
    chipTheme: const ChipThemeData(
      backgroundColor: dashboardLightNavy,
      selectedColor: dashboardLightYellow,
      checkmarkColor: dashboardNavy,
      side: BorderSide(
        color: dashboardBorder,
      ),
      labelStyle: TextStyle(
        color: dashboardNavy,
        fontWeight: FontWeight.w600,
      ),
    ),

    // POPUP MENUS
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      textStyle: const TextStyle(
        color: dashboardNavy,
        fontSize: 14,
      ),
    ),

    // LOADING INDICATORS
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: dashboardNavy,
      linearTrackColor: dashboardLightNavy,
    ),

    // DIVIDERS
    dividerTheme: const DividerThemeData(
      color: dashboardBorder,
      thickness: 1,
    ),

    // DIALOGS
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),

    // BOTTOM SHEETS
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
    ),

    // SNACKBAR
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: dashboardNavy,
      contentTextStyle: TextStyle(
        color: Colors.white,
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
