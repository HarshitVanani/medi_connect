import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/name_utils.dart';
import '../../../shared/widgets/app_card.dart';
import '../../appointments/data/appointment.dart';
import '../../appointments/data/appointment_repository.dart';
import '../../auth/data/auth_service.dart';
import '../../recheck/recheck_service.dart';
import '../../recheck/recheck_watcher.dart';
import '../../reports/data/medical_report.dart';
import '../../reports/data/report_repository.dart';
import '../../reports/presentation/report_widgets.dart';
import '../../transcribe/transcript_model.dart';
import '../../transcribe/transcript_repository.dart';
import '../../transcribe/transcript_view_page.dart';
import '../data/prescription.dart';
import '../data/prescription_repository.dart';
import 'prescription_detail_page.dart';
import '../../../shared/widgets/responsive.dart';

/// Patient's Care Plan.
///
/// One main container per APPOINTMENT with its transcript and prescription.
/// Search (doctor, medicine, diagnosis, appointment no.), filter by date,
/// bookmarks, and a live re-checkup countdown on each visit.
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
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: Text(
              'Your care\nplan.',
              style: t.displaySmall?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
          ),
          RecheckWatcher(patientUid: user.uid),
          Expanded(child: _GroupedList(uid: user.uid)),
        ],
      ),
    );
  }
}

/// Everything saved for one appointment.
class _Visit {
  final String appointmentId;
  Prescription? prescription;
  Transcript? transcript;
  Appointment? appointment;
  final List<MedicalReport> reports = <MedicalReport>[];

  _Visit(this.appointmentId);

  String get doctorName =>
      prescription?.doctorName ??
      transcript?.doctorName ??
      appointment?.doctorName ??
      (reports.isNotEmpty ? reports.first.doctorName : '');
  String get speciality {
    final String s = prescription?.doctorSpeciality ?? '';
    if (s.isNotEmpty) return s;
    final String t = transcript?.doctorSpeciality ?? '';
    return t.isNotEmpty ? t : (appointment?.doctorSpeciality ?? '');
  }

  String get date =>
      prescription?.date ??
      transcript?.date ??
      appointment?.date ??
      (reports.isNotEmpty ? reports.first.reportDate : '');

  String get shortId => appointmentId.length > 6
      ? appointmentId.substring(0, 6).toUpperCase()
      : appointmentId.toUpperCase();

  DateTime get latest {
    DateTime best = prescription?.updatedAt ?? DateTime(0);
    final DateTime b = transcript?.savedAt ?? DateTime(0);
    if (b.isAfter(best)) best = b;
    for (final MedicalReport r in reports) {
      final DateTime c = r.createdAt ?? DateTime.now();
      if (c.isAfter(best)) best = c;
    }
    return best;
  }

  /// Everything the search box looks through.
  String get searchText => <String>[
        doctorName,
        speciality,
        date,
        prettyDate(date),
        shortId,
        prescription?.diagnosis ?? '',
        prescription?.advice ?? '',
        ...?prescription?.items.map((PrescriptionItem i) => i.displayName),
        transcript?.text ?? '',
        ...reports.map((MedicalReport r) =>
            '${r.title} ${ReportType.label(r.type)} ${r.doctorNote}'),
      ].join(' ').toLowerCase();
}

class _GroupedList extends StatefulWidget {
  final String uid;

  const _GroupedList({required this.uid});

  @override
  State<_GroupedList> createState() => _GroupedListState();
}

class _GroupedListState extends State<_GroupedList> {
  // Created once so rebuilds don't restart the listeners.
  late final Stream<List<Prescription>> _presc =
      PrescriptionRepository.instance.watchForPatient(widget.uid);
  late final Stream<List<Transcript>> _trans =
      TranscriptRepository.instance.watchForPatient(widget.uid);
  late final Stream<List<Appointment>> _appts =
      AppointmentRepository.instance.watchForPatient(widget.uid);
  late final Stream<List<MedicalReport>> _reports =
      ReportRepository.instance.watchForPatient(widget.uid);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _userDoc =
      AuthService.instance.userDoc(widget.uid);

  final TextEditingController _search = TextEditingController();
  String _query = '';
  DateTime? _onDate;
  bool _onlyBookmarked = false;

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
      lastDate: DateTime(now.year + 1),
      helpText: 'Show visits on',
    );
    if (d != null) setState(() => _onDate = d);
  }

  Future<void> _toggleBookmark(String apptId, bool isMarked) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(widget.uid).update(
        <String, dynamic>{
          'bookmarks': isMarked
              ? FieldValue.arrayRemove(<String>[apptId])
              : FieldValue.arrayUnion(<String>[apptId]),
        },
      );
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (bookmark): $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the bookmark.')),
        );
      }
    }
  }

  Widget _toolbar(int bookmarkCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (String v) => setState(() => _query = v.trim().toLowerCase()),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search doctor, medicine, diagnosis, appt no…',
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
              _RoundIcon(
                tooltip: 'Filter by date',
                icon: Icons.calendar_month_rounded,
                active: _onDate != null,
                onTap: _pickDate,
              ),
              const SizedBox(width: 8),
              _RoundIcon(
                tooltip: 'Show bookmarked only',
                icon: _onlyBookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                active: _onlyBookmarked,
                badge: bookmarkCount,
                onTap: () => setState(() => _onlyBookmarked = !_onlyBookmarked),
              ),
            ],
          ),
          if (_onDate != null || _onlyBookmarked)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (_onDate != null)
                    InputChip(
                      label: Text(prettyDate(dateKey(_onDate!))),
                      avatar: const Icon(Icons.event_rounded, size: 16),
                      onDeleted: () => setState(() => _onDate = null),
                      backgroundColor: AppColors.creamDeep,
                      side: BorderSide.none,
                    ),
                  if (_onlyBookmarked)
                    InputChip(
                      label: const Text('Bookmarked'),
                      avatar: const Icon(Icons.bookmark_rounded, size: 16),
                      onDeleted: () => setState(() => _onlyBookmarked = false),
                      backgroundColor: AppColors.creamDeep,
                      side: BorderSide.none,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _userDoc,
      builder: (context, userSnap) {
        final Set<String> bookmarks = <String>{
          ...((userSnap.data?.data()?['bookmarks'] as List<dynamic>?) ?? <dynamic>[])
              .whereType<String>(),
        };
        return StreamBuilder<List<Appointment>>(
          stream: _appts,
          builder: (context, apptSnap) {
            final List<Appointment> appts = apptSnap.data ?? <Appointment>[];
            return StreamBuilder<List<Prescription>>(
              stream: _presc,
              builder: (context, prescSnap) {
                return StreamBuilder<List<Transcript>>(
                  stream: _trans,
                  builder: (context, transSnap) {
                   return StreamBuilder<List<MedicalReport>>(
                    stream: _reports,
                    builder: (context, repSnap) {
                    if (repSnap.hasError) {
                      debugPrint('MEDICONNECT ERROR (care plan reports): ${repSnap.error}');
                    }
                    if (prescSnap.hasError) {
                      debugPrint('MEDICONNECT ERROR (care plan prescriptions): ${prescSnap.error}');
                    }
                    if (transSnap.hasError) {
                      debugPrint('MEDICONNECT ERROR (care plan transcripts): ${transSnap.error}');
                    }
                    final bool waiting = !prescSnap.hasData &&
                        !prescSnap.hasError &&
                        !transSnap.hasData &&
                        !transSnap.hasError;

                    final Map<String, _Visit> byAppt = <String, _Visit>{};
                    for (final Prescription p in prescSnap.data ?? <Prescription>[]) {
                      byAppt.putIfAbsent(p.appointmentId, () => _Visit(p.appointmentId))
                          .prescription = p;
                    }
                    for (final Transcript tr in transSnap.data ?? <Transcript>[]) {
                      byAppt.putIfAbsent(tr.appointmentId, () => _Visit(tr.appointmentId))
                          .transcript = tr;
                    }
                    for (final MedicalReport r in repSnap.data ?? <MedicalReport>[]) {
                      // Care Plan shows a visit's documents only after the
                      // doctor has reviewed them (saved/unreviewed ones stay
                      // in My Health → Documents).
                      if (r.isPrivate || !r.isReviewed) continue;
                      byAppt.putIfAbsent(r.appointmentId, () => _Visit(r.appointmentId))
                          .reports
                          .add(r);
                    }
                    for (final Appointment ap in appts) {
                      byAppt[ap.id]?.appointment = ap;
                    }
                    final List<_Visit> all = byAppt.values.toList()
                      ..sort((a, b) {
                        final int d = b.date.compareTo(a.date);
                        return d != 0 ? d : b.latest.compareTo(a.latest);
                      });

                    final String? dayKey = _onDate == null ? null : dateKey(_onDate!);
                    final List<_Visit> visits = all.where((_Visit v) {
                      if (_onlyBookmarked && !bookmarks.contains(v.appointmentId)) return false;
                      if (dayKey != null && v.date != dayKey) return false;
                      if (_query.isNotEmpty && !v.searchText.contains(_query)) return false;
                      return true;
                    }).toList();

                    Widget body;
                    if (waiting) {
                      body = const Center(
                          child: CircularProgressIndicator(color: AppColors.red));
                    } else if (all.isEmpty) {
                      body = const _Msg(
                        'Nothing here yet.\nPrescriptions, consultation transcripts '
                        'and reports will appear here after your visits.',
                      );
                    } else if (visits.isEmpty) {
                      body = _Msg(_onlyBookmarked && bookmarks.isEmpty
                          ? 'No bookmarks yet.\nTap the bookmark on a visit to save it here.'
                          : 'No visits match your search.');
                    } else {
                      body = ListView.separated(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
                        itemCount: visits.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (_, int i) {
                          final _Visit v = visits[i];
                          final bool marked = bookmarks.contains(v.appointmentId);
                          return _VisitCard(
                            visit: v,
                            bookmarked: marked,
                            onBookmark: () => _toggleBookmark(v.appointmentId, marked),
                            recheckBooked: v.prescription != null &&
                                RecheckService.isBooked(v.prescription!, appts),
                            recheckCancelled: v.prescription != null &&
                                RecheckService.isCancelled(v.prescription!, appts),
                          );
                        },
                      );
                    }

                    return Column(
                      children: [
                        _toolbar(bookmarks.length),
                        Expanded(child: body),
                      ],
                    );
                    },
                   );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Round icon button used next to the search box.
class _RoundIcon extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final bool active;
  final int badge;
  final VoidCallback onTap;

  const _RoundIcon({
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? AppColors.red : AppColors.white,
        shape: CircleBorder(
          side: BorderSide(color: active ? AppColors.red : AppColors.line),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, color: active ? AppColors.onRed : AppColors.ink),
                if (badge > 0 && !active)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppColors.red,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$badge',
                        style: const TextStyle(
                          color: AppColors.onRed,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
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

/// Main container for one appointment.
class _VisitCard extends StatelessWidget {
  final _Visit visit;
  final bool bookmarked;
  final VoidCallback onBookmark;
  final bool recheckBooked;
  final bool recheckCancelled;

  const _VisitCard({
    required this.visit,
    required this.bookmarked,
    required this.onBookmark,
    required this.recheckBooked,
    required this.recheckCancelled,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final String sub = [
      if (visit.speciality.isNotEmpty) visit.speciality,
      if (visit.date.isNotEmpty) prettyDate(visit.date),
    ].join(' · ');
    final DateTime? recheckAt = visit.prescription?.followUpAt;

    final Widget transcriptPart = visit.transcript != null
        ? _TranscriptSection(tr: visit.transcript!)
        : const _MissingSection(
            icon: Icons.mic_none_rounded,
            text: 'No consultation recorded for this visit.',
          );

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: doctor, appointment number, bookmark
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 0, 12),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.creamDeep,
                  child: Icon(Icons.medical_services_outlined,
                      color: AppColors.red, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        withDr(visit.doctorName),
                        style: t.titleSmall?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (sub.isNotEmpty)
                        Text(sub,
                            style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
                      Text(
                        'APPT ${visit.shortId}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.inkMuted,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark this visit',
                  onPressed: onBookmark,
                  icon: Icon(
                    bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    color: bookmarked ? AppColors.red : AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          // Section 1: transcript, with the re-checkup countdown beside it
          if (recheckAt != null)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: transcriptPart),
                  const SizedBox(width: 8),
                  _RecheckBox(
                    at: recheckAt,
                    booked: recheckBooked,
                    cancelled: recheckCancelled,
                  ),
                ],
              ),
            )
          else
            transcriptPart,
          const SizedBox(height: 10),
          // Section 2: prescription
          if (visit.prescription != null)
            _PrescriptionSection(p: visit.prescription!)
          else
            const _MissingSection(
              icon: Icons.description_outlined,
              text: 'Prescription (Rx) not written yet.',
            ),
          // Section 3: reviewed reports with the doctor's notes (view only)
          if (visit.reports.isNotEmpty) ...[
            const SizedBox(height: 10),
            VisitReportsSection(reports: visit.reports),
          ],
        ],
      ),
    );
  }
}

/// Live countdown to the re-checkup the doctor set.
class _RecheckBox extends StatefulWidget {
  final DateTime at;
  final bool booked;
  final bool cancelled;

  const _RecheckBox({required this.at, required this.booked, this.cancelled = false});

  @override
  State<_RecheckBox> createState() => _RecheckBoxState();
}

class _RecheckBoxState extends State<_RecheckBox> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final bool past = widget.at.isBefore(now);
    final bool soon = !past &&
        !widget.cancelled &&
        widget.at.difference(now) <= const Duration(days: 1);
    final String left = countdownLabel(widget.at, now: now);
    final String when =
        '${widget.at.day}/${widget.at.month} · ${prettyTime('${widget.at.hour}:${widget.at.minute}')}';

    final bool cancelled = widget.cancelled;
    final Color bg = (past || cancelled)
        ? AppColors.white
        : (soon ? AppColors.red : AppColors.creamDeep);
    final Color fg = soon ? AppColors.onRed : AppColors.ink;
    final Color muted = soon ? const Color(0xE6FFFFFF) : AppColors.inkMuted;

    String top;
    String big;
    if (cancelled) {
      top = 'Follow-up';
      big = 'Cancelled';
    } else if (past) {
      top = 'Follow-up';
      big = 'Done';
    } else if (soon && widget.booked) {
      top = 'Booked ✓';
      big = left;
    } else {
      top = 'Follow-up in';
      big = left;
    }

    return Container(
      width: 96,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: soon ? AppColors.red : AppColors.line),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(top,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10.5, color: muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              big,
              style: TextStyle(fontSize: 18, color: fg, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 2),
          Text(when,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: muted)),
        ],
      ),
    );
  }
}

/// Padded inner container shared by both sections.
class _Section extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final Color labelColor;
  final String line1;
  final String? line2;
  final VoidCallback onTap;

  const _Section({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.labelColor,
    required this.line1,
    this.line2,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: AppColors.creamDeep,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Chip(label: label, color: labelColor),
                    const SizedBox(height: 4),
                    Text(
                      line1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(
                          color: AppColors.ink, fontWeight: FontWeight.w600),
                    ),
                    if (line2 != null && line2!.isNotEmpty)
                      Text(
                        line2!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            t.bodySmall?.copyWith(color: AppColors.inkMuted),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _TranscriptSection extends StatelessWidget {
  final Transcript tr;

  const _TranscriptSection({required this.tr});

  @override
  Widget build(BuildContext context) {
    final String preview = tr.text.trim().replaceAll('\n', ' ');
    return _Section(
      icon: Icons.record_voice_over_rounded,
      iconColor: AppColors.navIcon,
      label: 'Transcript',
      labelColor: AppColors.navIcon,
      line1: preview.isEmpty ? '(empty transcript)' : preview,
      line2: 'Tap to read the full conversation',
      onTap: () => Navigator.of(context).push(AppRoute<void>(
        builder: (_) => TranscriptViewPage(transcript: tr),
      )),
    );
  }
}

class _PrescriptionSection extends StatelessWidget {
  final Prescription p;

  const _PrescriptionSection({required this.p});

  @override
  Widget build(BuildContext context) {
    final int n = p.items.length;
    return _Section(
      icon: Icons.description_rounded,
      iconColor: AppColors.red,
      label: 'Prescription',
      labelColor: AppColors.red,
      line1: '$n ${n == 1 ? 'medicine' : 'medicines'}',
      line2: p.diagnosis,
      onTap: () => Navigator.of(context).push(AppRoute<void>(
        builder: (_) => PrescriptionDetailPage(prescription: p),
      )),
    );
  }
}

class _MissingSection extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MissingSection({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.inkMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;

  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3)),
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
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.inkMuted)),
      ),
    );
  }
}
