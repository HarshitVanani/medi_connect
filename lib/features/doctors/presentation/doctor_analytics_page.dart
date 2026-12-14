import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../appointments/data/appointment.dart';
import '../../appointments/data/appointment_repository.dart';
import '../../prescriptions/data/prescription.dart';
import '../../prescriptions/data/prescription_repository.dart';

/// Practice analytics for the doctor: OPD load, consultation time,
/// teleconsultation share, common diagnoses and medications, follow-ups.
class DoctorAnalyticsPage extends StatefulWidget {
  final String doctorUid;

  const DoctorAnalyticsPage({super.key, required this.doctorUid});

  @override
  State<DoctorAnalyticsPage> createState() => _DoctorAnalyticsPageState();
}

class _DoctorAnalyticsPageState extends State<DoctorAnalyticsPage> {
  int _days = 30;
  late final Future<List<Prescription>> _rx = PrescriptionRepository.instance.forDoctor(widget.doctorUid);
  late final Stream<List<Appointment>> _appts = AppointmentRepository.instance.watchForDoctor(widget.doctorUid);

  bool _inPeriod(String date) {
    final DateTime? d = DateTime.tryParse(date);
    if (d == null) return false;
    final DateTime from = DateTime.now().subtract(Duration(days: _days));
    return !d.isBefore(DateTime(from.year, from.month, from.day));
  }

  static String _diagKey(String diagnosis) {
    final String first = diagnosis.split('\n').first.trim();
    if (first.isEmpty) return '';
    final String x = first.replaceAll(RegExp(r'[.;,]+$'), '');
    return x.length > 40 ? '${x.substring(0, 40)}…' : '${x[0].toUpperCase()}${x.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Practice analytics')),
      body: StreamBuilder<List<Appointment>>(
        stream: _appts,
        builder: (BuildContext context, AsyncSnapshot<List<Appointment>> aSnap) {
          return FutureBuilder<List<Prescription>>(
            future: _rx,
            builder: (BuildContext context, AsyncSnapshot<List<Prescription>> rSnap) {
              if (aSnap.hasError || rSnap.hasError) {
                return const Center(child: Text('Could not load analytics. Check your internet.'));
              }
              if (!aSnap.hasData || !rSnap.hasData) {
                return const Center(child: CircularProgressIndicator(color: AppColors.red));
              }
              final List<Appointment> appts = aSnap.data!.where((Appointment a) => _inPeriod(a.date)).toList();
              final List<Prescription> rx = rSnap.data!.where((Prescription p) => _inPeriod(p.date)).toList();
              final List<Appointment> done =
                  appts.where((Appointment a) => a.status == AppointmentStatus.completed).toList();
              final int tele = done.where((Appointment a) => a.isVideo).length;
              final int noShow = appts.where((Appointment a) => a.status == AppointmentStatus.noShow).length;
              final int declined = appts.where((Appointment a) => a.status == AppointmentStatus.declined).length;
              final int followUps = done.where((Appointment a) => a.isRecheck).length;
              final List<double> mins = <double>[
                for (final Appointment a in done)
                  if (a.startedAt != null && a.completedAt != null)
                    a.completedAt!.difference(a.startedAt!).inSeconds / 60.0,
              ].where((double m) => m > 0.5 && m < 120).toList();
              final double avg = mins.isEmpty ? 0 : mins.reduce((double x, double y) => x + y) / mins.length;

              // Consultations per day (last 14 days of the period, oldest first)
              final int barDays = math.min(_days, 14);
              final DateTime today = DateTime.now();
              final List<MapEntry<String, int>> perDay = <MapEntry<String, int>>[
                for (int i = barDays - 1; i >= 0; i--)
                  MapEntry<String, int>(
                    dateKey(today.subtract(Duration(days: i))),
                    done.where((Appointment a) => a.date == dateKey(today.subtract(Duration(days: i)))).length,
                  ),
              ];

              final Map<String, int> diag = <String, int>{};
              final Map<String, int> meds = <String, int>{};
              for (final Prescription p in rx) {
                final String k = _diagKey(p.diagnosis);
                if (k.isNotEmpty) diag[k] = (diag[k] ?? 0) + 1;
                for (final PrescriptionItem i in p.items) {
                  meds[i.name] = (meds[i.name] ?? 0) + 1;
                }
              }
              List<MapEntry<String, int>> top(Map<String, int> m) =>
                  (m.entries.toList()..sort((MapEntry<String, int> a, MapEntry<String, int> b) => b.value.compareTo(a.value)))
                      .take(8)
                      .toList();
              final int dueFollowUps = rx
                  .where((Prescription p) => p.followUpDate.isNotEmpty && p.followUpDate.compareTo(todayKey()) <= 0)
                  .length;

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final int d in const <int>[7, 30, 90])
                        ChoiceChip(
                          label: Text('$d days'),
                          selected: _days == d,
                          onSelected: (_) => setState(() => _days = d),
                          selectedColor: AppColors.red,
                          labelStyle: TextStyle(
                              color: _days == d ? AppColors.onRed : AppColors.ink, fontWeight: FontWeight.w600),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.9,
                    children: [
                      _Kpi('${done.length}', 'Consultations'),
                      _Kpi(mins.isEmpty ? '—' : '${avg.toStringAsFixed(1)} min', 'Mean consultation time'),
                      _Kpi(done.isEmpty ? '—' : '${(tele * 100 / done.length).round()}%', 'Teleconsultations'),
                      _Kpi('$followUps', 'Follow-up visits seen'),
                      _Kpi('$noShow', 'No-shows'),
                      _Kpi('$declined', 'Requests declined'),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _Title('OPD LOAD · LAST $barDays DAYS'),
                  _Bars(perDay),
                  const SizedBox(height: 22),
                  _Title('COMMON DIAGNOSES'),
                  if (diag.isEmpty)
                    Text('No diagnoses recorded in this period.', style: t.bodySmall?.copyWith(color: AppColors.inkMuted))
                  else
                    _Ranked(top(diag)),
                  const SizedBox(height: 22),
                  _Title('MOST PRESCRIBED MEDICATIONS'),
                  if (meds.isEmpty)
                    Text('No prescriptions in this period.', style: t.bodySmall?.copyWith(color: AppColors.inkMuted))
                  else
                    _Ranked(top(meds)),
                  const SizedBox(height: 22),
                  _Title('FOLLOW-UP'),
                  Text(
                    dueFollowUps == 0
                        ? 'No follow-ups were due in this period.'
                        : '$followUps follow-up visits completed · $dueFollowUps follow-ups were due '
                            '(${(math.min(followUps, dueFollowUps) * 100 / dueFollowUps).round()}% adherence)',
                    style: t.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('Counts come from your appointments and prescriptions in MediConnect.',
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: AppColors.red, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
      );
}

class _Kpi extends StatelessWidget {
  final String value;
  final String label;

  const _Kpi(this.value, this.label);

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(value, style: t.headlineSmall?.copyWith(color: AppColors.red, fontWeight: FontWeight.w700)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: AppColors.ink)),
        ],
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  final List<MapEntry<String, int>> data;

  const _Bars(this.data);

  @override
  Widget build(BuildContext context) {
    final int maxV = data.fold(0, (int m, MapEntry<String, int> e) => math.max(m, e.value));
    final TextStyle small = Theme.of(context).textTheme.labelSmall!.copyWith(color: AppColors.inkMuted, fontSize: 10);
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final MapEntry<String, int> e in data)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (e.value > 0) Text('${e.value}', style: small.copyWith(color: AppColors.ink)),
                    const SizedBox(height: 2),
                    Container(
                      height: maxV == 0 ? 2 : math.max(2, 100.0 * e.value / maxV),
                      decoration: BoxDecoration(
                        color: e.value == 0 ? AppColors.line : AppColors.red,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(e.key.substring(8), style: small),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Ranked extends StatelessWidget {
  final List<MapEntry<String, int>> items;

  const _Ranked(this.items);

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final int maxV = items.isEmpty ? 1 : items.first.value;
    return Column(
      children: [
        for (final MapEntry<String, int> e in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(flex: 5, child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium)),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: e.value / maxV,
                      minHeight: 8,
                      color: AppColors.red,
                      backgroundColor: AppColors.line,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(width: 28, child: Text('${e.value}', textAlign: TextAlign.end, style: t.bodySmall)),
              ],
            ),
          ),
      ],
    );
  }
}
