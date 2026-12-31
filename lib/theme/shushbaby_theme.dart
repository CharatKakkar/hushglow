import 'package:material_ui/material_ui.dart';

/// Strict zero-glare dark-red and OLED true-black theme system.
/// Zero pure white or bright blue pixels anywhere in the UI.
abstract final class ShushBabyColors {
  static const Color oledBlack = Color(0xFF000000);
  static const Color sheetSurface = Color(0xFF140404);
  static const Color cardSurface = Color(0xFF1F0707);
  static const Color cardBorder = Color(0xFF3E1212);
  static const Color primaryRed = Color(0xFFD93829);
  static const Color softAmber = Color(0xFFC86A1F);
  static const Color textPrimary = Color(0xFFE07A68);
  static const Color textSecondary = Color(0xFF9C4E42);
  static const Color textMuted = Color(0xFF6B322A);
  static const Color safeTint = Color(0xFFB56A35);
  static const Color cautionTint = Color(0xFFD97724);
  static const Color dangerTint = Color(0xFFE03A2E);
}

ThemeData buildShushBabyTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: ShushBabyColors.oledBlack,
    canvasColor: ShushBabyColors.sheetSurface,
    colorScheme: const ColorScheme.dark(
      primary: ShushBabyColors.primaryRed,
      secondary: ShushBabyColors.softAmber,
      surface: ShushBabyColors.sheetSurface,
      onPrimary: ShushBabyColors.oledBlack,
      onSurface: ShushBabyColors.textPrimary,
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
        color: ShushBabyColors.textPrimary,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
      titleMedium: TextStyle(
        color: ShushBabyColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      bodyMedium: TextStyle(
        color: ShushBabyColors.textSecondary,
        height: 1.4,
      ),
      labelLarge: TextStyle(
        color: ShushBabyColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: ShushBabyColors.sheetSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return ShushBabyColors.primaryRed;
        }
        return ShushBabyColors.textMuted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const Color(0xFF4F1410);
        }
        return const Color(0xFF240909);
      }),
    ),
  );
}
