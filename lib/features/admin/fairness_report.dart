import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/name_utils.dart';
import '../../shared/widgets/app_card.dart';
import '../appointments/data/appointment.dart';

/// Admin: how fairly each doctor runs the queue.
/// Requests, accepted, declines (with reasons), emergency priorities (with
/// reasons) and urgent flags marked "not urgent". Doctors with unusually many
/// declines or emergencies are highlighted for review.
class FairnessReport extends StatefulWidget {
  const FairnessReport({super.key});

  @override
  State<FairnessReport> createState() => _FairnessReportState();
}

class _DoctorStats {
  final String doctorUid;
  String name = '';
  int requests = 0;
  int accepted = 0;
  int declined = 0;
  int priority = 0;
  int urgentFlags = 0;
  int notUrgent = 0;
  final Map<String, int> declineReasons = <String, int>{};
  final List<String> priorityReasons = <String>[];

  _DoctorStats(this.doctorUid);

  double get declineRate => requests == 0 ? 0 : declined / requests;
  double get priorityRate => requests == 0 ? 0 : priority / requests;

  /// Worth a closer look: at least 10 requests and many declines or
  /// emergencies compared with the total.
  bool get flagged =>
      requests >= 10 && (declineRate > 0.30 || priorityRate > 0.15);
}

class _FairnessReportState extends State<FairnessReport> {
  int _days = 30; // 0 = all time
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      FirebaseFirestore.instance.collection('appointments').snapshots();

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          debugPrint('MEDICONNECT ERROR (fairness report): ${snap.error}');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load the report.\n${snap.error}\n\nPublish the latest Firestore rules.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator(color: AppColors.red));
        }
        final String? from = _days == 0
            ? null
            : dateKey(DateTime.now().subtract(Duration(days: _days)));
        final Map<String, _DoctorStats> by = <String, _DoctorStats>{};
        for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.data!.docs) {
          final Appointment a = Appointment.fromDoc(d);
          if (from != null && a.date.compareTo(from) < 0) continue;
          final _DoctorStats s = by.putIfAbsent(a.doctorUid, () => _DoctorStats(a.doctorUid));
          s.name = a.doctorName;
          s.requests++;
          if (a.status == AppointmentStatus.declined) {
            s.declined++;
            final String r = (a.declineReason ?? '').isEmpty ? 'No reason (old record)' : a.declineReason!;
            s.declineReasons[r] = (s.declineReasons[r] ?? 0) + 1;
          } else if (a.status != AppointmentStatus.pending &&
              a.status != AppointmentStatus.cancelled) {
            s.accepted++;
          }
          if (a.priority) {
            s.priority++;
            s.priorityReasons.add('${prettyDate(a.date)} · ${a.patientName}: ${a.priorityReason ?? '-'}');
          }
          if (a.urgentSigns.isNotEmpty) s.urgentFlags++;
          if (a.urgentReview == 'not_urgent') s.notUrgent++;
        }
        final List<_DoctorStats> list = by.values.toList()
          ..sort((a, b) {
            if (a.flagged != b.flagged) return a.flagged ? -1 : 1;
            return b.requests.compareTo(a.requests);
          });

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final int d in <int>[7, 30, 90, 0])
                  ChoiceChip(
                    label: Text(d == 0 ? 'All time' : 'Last $d days'),
                    selected: _days == d,
                    onSelected: (_) => setState(() => _days = d),
                    selectedColor: AppColors.red,
                    labelStyle: TextStyle(
                      color: _days == d ? AppColors.onRed : AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No appointments in this period.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.inkMuted)),
              ),
            for (final _DoctorStats s in list) ...[
              AppCard(
                borderColor: s.flagged ? AppColors.danger : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(withDr(s.name),
                              style: t.titleMedium?.copyWith(
                                  color: AppColors.ink, fontWeight: FontWeight.w700)),
                        ),
                        if (s.flagged)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.danger,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text('Review',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _Num('Requests', '${s.requests}'),
                        _Num('Accepted', '${s.accepted}'),
                        _Num('Declined', '${s.declined} (${(s.declineRate * 100).round()}%)',
                            warn: s.declineRate > 0.30),
                        _Num('Emergency', '${s.priority} (${(s.priorityRate * 100).round()}%)',
                            warn: s.priorityRate > 0.15),
                        _Num('Red-flag reports', '${s.urgentFlags} · ${s.notUrgent} not urgent'),
                      ],
                    ),
                    if (s.declineReasons.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('Decline reasons', style: t.labelLarge?.copyWith(color: AppColors.inkMuted)),
                      for (final MapEntry<String, int> e in s.declineReasons.entries)
                        Text('• ${e.key} ×${e.value}', style: t.bodySmall?.copyWith(color: AppColors.ink)),
                    ],
                    if (s.priorityReasons.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('Emergency priorities', style: t.labelLarge?.copyWith(color: AppColors.inkMuted)),
                      for (final String r in s.priorityReasons.take(10))
                        Text('• $r', style: t.bodySmall?.copyWith(color: AppColors.ink)),
                      if (s.priorityReasons.length > 10)
                        Text('… and ${s.priorityReasons.length - 10} more',
                            style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              '"Review" appears when a doctor has 10+ requests and declines more than 30% '
              'or gives emergency priority to more than 15% of them.',
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
        );
      },
    );
  }
}

class _Num extends StatelessWidget {
  final String label;
  final String value;
  final bool warn;

  const _Num(this.label, this.value, {this.warn = false});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: t.titleSmall?.copyWith(
                color: warn ? AppColors.danger : AppColors.ink, fontWeight: FontWeight.w700)),
        Text(label, style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
      ],
    );
  }
}
