import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Colours for one appointment.
/// In-person: red + cream + white.  Online (video): sky blue + white + cream.
class VisitPalette {
  final Color accent;
  final Color accentDisabled;
  final Color surface;
  final Color soft;
  final Color line;

  const VisitPalette._({
    required this.accent,
    required this.accentDisabled,
    required this.surface,
    required this.soft,
    required this.line,
  });

  static const VisitPalette inPerson = VisitPalette._(
    accent: AppColors.red,
    accentDisabled: AppColors.redDisabled,
    surface: AppColors.surface,
    soft: AppColors.creamDeep,
    line: AppColors.line,
  );

  static const VisitPalette video = VisitPalette._(
    accent: AppColors.sky,
    accentDisabled: AppColors.skyDisabled,
    surface: AppColors.skySurface,
    soft: AppColors.skySoft,
    line: AppColors.skyLine,
  );

  static VisitPalette of(bool isVideo) => isVideo ? video : inPerson;
}
