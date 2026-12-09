import 'package:flutter/material.dart';

class StitchColors {
  static const Color background = Color(0xFF0D1320);
  static const Color surface = Color(0xFF0D1320);
  static const Color surfaceDim = Color(0xFF0D1320);
  static const Color surfaceContainerLowest = Color(0xFF080E1B);
  static const Color surfaceContainerLow = Color(0xFF161B29);
  static const Color surfaceContainer = Color(0xFF1A1F2D);
  static const Color surfaceContainerHigh = Color(0xFF242A38);
  static const Color surfaceContainerHighest = Color(0xFF2F3543);
  static const Color surfaceVariant = Color(0xFF2F3543);
  static const Color surfaceBright = Color(0xFF333948);

  static const Color onSurface = Color(0xFFDDE2F5);
  static const Color onBackground = Color(0xFFDDE2F5);
  static const Color onSurfaceVariant = Color(0xFFC2C6D6);

  static const Color primary = Color(0xFFADC6FF);
  static const Color primaryContainer = Color(0xFF4D8EFF);
  static const Color inversePrimary = Color(0xFF005AC2);
  static const Color onPrimary = Color(0xFF002E6A);
  static const Color onPrimaryContainer = Color(0xFF00285D);

  static const Color secondary = Color(0xFFA5E7FF);
  static const Color secondaryContainer = Color(0xFF00D2FF);
  static const Color onSecondary = Color(0xFF003543);
  static const Color onSecondaryContainer = Color(0xFF00566A);

  static const Color tertiary = Color(0xFFA4C9FF);
  static const Color tertiaryContainer = Color(0xFF4C93E7);

  static const Color outline = Color(0xFF8C909F);
  static const Color outlineVariant = Color(0xFF424754);

  static const Color error = Color(0xFFFFB4AB);
  static const Color errorContainer = Color(0xFF93000A);
  static const Color pinkAccent = Color(0xFFF472B6);
  static const Color pinkGlow = Color(0xFFEC4899);

  static const LinearGradient storyRingGradient = LinearGradient(
    colors: [
      secondaryContainer,
      primaryContainer,
      secondary,
    ],
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );

  static const LinearGradient fabGradient = LinearGradient(
    colors: [
      inversePrimary,
      primaryContainer,
      secondaryContainer,
    ],
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );
}
