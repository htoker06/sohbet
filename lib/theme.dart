import 'package:material_ui/material_ui.dart';

class AppColors {
  static const primary = Color(0xFF008069);
  static const accent = Color(0xFF25D366);
  static const chatBg = Color(0xFFEFEAE2);
  static const outBubble = Color(0xFFD9FDD3);
  static const inBubble = Colors.white;
  static const readTick = Color(0xFF53BDEB);
  static const muted = Color(0xFF667781);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary, primary: AppColors.primary);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.accent,
      foregroundColor: Colors.white,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
