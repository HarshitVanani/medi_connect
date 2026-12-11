import 'package:flutter/material.dart';

/// MediConnect palette: pure white, warm red accent, soft cream surfaces.
class AppColors {
  AppColors._();

  // Brand
  static const Color white = Color(0xFFFFFFFF);
  static const Color red = Color(0xFFD4403A);
  static const Color onRed = Color(0xFFFFFFFF); // text/icons placed on red

  // Cream surfaces
  static const Color surface = Color(0xFFFFF7F0); // card fill
  static const Color creamDeep = Color(0xFFFCE9E0); // pills, selected chips, icon circles
  static const Color line = Color(0xFFF2E1D6); // borders and dividers

  // Text
  static const Color ink = Color(0xFF2A1F1D); // primary text
  static const Color inkMuted = Color(0xFF7A6A66); // secondary text

  // Navigation icons: a muted "reddish cream"
  static const Color navIcon = Color(0xFFC0857A);

  // States
  static const Color redDisabled = Color(0x66D4403A);
  static const Color success = Color(0xFF1E9E6A);
  static const Color danger = Color(0xFFB3261E);

  // Sky blue — online (video) appointments
  static const Color sky = Color(0xFF2E9BDA); // accent: buttons, tokens, labels
  static const Color skyDisabled = Color(0x662E9BDA);
  static const Color skySurface = Color(0xFFF3FAFE); // card fill
  static const Color skySoft = Color(0xFFDDF0FB); // pills, icon circles
  static const Color skyLine = Color(0xFFC9E6F7); // borders
}
