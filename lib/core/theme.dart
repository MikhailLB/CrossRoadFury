import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Color palette tuned to match the Chicken Road 2 look.
class AppColors {
  AppColors._();

  static const Color road = Color(0xFF3C4046);
  static const Color roadDark = Color(0xFF2B2E33);
  static const Color panel = Color(0xFF1F2227);
  static const Color panelLight = Color(0xFF2C3036);
  static const Color sidewalk = Color(0xFF8A8F98);

  static const Color green = Color(0xFF3FC15B);
  static const Color greenDark = Color(0xFF2E9E45);
  static const Color gold = Color(0xFFF5B40A);
  static const Color goldDark = Color(0xFFD89400);
  static const Color coin = Color(0xFFFFC83D);
  static const Color gem = Color(0xFF49C5F1);
  static const Color danger = Color(0xFFE8443B);

  static const Color textPrimary = Color(0xFFF4F6F8);
  static const Color textMuted = Color(0xFF9AA0A8);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.roadDark,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.green,
        secondary: AppColors.gold,
        surface: AppColors.panel,
      ),
      textTheme: GoogleFonts.baloo2TextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
    );
  }

  static TextStyle title(double size, {Color? color, FontWeight? weight}) =>
      GoogleFonts.baloo2(
        fontSize: size,
        fontWeight: weight ?? FontWeight.w800,
        color: color ?? AppColors.textPrimary,
      );
}
