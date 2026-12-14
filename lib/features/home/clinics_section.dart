import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../doctors/data/doctor.dart';
import '../doctors/data/doctor_repository.dart';
import '../doctors/presentation/doctor_detail_page.dart';
import '../../shared/widgets/responsive.dart';

/// "Clinics near you": doctors' clinics, the patient's own city first.
class ClinicsSection extends StatelessWidget {
  final String? city;

  const ClinicsSection({super.key, this.city});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final String c = (city ?? '').trim().toLowerCase();

    return StreamBuilder<List<Doctor>>(
      stream: DoctorRepository.instance.watchAll(),
      builder: (BuildContext context, AsyncSnapshot<List<Doctor>> snap) {
        final List<Doctor> list = (snap.data ?? <Doctor>[])
            .where((Doctor d) => d.city.isNotEmpty || d.clinicAddress.isNotEmpty)
            .toList()
          ..sort((Doctor a, Doctor b) {
            final int ra = c.isNotEmpty && a.city.toLowerCase() == c ? 0 : 1;
            final int rb = c.isNotEmpty && b.city.toLowerCase() == c ? 0 : 1;
            if (ra != rb) return ra.compareTo(rb);
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        if (list.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Clinics near you',
              style: t.titleLarge?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              c.isEmpty ? 'Clinics on MediConnect' : 'Showing ${city!.trim()} first',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: list.length > 8 ? 8 : list.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (BuildContext context, int i) =>
                    _ClinicCard(doctor: list[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ClinicCard extends StatelessWidget {
  final Doctor doctor;

  const _ClinicCard({required this.doctor});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final String where = <String>[
      if (doctor.clinicAddress.isNotEmpty) doctor.clinicAddress,
      if (doctor.city.isNotEmpty) doctor.city,
    ].join(', ');

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        AppRoute<void>(
          builder: (_) => DoctorDetailPage(doctor: doctor),
        ),
      ),
      child: Container(
        width: 250,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 96,
              width: double.infinity,
              color: AppColors.creamDeep,
              child: const Icon(
                Icons.local_hospital_rounded,
                size: 42,
                color: AppColors.red,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleSmall?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    doctor.speciality,
                    style: t.bodySmall?.copyWith(color: AppColors.red),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    where.isEmpty ? 'Address not added' : where,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
