import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF1DB954);
  static const Color accent  = Color(0xFFFF6B35);
  static const Color gold    = Color(0xFFFFC107);

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark  => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final cs = ColorScheme.fromSeed(seedColor: primary, brightness: b)
        .copyWith(primary: primary, secondary: accent);
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      brightness: b,
      scaffoldBackgroundColor: dark ? const Color(0xFF121212) : const Color(0xFFF5F5F5),
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: dark ? const Color(0xFF1E1E1E) : Colors.white,
        foregroundColor: dark ? Colors.white : Colors.black87,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: dark ? Colors.white : Colors.black87),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: dark ? const Color(0xFF1E1E1E) : Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF2A2A2A) : const Color(0xFFF0F0F0),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: primary, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary, foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: dark ? const Color(0xFF1E1E1E) : Colors.white,
        selectedItemColor: primary, unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed, elevation: 8,
      ),
    );
  }
}
