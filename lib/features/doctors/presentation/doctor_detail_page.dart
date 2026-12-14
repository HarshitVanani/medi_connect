import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_background.dart';
import '../../../shared/widgets/info_row.dart';
import '../../appointments/presentation/booking_form_page.dart';
import '../data/doctor.dart';
import '../../../shared/widgets/responsive.dart';

/// What a patient sees when opening a doctor from search.
class DoctorDetailPage extends StatelessWidget {
  final Doctor doctor;

  const DoctorDetailPage({super.key, required this.doctor});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                CircleAvatar(
                  radius: 40,
                  backgroundColor: AppColors.red,
                  child: Text(
                    doctor.initial,
                    style: const TextStyle(
                      color: AppColors.onRed,
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  doctor.displayName,
                  style: t.displaySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w300,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  doctor.speciality,
                  style: t.titleMedium?.copyWith(color: AppColors.red),
                ),
                const SizedBox(height: 24),
                AppCard(
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.timeline_rounded,
                        label: 'Experience',
                        value: '${doctor.experienceYears} years',
                      ),
                      InfoRow(
                        icon: Icons.school_outlined,
                        label: 'Degrees',
                        value: doctor.degrees,
                      ),
                      InfoRow(
                        icon: Icons.verified_outlined,
                        label: 'MCI / NMC reg. no.',
                        value: doctor.regNo,
                      ),
                      InfoRow(
                        icon: Icons.account_balance_outlined,
                        label: 'College',
                        value: doctor.college,
                      ),
                      InfoRow(
                        icon: Icons.location_city_outlined,
                        label: 'City',
                        value: doctor.city,
                      ),
                      InfoRow(
                        icon: Icons.place_outlined,
                        label: 'Clinic address',
                        value: doctor.clinicAddress,
                      ),
                      InfoRow(
                        icon: Icons.phone_outlined,
                        label: 'Reception number',
                        value: doctor.phone,
                      ),
                      InfoRow(
                        icon: Icons.schedule_rounded,
                        label: 'OPD hours',
                        value: doctor.hasHours
                            ? '${prettyTime(doctor.openTime)} – ${prettyTime(doctor.closeTime)}'
                            : '',
                      ),
                      InfoRow(
                        icon: Icons.info_outline_rounded,
                        label: 'About',
                        value: doctor.about,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: 'Book consultation',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () => Navigator.of(context).push(
                      AppRoute<void>(
                        builder: (_) => BookingFormPage(doctor: doctor),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
