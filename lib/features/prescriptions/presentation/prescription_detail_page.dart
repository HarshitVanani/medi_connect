import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/hero_background.dart';
import '../../../shared/widgets/info_row.dart';
import '../data/prescription.dart';

/// The prescription as the patient sees it (their receipt).
class PrescriptionDetailPage extends StatelessWidget {
  final Prescription prescription;

  const PrescriptionDetailPage({super.key, required this.prescription});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Prescription p = prescription;

    return Scaffold(
      body: HeroBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.cream,
                  ),
                ),
                Text(
                  'MEDICONNECT',
                  style: t.labelSmall?.copyWith(
                    color: AppColors.coral,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Prescription',
                  style: t.displaySmall?.copyWith(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w300,
                  ),
                ),
                const SizedBox(height: 20),
                GlassCard(
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.medical_services_outlined,
                        label: 'Doctor',
                        value: '${p.doctorName} · ${p.doctorSpeciality}',
                      ),
                      InfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Patient',
                        value: p.patientName,
                      ),
                      InfoRow(
                        icon: Icons.event_rounded,
                        label: 'Date',
                        value: prettyDate(p.date),
                      ),
                      InfoRow(
                        icon: Icons.fact_check_outlined,
                        label: 'Diagnosis',
                        value: p.diagnosis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Rx',
                  style: t.headlineMedium?.copyWith(
                    color: AppColors.coral,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ...p.items.asMap().entries.map(
                      (MapEntry<int, PrescriptionItem> e) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${e.key + 1}.',
                                style: t.titleMedium?.copyWith(
                                  color: AppColors.coral,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.value.displayName,
                                      style: t.titleSmall?.copyWith(
                                        color: AppColors.cream,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      e.value.directions,
                                      style: t.bodyMedium?.copyWith(
                                        color: AppColors.creamMuted,
                                      ),
                                    ),
                                    if (e.value.notes.isNotEmpty)
                                      Text(
                                        e.value.notes,
                                        style: t.bodySmall?.copyWith(
                                          color: AppColors.creamMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                if (p.advice.isNotEmpty || p.followUpDate.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  GlassCard(
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.lightbulb_outline_rounded,
                          label: 'Advice',
                          value: p.advice,
                        ),
                        InfoRow(
                          icon: Icons.event_repeat_rounded,
                          label: 'Follow-up',
                          value: p.followUpDate.isEmpty
                              ? ''
                              : prettyDate(p.followUpDate),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Text(
                  'Take medicines only as prescribed. Contact your doctor if you feel worse.',
                  style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
