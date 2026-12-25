import 'package:flutter/material.dart';

class AppTheme {
  // Palet Biru Hearts2Hearts / Carmen
  static const Color primaryBlue = Color(0xFF2979FF); // Electric Sapphire Blue
  static const Color accentCyan = Color(0xFF00E5FF);  // Aksen sekunder cerah
  
  // Background Gelap AMOLED-friendly
  static const Color bgDark = Color(0xFF0A0C10);      // Hampir hitam pekat, hemat baterai OLED
  static const Color surfaceDark = Color(0xFF141822); // Permukaan kartu / card
  static const Color surfaceLightDark = Color(0xFF1E2333); // Highlight container

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: primaryBlue,
        onPrimary: Colors.white,
        primaryContainer: Color(0xFF1A3B70),
        onPrimaryContainer: Color(0xFFD1E4FF),
        secondary: accentCyan,
        onSecondary: Colors.black,
        surface: surfaceDark,
        onSurface: Color(0xFFE2E4EB),
        surfaceContainerHighest: surfaceLightDark,
      ),
      scaffoldBackgroundColor: bgDark,
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDark,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
      // PERBAIKAN: Gunakan CardThemeData, bukan CardTheme
      cardTheme: CardThemeData(
        color: surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF232A3D), width: 1),
        ),
      ),
    );
  }
}