import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/primary_button.dart';
import '../shell/shell_navigation.dart';

/// "Book an in-person or video visit" card at the top of the patient home.
class BookAppointmentCard extends StatelessWidget {
  const BookAppointmentCard({super.key});

  Widget _tile(IconData icon) {
    return Expanded(
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.creamDeep,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, size: 30, color: AppColors.red),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _tile(Icons.local_hospital_outlined),
              const SizedBox(width: 10),
              _tile(Icons.videocam_outlined),
              const SizedBox(width: 10),
              _tile(Icons.assignment_outlined),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Book an OPD or video consultation',
            style: t.titleMedium?.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose a doctor, request an appointment and get your OPD token.',
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: PrimaryButton(
              label: 'Find an appointment',
              icon: Icons.arrow_forward_rounded,
              onPressed: () => ShellNavigation.requestedTab.value = 1,
            ),
          ),
        ],
      ),
    );
  }
}
