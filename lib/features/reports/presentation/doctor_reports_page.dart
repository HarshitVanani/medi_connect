import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../appointments/data/appointment.dart';
import '../../auth/data/auth_service.dart';
import '../data/medical_report.dart';
import '../data/report_repository.dart';
import 'report_widgets.dart';
import '../../../shared/widgets/responsive.dart';

enum _Filter { awaiting, reviewed, all }

/// Doctor's "Reports" tab: every report patients shared, newest first,
/// with "Awaiting review" on top by default.
class DoctorReportsPage extends StatefulWidget {
  const DoctorReportsPage({super.key});

  @override
  State<DoctorReportsPage> createState() => _DoctorReportsPageState();
}

class _DoctorReportsPageState extends State<DoctorReportsPage> {
  Stream<List<MedicalReport>>? _stream;
  final TextEditingController _search = TextEditingController();
  String _query = '';
  _Filter _filter = _Filter.awaiting;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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
              'Investigation\nreports.',
              style: t.displaySmall?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<MedicalReport>>(
              stream: _stream ??= ReportRepository.instance.watchForDoctor(user.uid),
              builder: (BuildContext context, AsyncSnapshot<List<MedicalReport>> snap) {
                if (snap.hasError) {
                  debugPrint('MEDICONNECT ERROR (doctor reports): ${snap.error}');
                  return const _Msg('Could not load reports. Check your internet.');
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator(color: AppColors.red));
                }
                final List<MedicalReport> all = snap.data!;
                final int awaiting = all.where((MedicalReport r) => !r.isReviewed).length;
                final List<MedicalReport> shown = all.where((MedicalReport r) {
                  if (_filter == _Filter.awaiting && r.isReviewed) return false;
                  if (_filter == _Filter.reviewed && !r.isReviewed) return false;
                  if (_query.isEmpty) return true;
                  final String hay = <String>[
                    r.patientName,
                    r.title,
                    ReportType.label(r.type),
                    r.reportDate,
                    prettyDate(r.reportDate),
                    r.doctorNote,
                  ].join(' ').toLowerCase();
                  return hay.contains(_query);
                }).toList();

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                      child: TextField(
                        controller: _search,
                        onChanged: (String v) => setState(() => _query = v.trim().toLowerCase()),
                        decoration: InputDecoration(
                          hintText: 'Search patient or report…',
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
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        children: [
                          _chip('Awaiting review ($awaiting)', _Filter.awaiting),
                          const SizedBox(width: 8),
                          _chip('Reviewed (${all.length - awaiting})', _Filter.reviewed),
                          const SizedBox(width: 8),
                          _chip('All (${all.length})', _Filter.all),
                        ],
                      ),
                    ),
                    Expanded(
                      child: shown.isEmpty
                          ? _Msg(all.isEmpty
                              ? 'Investigation reports your patients share (lab tests, X-rays, imaging) '
                                  'will appear here.'
                              : _filter == _Filter.awaiting && _query.isEmpty
                                  ? 'All caught up. No reports pending review.'
                                  : 'No reports match.')
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(24, 6, 24, 130),
                              itemCount: shown.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, int i) =>
                                  ReportTile(report: shown[i], asDoctor: true),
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

  Widget _chip(String label, _Filter f) {
    final bool on = _filter == f;
    return ChoiceChip(
      label: Text(label),
      selected: on,
      showCheckmark: false,
      selectedColor: AppColors.red,
      backgroundColor: AppColors.white,
      side: BorderSide(color: on ? AppColors.red : AppColors.line),
      labelStyle: TextStyle(
        color: on ? AppColors.onRed : AppColors.ink,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => _filter = f),
    );
  }
}

/// One patient's reports with this doctor (all visits) + "Add report".
/// Opened from the Now Serving card.
class PatientReportsPage extends StatefulWidget {
  final Appointment appointment;

  const PatientReportsPage({super.key, required this.appointment});

  @override
  State<PatientReportsPage> createState() => _PatientReportsPageState();
}

class _PatientReportsPageState extends State<PatientReportsPage> {
  late final Stream<List<MedicalReport>> _stream =
      ReportRepository.instance.watchForDoctor(widget.appointment.doctorUid);

  @override
  Widget build(BuildContext context) {
    final Appointment a = widget.appointment;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: Text('${a.patientName} · reports'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.red,
        foregroundColor: AppColors.onRed,
        onPressed: () => openAddReport(context, a, byDoctor: true),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add report'),
      ),
      body: StreamBuilder<List<MedicalReport>>(
        stream: _stream,
        builder: (BuildContext context, AsyncSnapshot<List<MedicalReport>> snap) {
          if (snap.hasError) return const _Msg('Could not load reports.');
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator(color: AppColors.red));
          }
          final List<MedicalReport> mine = snap.data!
              .where((MedicalReport r) => r.patientUid == a.patientUid)
              .toList();
          if (mine.isEmpty) {
            return const _Msg('No reports from this patient yet.');
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            itemCount: mine.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, int i) => ReportTile(
              report: mine[i],
              asDoctor: true,
              showPatient: false,
            ),
          );
        },
      ),
    );
  }
}

/// Button for the Now Serving card: "Reports · 2 to review".
class PatientReportsButton extends StatefulWidget {
  final Appointment appointment;
  final Color accent;

  const PatientReportsButton({super.key, required this.appointment, required this.accent});

  @override
  State<PatientReportsButton> createState() => _PatientReportsButtonState();
}

class _PatientReportsButtonState extends State<PatientReportsButton> {
  late Stream<List<MedicalReport>> _stream =
      ReportRepository.instance.watchForDoctor(widget.appointment.doctorUid);

  @override
  void didUpdateWidget(PatientReportsButton old) {
    super.didUpdateWidget(old);
    if (old.appointment.doctorUid != widget.appointment.doctorUid) {
      _stream = ReportRepository.instance.watchForDoctor(widget.appointment.doctorUid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Appointment a = widget.appointment;
    return StreamBuilder<List<MedicalReport>>(
      stream: _stream,
      builder: (BuildContext context, AsyncSnapshot<List<MedicalReport>> snap) {
        final List<MedicalReport> mine = (snap.data ?? <MedicalReport>[])
            .where((MedicalReport r) => r.patientUid == a.patientUid)
            .toList();
        final int toReview = mine.where((MedicalReport r) => !r.isReviewed).length;
        final String label = mine.isEmpty
            ? 'Reports · add'
            : toReview > 0
                ? 'Reports (${mine.length}) · $toReview to review'
                : 'Reports (${mine.length})';
        return SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(AppRoute<void>(
              builder: (_) => PatientReportsPage(appointment: a),
            )),
            icon: Badge(
              isLabelVisible: toReview > 0,
              backgroundColor: AppColors.red,
              smallSize: 8,
              child: const Icon(Icons.folder_copy_outlined),
            ),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              foregroundColor: widget.accent,
              side: BorderSide(color: widget.accent),
              backgroundColor: AppColors.white,
              shape: const StadiumBorder(),
              minimumSize: const Size.fromHeight(50),
            ),
          ),
        );
      },
    );
  }
}

class _Msg extends StatelessWidget {
  final String text;

  const _Msg(this.text);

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
