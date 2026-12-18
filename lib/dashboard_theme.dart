// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The original Tender Desk theme, scoped to the dashboard route and sheets.
ThemeData dashboardTheme() {
  const ink = Color(0xFF172F2A);
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF126457),
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme.copyWith(
      primary: const Color(0xFF126457),
      onPrimary: Colors.white,
      secondary: const Color(0xFFAA812A),
      surface: Colors.white,
      onSurface: ink,
      outlineVariant: const Color(0xFFDCE6E1),
    ),
    scaffoldBackgroundColor: const Color(0xFFF4F7F5),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFF4F7F5),
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDCE6E1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDCE6E1)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        minimumSize: const Size(44, 46),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0xFFE6ECE8),
      thickness: 1,
    ),
  );
}
