import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/settings/state/app_settings_controller.dart';
import '../../shared/providers/app_providers.dart';

final appearanceProvider = Provider<AppearanceData>((ref) {
  final settings = ref.watch(appSettingsProvider);
  return AppearanceData.fromSettings(settings);
});

class AppearanceData {
  final String? backgroundImagePath;
  final double backgroundBlur;
  final Color backgroundOverlayColor;
  final Color primaryColor;
  final Color secondaryColor;
  final Color tertiaryColor;
  final bool useCustomColors;

  AppearanceData({
    this.backgroundImagePath,
    this.backgroundBlur = 0.0,
    this.backgroundOverlayColor = Colors.transparent,
    this.primaryColor = const Color(0xFF4C7DFF),
    this.secondaryColor = const Color(0xFFFF7A8A),
    this.tertiaryColor = const Color(0xFF7ED9C9),
    this.useCustomColors = false,
  });

  factory AppearanceData.fromSettings(AppSettingsState settings) {
    return AppearanceData(
      backgroundImagePath: settings.backgroundImagePath,
      backgroundBlur: settings.backgroundBlur,
      backgroundOverlayColor: Color(settings.backgroundOverlayColor),
      primaryColor: Color(settings.accentColor),
      secondaryColor: Color(settings.secondaryColor),
      tertiaryColor: const Color(0xFF7ED9C9),
      useCustomColors: settings.useCustomColors,
    );
  }

  ThemeData toThemeData() {
    const baseBackground = Color(0xFFF4F8FF);
    const defaultPrimary = Color(0xFF4C7DFF);
    const defaultSecondary = Color(0xFFFF7A8A);
    const defaultAccent = Color(0xFF7ED9C9);

    final effectivePrimary = useCustomColors ? primaryColor : defaultPrimary;
    final effectiveSecondary = useCustomColors ? secondaryColor : defaultSecondary;

    final textTheme = GoogleFonts.plusJakartaSansTextTheme().copyWith(
      headlineLarge: GoogleFonts.spaceGrotesk(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF172033),
      ),
      headlineMedium: GoogleFonts.spaceGrotesk(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF172033),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: baseBackground,
      textTheme: textTheme,
      colorScheme: ColorScheme.fromSeed(
        seedColor: effectivePrimary,
        primary: effectivePrimary,
        secondary: effectiveSecondary,
        tertiary: defaultAccent,
        surface: Colors.white.withValues(alpha: 0.7),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white.withValues(alpha: 0.45),
        foregroundColor: const Color(0xFF172033),
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: 0.52),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.55),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: effectivePrimary,
          foregroundColor: Colors.white,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: effectivePrimary,
        thumbColor: effectivePrimary,
        inactiveTrackColor: effectivePrimary.withValues(alpha: 0.3),
      ),
    );
  }
}
