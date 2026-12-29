import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/name_utils.dart';
import '../../../shared/widgets/app_card.dart';
import '../../appointments/data/appointment.dart';
import '../../auth/data/auth_service.dart';
import '../data/medical_report.dart';
import '../data/report_images.dart';
import '../data/report_repository.dart';

/// Doctor adds a report to a patient's visit (full screen).
class AddReportPage extends StatelessWidget {
  final Appointment appointment;
  final bool byDoctor;

  const AddReportPage({super.key, required this.appointment, required this.byDoctor});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: const Text('Add report'),
      ),
      body: SafeArea(
        child: ReportUploadForm(
          appointment: appointment,
          byDoctor: byDoctor,
          onSaved: () => Navigator.of(context).pop(true),
        ),
      ),
    );
  }
}

/// Upload a document (photos or a PDF, up to 5 pages).
///
/// * Doctor with an [appointment]: added to that patient's visit.
/// * Patient with an [appointment]: shared with that doctor (and kept in
///   the patient's saved documents).
/// * Patient without an appointment: kept in their saved documents only.
class ReportUploadForm extends StatefulWidget {
  final Appointment? appointment;
  final bool byDoctor;
  final VoidCallback onSaved;

  const ReportUploadForm({
    super.key,
    required this.appointment,
    required this.byDoctor,
    required this.onSaved,
  });

  @override
  State<ReportUploadForm> createState() => _ReportUploadFormState();
}

class _ReportUploadFormState extends State<ReportUploadForm> {
  final List<Uint8List> _pages = <Uint8List>[];
  final TextEditingController _title = TextEditingController();
  String _type = ReportType.lab;
  DateTime _date = DateTime.now();
  bool _working = false; // compressing pages
  bool _saving = false;

  int get _room => ReportImages.maxPages - _pages.length;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _say(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _addPhotos(ImageSource source) async {
    if (_room <= 0) {
      _say('A report can have up to ${ReportImages.maxPages} pages.');
      return;
    }
    final ImagePicker picker = ImagePicker();
    try {
      final List<XFile> files;
      if (source == ImageSource.camera) {
        final XFile? f = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 2000,
          imageQuality: 85,
        );
        files = f == null ? <XFile>[] : <XFile>[f];
      } else {
        files = await picker.pickMultiImage(maxWidth: 2000, imageQuality: 85);
      }
      if (files.isEmpty) return;
      setState(() => _working = true);
      int skipped = 0;
      for (final XFile f in files) {
        if (_pages.length >= ReportImages.maxPages) {
          skipped++;
          continue;
        }
        final Uint8List page = await ReportImages.compressPhoto(await f.readAsBytes());
        if (!mounted) return;
        setState(() => _pages.add(page));
      }
      if (skipped > 0) _say('Only the first ${ReportImages.maxPages} pages were added.');
    } catch (e) {
      _say(e is FormatException ? e.message : 'Could not add the photo. $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _addPdf() async {
    if (_room <= 0) {
      _say('A report can have up to ${ReportImages.maxPages} pages.');
      return;
    }
    try {
      final List<PlatformFile> picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['pdf'],
      );
      if (picked.isEmpty) return;
      setState(() => _working = true);
      final PlatformFile file = picked.first;
      final List<Uint8List> pages = await ReportImages.pdfPages(await file.readAsBytes());
      if (!mounted) return;
      if (pages.isEmpty) {
      _say('Could not read that PDF.');
      return;
    }
      final int fit = pages.length > _room ? _room : pages.length;
      setState(() => _pages.addAll(pages.take(fit)));
      if (_title.text.trim().isEmpty) {
        _title.text = file.name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
      }
      if (pages.length > fit) {
        _say('Only the first ${ReportImages.maxPages} pages were added.');
      }
    } catch (e) {
      _say(e is FormatException ? e.message : 'Could not open the PDF. $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      helpText: 'Date on the report',
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    final user = AuthService.instance.currentUser;
    final String? uid = user?.uid;
    if (uid == null) return;
    if (_pages.isEmpty) {
      _say('Add a photo or a PDF first.');
      return;
    }
    final String title =
        _title.text.trim().isEmpty ? ReportType.label(_type) : _title.text.trim();
    setState(() => _saving = true);
    try {
      final Appointment? a = widget.appointment;
      await ReportRepository.instance.add(
        appointment: a,
        patientUid: uid,
        patientName: (user?.displayName ?? '').trim(),
        pages: _pages,
        title: title,
        type: _type,
        reportDate: dateKey(_date),
        uploaderUid: uid,
        byDoctor: widget.byDoctor,
      );
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      setState(() {
        _saving = false;
        _pages.clear();
        _title.clear();
      });
      widget.onSaved();
      messenger.showSnackBar(SnackBar(
        content: Text(a == null
            ? 'Saved to your documents.'
            : widget.byDoctor
                ? 'Report added to ${a.patientName}\'s record.'
                : 'Shared with ${withDr(a.doctorName)}. Also kept in your saved documents.'),
      ));
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      _say(AuthService.friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment? a = widget.appointment;
    final bool busy = _working || _saving;

    return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              a == null
                  ? 'Keep your reports, X-rays and scans in one place. '
                      'You can share any saved document with a doctor later.'
                  : widget.byDoctor
                      ? 'For ${a.patientName} · ${prettyDate(a.date)}'
                      : 'Will be shared with ${withDr(a.doctorName)} · ${prettyDate(a.date)}',
              style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: 16),

            // Pages
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pages (${_pages.length}/${ReportImages.maxPages})',
                      style: t.titleSmall?.copyWith(
                          color: AppColors.ink, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  if (_pages.isEmpty && !_working)
                    Text(
                      'Take a clear photo of each page in good light, or pick a PDF '
                      'from your phone.',
                      style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  if (_pages.isNotEmpty || _working)
                    SizedBox(
                      height: 128,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _pages.length + (_working ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, int i) {
                          if (i >= _pages.length) {
                            return Container(
                              width: 96,
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.line),
                              ),
                              child: const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: AppColors.red),
                                ),
                              ),
                            );
                          }
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(_pages[i],
                                    width: 96, height: 128, fit: BoxFit.cover),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: InkWell(
                                  onTap: busy ? null : () => setState(() => _pages.removeAt(i)),
                                  child: const CircleAvatar(
                                    radius: 13,
                                    backgroundColor: Color(0xCC2A1F1D),
                                    child: Icon(Icons.close_rounded,
                                        size: 16, color: AppColors.white),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 6,
                                bottom: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xCC2A1F1D),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text('${i + 1}',
                                      style: const TextStyle(
                                          color: AppColors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SourceButton(
                        icon: Icons.photo_camera_outlined,
                        label: 'Camera',
                        onTap: busy || _room <= 0 ? null : () => _addPhotos(ImageSource.camera),
                      ),
                      _SourceButton(
                        icon: Icons.photo_library_outlined,
                        label: 'Gallery',
                        onTap: busy || _room <= 0 ? null : () => _addPhotos(ImageSource.gallery),
                      ),
                      _SourceButton(
                        icon: Icons.picture_as_pdf_outlined,
                        label: 'PDF',
                        onTap: busy || _room <= 0 ? null : _addPdf,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Type
            Text('Type of report',
                style: t.titleSmall?.copyWith(
                    color: AppColors.ink, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final String ty in ReportType.all)
                  ChoiceChip(
                    avatar: Icon(ReportType.icon(ty),
                        size: 16,
                        color: _type == ty ? AppColors.onRed : AppColors.ink),
                    label: Text(ReportType.label(ty)),
                    selected: _type == ty,
                    showCheckmark: false,
                    selectedColor: AppColors.red,
                    backgroundColor: AppColors.surface,
                    side: BorderSide(color: _type == ty ? AppColors.red : AppColors.line),
                    labelStyle: TextStyle(
                      color: _type == ty ? AppColors.onRed : AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: busy ? null : (_) => setState(() => _type = ty),
                  ),
              ],
            ),
            const SizedBox(height: 18),

            // Title
            TextField(
              controller: _title,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Name (optional)',
                hintText: 'e.g. CBC, Chest X-ray, Thyroid profile',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            const SizedBox(height: 12),

            // Date
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.line),
              ),
              tileColor: AppColors.surface,
              leading: const Icon(Icons.event_outlined, color: AppColors.red),
              title: const Text('Date on the report'),
              subtitle: Text(prettyDate(dateKey(_date))),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: busy ? null : _pickDate,
            ),
            const SizedBox(height: 24),

            FilledButton.icon(
              onPressed: busy || _pages.isEmpty ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.onRed),
                    )
                  : const Icon(Icons.upload_rounded),
              label: Text(a == null
                  ? 'Save document'
                  : widget.byDoctor
                      ? 'Save report'
                      : 'Share with ${withDr(a.doctorName)}'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.red,
                foregroundColor: AppColors.onRed,
                disabledBackgroundColor: AppColors.redDisabled,
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              a == null
                  ? 'Only you can see your saved documents until you share one.'
                  : widget.byDoctor
                      ? 'The patient will see this report in their Care Plan.'
                      : 'Your doctor will review it and may add a note. It also '
                          'appears in your Care Plan with this visit and in your '
                          'saved documents.',
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
    );
  }
}

class _SourceButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _SourceButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.red,
        backgroundColor: AppColors.white,
        side: const BorderSide(color: AppColors.line),
        shape: const StadiumBorder(),
      ),
    );
  }
}
