import 'package:flutter/material.dart';

const _brandGreen = Color(0xFF2E7D5B);
const _brandTint = Color(0xFFE3F2EA);
const _onBrandTint = Color(0xFF174731);

class NutritionColors extends ThemeExtension<NutritionColors> {
  const NutritionColors({
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.positive,
    required this.warning,
    required this.warningContainer,
  });

  final Color protein;
  final Color carbs;
  final Color fat;
  final Color positive;
  final Color warning;
  final Color warningContainer;

  static NutritionColors of(BuildContext context) =>
      Theme.of(context).extension<NutritionColors>() ??
      _forBrightness(Theme.of(context).brightness);

  static NutritionColors _forBrightness(Brightness brightness) =>
      brightness == Brightness.dark
      ? const NutritionColors(
          protein: Color(0xFFFFB4A0),
          carbs: Color(0xFFFFBE68),
          fat: Color(0xFF9CCEFF),
          positive: Color(0xFF8FD9AE),
          warning: Color(0xFFFFCF8B),
          warningContainer: Color(0xFF442B10),
        )
      : const NutritionColors(
          protein: Color(0xFFE4572E),
          carbs: Color(0xFFF2A541),
          fat: Color(0xFF4A90C2),
          positive: _brandGreen,
          warning: Color(0xFF834500),
          warningContainer: Color(0xFFFFE9CF),
        );

  @override
  NutritionColors copyWith({
    Color? protein,
    Color? carbs,
    Color? fat,
    Color? positive,
    Color? warning,
    Color? warningContainer,
  }) => NutritionColors(
    protein: protein ?? this.protein,
    carbs: carbs ?? this.carbs,
    fat: fat ?? this.fat,
    positive: positive ?? this.positive,
    warning: warning ?? this.warning,
    warningContainer: warningContainer ?? this.warningContainer,
  );

  @override
  NutritionColors lerp(covariant NutritionColors? other, double t) {
    if (other == null) return this;
    return NutritionColors(
      protein: Color.lerp(protein, other.protein, t)!,
      carbs: Color.lerp(carbs, other.carbs, t)!,
      fat: Color.lerp(fat, other.fat, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
    );
  }
}

class AppTheme {
  static final light = _build();

  static ThemeData _build() {
    final scheme = ColorScheme.fromSeed(seedColor: _brandGreen).copyWith(
      primary: _brandGreen,
      onPrimary: Colors.white,
      primaryContainer: _brandTint,
      onPrimaryContainer: _onBrandTint,
      secondary: _brandGreen,
      onSecondary: Colors.white,
      secondaryContainer: _brandTint,
      onSecondaryContainer: _onBrandTint,
      tertiary: _brandGreen,
      onTertiary: Colors.white,
      tertiaryContainer: _brandTint,
      onTertiaryContainer: _onBrandTint,
      surface: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: const Color(0xFFF4F8F5),
      surfaceContainerHigh: Colors.white,
    );
    final inputBorder = Colors.grey.shade300;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [NutritionColors._forBrightness(Brightness.light)],
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: inputBorder),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: _brandTint,
        height: 68,
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: Colors.white,
        indicatorColor: _brandTint,
      ),
    );
  }
}
