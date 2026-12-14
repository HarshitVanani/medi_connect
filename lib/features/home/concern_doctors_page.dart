import 'package:flutter/material.dart';

import '../../core/data/concerns.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/app_card.dart';
import '../appointments/data/appointment.dart';
import '../appointments/presentation/booking_form_page.dart';
import '../doctors/data/doctor.dart';
import '../doctors/data/doctor_repository.dart';
import '../doctors/presentation/doctor_detail_page.dart';
import '../../shared/widgets/responsive.dart';

/// Doctors for one concern, with direct "Book visit" and "Video visit" buttons.
class ConcernDoctorsPage extends StatelessWidget {
  final Concern concern;

  const ConcernDoctorsPage({super.key, required this.concern});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 24, 0),
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, color: AppColors.ink),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      concern.label,
                      style: t.displaySmall?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w300,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Doctors for ${concern.specialities.join(' · ')}',
                      style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<List<Doctor>>(
                  stream: DoctorRepository.instance.watchAll(),
                  builder: (BuildContext context, AsyncSnapshot<List<Doctor>> snap) {
                    if (snap.hasError) {
                      return const _Message('Could not load doctors. Check your internet.');
                    }
                    if (!snap.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(color: AppColors.red),
                      );
                    }
                    final List<Doctor> list = snap.data!
                        .where((Doctor d) => concern.specialities.contains(d.speciality))
                        .toList()
                      ..sort(
                        (Doctor a, Doctor b) =>
                            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                      );
                    if (list.isEmpty) {
                      return const _Message(
                        'No doctors are listed for this concern yet. Try the Search tab.',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (BuildContext context, int i) =>
                          _DoctorBookingCard(doctor: list[i]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DoctorBookingCard extends StatelessWidget {
  final Doctor doctor;

  const _DoctorBookingCard({required this.doctor});

  void _book(BuildContext context, String visitType) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => BookingFormPage(doctor: doctor, initialVisitType: visitType),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final String meta = <String>[
      if (doctor.city.isNotEmpty) doctor.city,
      '${doctor.experienceYears} yrs exp',
    ].join(' · ');

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(
              AppRoute<void>(
                builder: (_) => DoctorDetailPage(doctor: doctor),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.red,
                  child: Text(
                    doctor.initial,
                    style: const TextStyle(
                      color: AppColors.onRed,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.displayName,
                        style: t.titleMedium?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        doctor.speciality,
                        style: t.bodyMedium?.copyWith(color: AppColors.red),
                      ),
                      Text(
                        meta,
                        style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _book(context, VisitType.video),
                  icon: const Icon(Icons.videocam_outlined, size: 18),
                  label: const Text('Video consult'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.red,
                    side: const BorderSide(color: AppColors.red),
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => _book(context, VisitType.inPerson),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: AppColors.onRed,
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(46),
                    textStyle: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Book OPD visit'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String text;

  const _Message(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.inkMuted),
        ),
      ),
    );
  }
}
