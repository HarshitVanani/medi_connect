import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// A wrapping row of single-select chips (strength, frequency, timing...).
class OptionChips extends StatelessWidget {
  final List<String> options;
  final String? selected;
  final ValueChanged<String> onSelected;

  const OptionChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((String o) {
        final bool isSelected = o == selected;
        return ChoiceChip(
          label: Text(o),
          selected: isSelected,
          showCheckmark: false,
          onSelected: (_) => onSelected(o),
          selectedColor: const Color(0x33FF6B5B),
          backgroundColor: AppColors.glass,
          labelStyle: const TextStyle(color: AppColors.cream, fontSize: 13),
          side: BorderSide(
            color: isSelected ? AppColors.coral : AppColors.glassBorder,
          ),
          shape: const StadiumBorder(),
        );
      }).toList(),
    );
  }
}
