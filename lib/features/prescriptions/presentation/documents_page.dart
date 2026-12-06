import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../auth/data/auth_service.dart';
import '../data/prescription.dart';
import '../data/prescription_repository.dart';
import 'prescription_detail_page.dart';

/// Patient's Documents tab: all prescriptions (receipts), newest first.
class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) return const SizedBox.shrink();
    final TextTheme t = Theme.of(context).textTheme;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Text(
              'Your\ndocuments.',
              style: t.displaySmall?.copyWith(
                color: AppColors.cream,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Prescription>>(
              stream: PrescriptionRepository.instance.watchForPatient(user.uid),
              builder: (BuildContext context, AsyncSnapshot<List<Prescription>> snap) {
                if (snap.hasError) {
                  return const _Message(
                    'Could not load your documents. Check your internet and the Firestore rules.',
                  );
                }
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.coral),
                  );
                }
                final List<Prescription> list = List<Prescription>.from(snap.data!)
                  ..sort((Prescription a, Prescription b) {
                    final int byDate = b.date.compareTo(a.date);
                    if (byDate != 0) return byDate;
                    final DateTime ta = a.updatedAt ?? DateTime.now();
                    final DateTime tb = b.updatedAt ?? DateTime.now();
                    return tb.compareTo(ta);
                  });

                if (list.isEmpty) {
                  return const _Message(
                    'No prescriptions yet. After your consultation, the doctor\'s prescription appears here.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (BuildContext context, int i) {
                    final Prescription p = list[i];
                    return GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PrescriptionDetailPage(prescription: p),
                        ),
                      ),
                      child: GlassCard(
                        child: Row(
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              color: AppColors.coral,
                              size: 28,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.doctorName,
                                    style: t.titleMedium?.copyWith(
                                      color: AppColors.cream,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${prettyDate(p.date)} · ${p.items.length} ${p.items.length == 1 ? 'medicine' : 'medicines'}',
                                    style: t.bodySmall?.copyWith(
                                      color: AppColors.creamMuted,
                                    ),
                                  ),
                                  if (p.diagnosis.isNotEmpty)
                                    Text(
                                      p.diagnosis,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.bodySmall?.copyWith(
                                        color: AppColors.creamMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.creamMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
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
          style: const TextStyle(color: AppColors.creamMuted),
        ),
      ),
    );
  }
}
