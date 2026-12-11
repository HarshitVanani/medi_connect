import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/name_utils.dart';
import '../../appointments/data/appointment.dart';
import '../../appointments/data/appointment_repository.dart';
import '../../auth/data/auth_service.dart';
import '../data/medical_report.dart';
import '../data/report_repository.dart';
import 'add_report_page.dart';
import 'report_widgets.dart';

/// Patient's Documents: "Upload document" and "Saved documents".
///
/// Opened from My Health → Documents, or with [shareTo] from an appointment
/// ("Share a report with the doctor"): then a new upload, or any saved
/// document, is shared with that appointment's doctor.
class PatientDocumentsPage extends StatefulWidget {
  final Appointment? shareTo;
  final int initialTab;

  const PatientDocumentsPage({super.key, this.shareTo, this.initialTab = 0});

  @override
  State<PatientDocumentsPage> createState() => _PatientDocumentsPageState();
}

class _PatientDocumentsPageState extends State<PatientDocumentsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 2, vsync: this, initialIndex: widget.initialTab);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Appointment? a = widget.shareTo;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: Text(a == null ? 'Documents' : 'Share with ${withDr(a.doctorName)}'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.line),
              ),
              child: TabBar(
                controller: _tabs,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: AppColors.red,
                  borderRadius: BorderRadius.circular(999),
                ),
                labelColor: AppColors.onRed,
                unselectedLabelColor: AppColors.ink,
                labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                splashBorderRadius: BorderRadius.circular(999),
                tabs: const [
                  Tab(text: 'Upload document'),
                  Tab(text: 'Saved documents'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: TabBarView(
          controller: _tabs,
          children: [
            _KeepAlive(
              child: ReportUploadForm(
                appointment: a,
                byDoctor: false,
                onSaved: () {
                  if (a != null) {
                    Navigator.of(context).pop(true);
                  } else {
                    _tabs.animateTo(1);
                  }
                },
              ),
            ),
            _KeepAlive(child: _SavedDocuments(shareTo: a)),
          ],
        ),
      ),
    );
  }
}

/// One document as the patient sees it: the first upload plus every copy
/// shared with a doctor.
class _DocGroup {
  final MedicalReport main;
  final List<MedicalReport> shares;

  _DocGroup(this.main, this.shares);

  DateTime get added => main.createdAt ?? DateTime.now();

  String get searchText => <String>[
        main.title,
        ReportType.label(main.type),
        main.reportDate,
        prettyDate(main.reportDate),
        ...shares.map((MedicalReport s) => '${s.doctorName} ${s.doctorNote}'),
      ].join(' ').toLowerCase();
}

class _SavedDocuments extends StatefulWidget {
  final Appointment? shareTo;

  const _SavedDocuments({required this.shareTo});

  @override
  State<_SavedDocuments> createState() => _SavedDocumentsState();
}

class _SavedDocumentsState extends State<_SavedDocuments> {
  final String _uid = AuthService.instance.currentUser?.uid ?? '';
  late final Stream<List<MedicalReport>> _reports =
      ReportRepository.instance.watchForPatient(_uid);
  late final Stream<List<Appointment>> _appts =
      AppointmentRepository.instance.watchForPatient(_uid);
  final TextEditingController _search = TextEditingController();
  String _query = '';
  final Set<String> _sharing = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<_DocGroup> _group(List<MedicalReport> all) {
    final Map<String, List<MedicalReport>> by = <String, List<MedicalReport>>{};
    for (final MedicalReport r in all) {
      if (r.uploadedBy != 'patient') continue; // doctor's uploads live in Care Plan
      by.putIfAbsent(r.group, () => <MedicalReport>[]).add(r);
    }
    final List<_DocGroup> out = <_DocGroup>[];
    by.forEach((String id, List<MedicalReport> list) {
      final MedicalReport main = list.firstWhere(
        (MedicalReport r) => r.id == id,
        orElse: () => list.last, // oldest copy if the first was deleted
      );
      out.add(_DocGroup(main, list.where((MedicalReport r) => !r.isPrivate).toList()));
    });
    out.sort((_DocGroup a, _DocGroup b) => b.added.compareTo(a.added));
    return out;
  }

  Future<void> _share(_DocGroup g, Appointment to) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Share this document?'),
        content: Text(
          '"${g.main.title}" will be shared with ${withDr(to.doctorName)} for your '
          'appointment on ${prettyDate(to.date)}. The doctor can review it and add a note.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Share'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sharing.add(g.main.group));
    try {
      await ReportRepository.instance.shareSaved(g.main, to);
      messenger.showSnackBar(
        SnackBar(content: Text('Shared with ${withDr(to.doctorName)}.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(AuthService.friendlyError(e))));
    } finally {
      if (mounted) setState(() => _sharing.remove(g.main.group));
    }
  }

  /// Without a fixed appointment: ask which upcoming appointment to share with.
  Future<void> _pickAndShare(_DocGroup g, List<Appointment> appts) async {
    final List<Appointment> open = appts.where((Appointment a) => a.isActive).toList()
      ..sort((Appointment a, Appointment b) => a.date.compareTo(b.date));
    if (open.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Book an appointment first, then share this document with that doctor.'),
      ));
      return;
    }
    final Appointment? to = await showModalBottomSheet<Appointment>(
      context: context,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Share with which appointment?',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            for (final Appointment a in open)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.creamDeep,
                  child: Icon(Icons.medical_services_outlined, color: AppColors.red),
                ),
                title: Text(withDr(a.doctorName)),
                subtitle: Text(
                  '${prettyDate(a.date)}'
                  '${a.doctorSpeciality.isEmpty ? '' : ' · ${a.doctorSpeciality}'}',
                ),
                trailing: g.shares.any((MedicalReport s) => s.appointmentId == a.id)
                    ? const Text('Shared ✓',
                        style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w600))
                    : const Icon(Icons.chevron_right_rounded),
                enabled: !g.shares.any((MedicalReport s) => s.appointmentId == a.id),
                onTap: () => Navigator.pop(ctx, a),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (to != null && mounted) await _share(g, to);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Appointment>>(
      stream: _appts,
      builder: (BuildContext context, AsyncSnapshot<List<Appointment>> apptSnap) {
        final List<Appointment> appts = apptSnap.data ?? <Appointment>[];
        return StreamBuilder<List<MedicalReport>>(
          stream: _reports,
          builder: (BuildContext context, AsyncSnapshot<List<MedicalReport>> snap) {
            if (snap.hasError) {
              debugPrint('MEDICONNECT ERROR (saved documents): ${snap.error}');
              return const _Msg('Could not load your documents. Check your internet.');
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator(color: AppColors.red));
            }
            final List<_DocGroup> all = _group(snap.data!);
            final List<_DocGroup> shown = _query.isEmpty
                ? all
                : all.where((_DocGroup g) => g.searchText.contains(_query)).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: TextField(
                    controller: _search,
                    onChanged: (String v) => setState(() => _query = v.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search documents…',
                      prefixIcon: const Icon(Icons.search_rounded),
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
                Expanded(
                  child: shown.isEmpty
                      ? _Msg(all.isEmpty
                          ? 'No saved documents yet.\nEverything you upload is kept here, '
                              'so you can share it with any doctor later.'
                          : 'No documents match your search.')
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                          itemCount: shown.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, int i) {
                            final _DocGroup g = shown[i];
                            return _SavedDocCard(
                              group: g,
                              shareTo: widget.shareTo,
                              busy: _sharing.contains(g.main.group),
                              onShare: widget.shareTo != null
                                  ? () => _share(g, widget.shareTo!)
                                  : () => _pickAndShare(g, appts),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _SavedDocCard extends StatelessWidget {
  final _DocGroup group;
  final Appointment? shareTo;
  final bool busy;
  final VoidCallback onShare;

  const _SavedDocCard({
    required this.group,
    required this.shareTo,
    required this.busy,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final MedicalReport r = group.main;
    final List<String> doctors = <String>{
      for (final MedicalReport s in group.shares) withDr(s.doctorName),
    }.toList();
    final bool alreadyHere = shareTo != null &&
        group.shares.any((MedicalReport s) => s.appointmentId == shareTo!.id);

    Widget action;
    if (busy) {
      action = const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.red),
      );
    } else if (alreadyHere) {
      action = const Text(
        'Shared ✓',
        style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700),
      );
    } else {
      action = FilledButton.icon(
        onPressed: onShare,
        icon: const Icon(Icons.send_rounded, size: 16),
        label: const Text('Share'),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.red,
          foregroundColor: AppColors.onRed,
          shape: const StadiumBorder(),
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      );
    }

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => openReport(context, r, asDoctor: false, shares: group.shares),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              ReportThumb(report: r),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleSmall?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${ReportType.label(r.type)} · ${prettyDate(r.reportDate)} · '
                      '${r.pageCount} ${r.pageCount == 1 ? 'page' : 'pages'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      doctors.isEmpty ? 'Not shared yet' : 'Shared with ${doctors.join(', ')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: doctors.isEmpty ? AppColors.inkMuted : AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              action,
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps a tab's state (picked pages, search text) when switching tabs.
class _KeepAlive extends StatefulWidget {
  final Widget child;

  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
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
