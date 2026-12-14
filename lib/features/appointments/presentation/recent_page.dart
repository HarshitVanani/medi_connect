import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/app_card.dart';
import '../../auth/data/auth_service.dart';
import '../../prescriptions/data/prescription.dart';
import '../../prescriptions/data/prescription_repository.dart';
import '../../prescriptions/presentation/prescription_detail_page.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';
import 'visit_badge.dart';
import '../../../shared/widgets/responsive.dart';

/// Doctor's "Recent" tab: consultations already completed, newest first.
class RecentPage extends StatefulWidget {
  const RecentPage({super.key});

  @override
  State<RecentPage> createState() => _RecentPageState();
}

class _RecentPageState extends State<RecentPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  DateTime? _onDate;
  Stream<List<Appointment>>? _stream;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: _onDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: 'Show consultations on',
    );
    if (d != null) setState(() => _onDate = d);
  }

  Future<void> _open(BuildContext context, Appointment a) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);
    try {
      final Prescription? p = await PrescriptionRepository.instance.get(a.id);
      if (p == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No Rx was written for this consultation.')),
        );
        return;
      }
      navigator.push(
        AppRoute<void>(
          builder: (_) => PrescriptionDetailPage(prescription: p),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
    }
  }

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
              'Recent\nconsultations.',
              style: t.displaySmall?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Appointment>>(
              stream: _stream ??= AppointmentRepository.instance.watchForDoctor(user.uid),
              builder: (BuildContext context, AsyncSnapshot<List<Appointment>> snap) {
                if (snap.hasError) {
                  return const _Message('Could not load records. Check your internet.');
                }
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.red),
                  );
                }
                final List<Appointment> list = snap.data!
                    .where((Appointment a) => a.status == AppointmentStatus.completed)
                    .toList()
                  ..sort((Appointment a, Appointment b) {
                    final int byDate = b.date.compareTo(a.date);
                    if (byDate != 0) return byDate;
                    final DateTime ta = a.completedAt ?? a.sortTime;
                    final DateTime tb = b.completedAt ?? b.sortTime;
                    return tb.compareTo(ta);
                  });

                if (list.isEmpty) {
                  return const _Message(
                    'Finished consultations will appear here with their prescriptions.',
                  );
                }

                // Totals (all time).
                final int consultations = list.length;
                final int patients =
                    list.map((Appointment a) => a.patientUid).toSet().length;
                final String today = todayKey();
                final int todayCount =
                    list.where((Appointment a) => a.date == today).length;

                // Search + date filter.
                final String? dayKey = _onDate == null ? null : dateKey(_onDate!);
                final List<Appointment> shown = list.where((Appointment a) {
                  if (dayKey != null && a.date != dayKey) return false;
                  if (_query.isEmpty) return true;
                  final String hay = <String>[
                    a.patientName,
                    a.issue,
                    a.contact,
                    a.city,
                    a.date,
                    prettyDate(a.date),
                    a.code,
                  ].join(' ').toLowerCase();
                  return hay.contains(_query);
                }).toList();

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Expanded(child: _Stat(value: patients, label: 'Patients examined')),
                            Expanded(child: _Stat(value: consultations, label: 'Consultations')),
                            Expanded(child: _Stat(value: todayCount, label: 'Today')),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _search,
                              onChanged: (String v) =>
                                  setState(() => _query = v.trim().toLowerCase()),
                              decoration: InputDecoration(
                                hintText: 'Search patient, complaint, phone…',
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _query.isEmpty
                                    ? null
                                    : IconButton(
                                        icon: const Icon(Icons.close_rounded),
                                        onPressed: () {
                                          _search.clear();
                                          setState(() => _query = '');
                                        },
                                      ),
                                filled: true,
                                fillColor: AppColors.white,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(28),
                                  borderSide: const BorderSide(color: AppColors.line),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(28),
                                  borderSide: const BorderSide(color: AppColors.line),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(28),
                                  borderSide: const BorderSide(color: AppColors.red),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: _onDate != null ? AppColors.red : AppColors.white,
                            shape: CircleBorder(
                              side: BorderSide(
                                color: _onDate != null ? AppColors.red : AppColors.line,
                              ),
                            ),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: _pickDate,
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Icon(
                                  Icons.calendar_month_rounded,
                                  color: _onDate != null ? AppColors.onRed : AppColors.ink,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_onDate != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: InputChip(
                            label: Text(prettyDate(dateKey(_onDate!))),
                            avatar: const Icon(Icons.event_rounded, size: 16),
                            onDeleted: () => setState(() => _onDate = null),
                            backgroundColor: AppColors.creamDeep,
                            side: BorderSide.none,
                          ),
                        ),
                      ),
                    Expanded(
                      child: shown.isEmpty
                          ? const _Message('No consultations match your search.')
                          : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 130),
                  itemCount: shown.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (BuildContext context, int i) {
                    final Appointment a = shown[i];
                    return GestureDetector(
                      onTap: () => _open(context, a),
                      child: AppCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.patientName,
                                    style: t.titleMedium?.copyWith(
                                      color: AppColors.ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    prettyDate(a.date),
                                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    a.issue,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.bodyMedium?.copyWith(color: AppColors.ink),
                                  ),
                                  const SizedBox(height: 8),
                                  VisitBadge(video: a.isVideo),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.inkMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                          ),
                    ),
                  ],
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
          style: const TextStyle(color: AppColors.inkMuted),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          '$value',
          style: t.headlineSmall?.copyWith(
            color: AppColors.red,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
      ],
    );
  }
}
