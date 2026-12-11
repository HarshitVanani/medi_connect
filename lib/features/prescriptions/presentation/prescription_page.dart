import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_background.dart';
import '../../../shared/widgets/dictate_button.dart';
import '../../appointments/data/appointment.dart';
import '../../auth/data/auth_service.dart';
import '../../doctors/data/doctor.dart';
import '../../doctors/data/doctor_repository.dart';
import '../data/prescription.dart';
import '../data/prescription_draft.dart';
import '../../../core/data/medicine_rules.dart';
import '../data/prescription_repository.dart';
import '../data/rx_issue.dart';
import '../pdf/prescription_pdf.dart';
import 'medicine_composer.dart';

/// The doctor's notepad: diagnosis, medicines (with auto-suggest), advice and
/// a follow-up date. Saved prescriptions appear in the patient's Documents.
class PrescriptionPage extends StatefulWidget {
  final Appointment appointment;

  const PrescriptionPage({super.key, required this.appointment});

  @override
  State<PrescriptionPage> createState() => _PrescriptionPageState();
}

class _PrescriptionPageState extends State<PrescriptionPage> {
  final TextEditingController _diagnosis = TextEditingController();
  final TextEditingController _advice = TextEditingController();
  final List<PrescriptionItem> _items = <PrescriptionItem>[];
  String _followUp = ''; // yyyy-MM-dd or empty
  String _followUpTime = ''; // HH:mm or empty
  Doctor? _doctor; // for clinic hours
  int _validDays = 30; // prescription valid for
  Map<String, int> _usage = <String, int>{};
  bool _loading = true;
  bool _saving = false;
  bool _saved = false; // saved to Firestore this visit -> no draft needed
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    // Keep what was typed, so "Finish consultation" can save and send it
    // even if the doctor pressed back without saving.
    final String id = widget.appointment.id;
    if (_saved) {
      PrescriptionDrafts.remove(id);
    } else if (!_loading) {
      PrescriptionDrafts.put(
        id,
        PrescriptionDraft(
          diagnosis: _diagnosis.text.trim(),
          advice: _advice.text.trim(),
          followUp: _followUp,
          followUpTime: _followUpTime,
          validDays: _validDays,
          items: List<PrescriptionItem>.from(_items),
        ),
      );
    }
    _diagnosis.dispose();
    _advice.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    Prescription? existing;
    Map<String, int> usage = <String, int>{};
    try {
      existing = await PrescriptionRepository.instance.get(widget.appointment.id);
    } catch (_) {}
    try {
      _doctor = await DoctorRepository.instance
          .watchOne(widget.appointment.doctorUid)
          .first
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
    try {
      usage = await PrescriptionRepository.instance.usageCounts(
        widget.appointment.doctorUid,
      );
    } catch (_) {}
    if (!mounted) return;
    final PrescriptionDraft? draft =
        PrescriptionDrafts.get(widget.appointment.id);
    setState(() {
      if (draft != null) {
        // Unsaved work from earlier is newer than anything saved.
        _diagnosis.text = draft.diagnosis;
        _advice.text = draft.advice;
        _followUp = draft.followUp;
        _followUpTime = draft.followUpTime;
        _validDays = draft.validDays;
        _items.addAll(draft.items);
      } else if (existing != null) {
        _diagnosis.text = existing.diagnosis;
        _advice.text = existing.advice;
        _followUp = existing.followUpDate;
        _followUpTime = existing.followUpTime;
        _items.addAll(existing.items);
      }
      _usage = usage;
      _loading = false;
    });
  }

  Future<void> _pickFollowUp() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;

    // Then the time, within clinic hours (the patient's token for a
    // re-checkup is placed by this time).
    final Doctor? doc = _doctor;
    final List<String> open = (doc?.openTime ?? '').split(':');
    final TimeOfDay start = open.length == 2
        ? TimeOfDay(hour: int.tryParse(open[0]) ?? 10, minute: int.tryParse(open[1]) ?? 0)
        : const TimeOfDay(hour: 10, minute: 0);
    final String hoursText = doc != null && doc.hasHours
        ? 'Clinic hours: ${prettyTime(doc.openTime)} – ${prettyTime(doc.closeTime)}'
        : 'Tip: add clinic hours in your profile';
    String? hhmm;
    while (hhmm == null) {
      final TimeOfDay? time = await showTimePicker(
        context: context,
        initialTime: start,
        helpText: 'Follow-up time · $hoursText',
      );
      if (!mounted || time == null) return;
      final String v =
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
      if (doc != null && !doc.isOpenAt(v)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${prettyTime(v)} is outside clinic hours '
              '(${prettyTime(doc.openTime)} – ${prettyTime(doc.closeTime)}). Pick another time.'),
        ));
        continue;
      }
      hhmm = v;
    }
    final String chosenTime = hhmm;

    // Warn if another patient already has a re-checkup in this slot.
    try {
      final List<Prescription> taken =
          await PrescriptionRepository.instance.recheckSlotTaken(
        doctorUid: widget.appointment.doctorUid,
        date: dateKey(picked),
        time: chosenTime,
        exceptAppointmentId: widget.appointment.id,
      );
      if (taken.isNotEmpty && mounted) {
        final bool? useIt = await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) => AlertDialog(
            title: const Text('Slot already used'),
            content: Text(
              '${taken.map((Prescription p) => p.patientName).join(', ')} already '
              'has a re-checkup on ${prettyDate(dateKey(picked))} at ${prettyTime(chosenTime)}. '
              'Both will be seen in that slot, in the order you set them. Use this time anyway?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Pick another time'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                child: const Text('Use anyway'),
              ),
            ],
          ),
        );
        if (useIt != true) return;
      }
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (slot check): $e');
    }
    if (!mounted) return;
    setState(() {
      _followUp = dateKey(picked);
      _followUpTime = chosenTime;
    });
  }

  /// Saves the prescription and sends the PDF to the patient's WhatsApp.
  /// (The text message is sent when the consultation is finished.)
  Future<void> _saveAndSend() async {
    if (_items.isEmpty) {
      setState(() => _error = 'Add at least one medicine.');
      return;
    }
    final Appointment a = widget.appointment;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final Prescription saved = Prescription(
          appointmentId: a.id,
          doctorUid: a.doctorUid,
          patientUid: a.patientUid,
          doctorName: a.doctorName,
          doctorSpeciality: a.doctorSpeciality,
          patientName: a.patientName,
          date: a.date,
          diagnosis: _diagnosis.text.trim(),
          advice: _advice.text.trim(),
          followUpDate: _followUp,
          followUpTime: _followUp.isEmpty ? '' : _followUpTime,
          items: List<PrescriptionItem>.from(_items),
        );
      // Issue it: registration no., patient details, validity, Rx code,
      // and the pharmacist's verification record.
      final Prescription issued =
          await RxIssue.complete(saved, a, validDays: _validDays);
      await RxIssue.save(issued);
      _saved = true;
      PrescriptionDrafts.remove(a.id);
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      String note;
      try {
        final SendResult r =
            await PrescriptionPdf.sendToPatient(issued, phone: a.contact);
        note = r.openedWhatsApp
            ? 'Saved. Tap Send in WhatsApp to deliver the PDF.'
            : r.note;
      } catch (e) {
        debugPrint('MEDICONNECT ERROR (pdf send): $e');
        note = 'Saved, but the PDF could not be sent. Open it from Recent to try again.';
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(note)));
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.red,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Appointment a = widget.appointment;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.red),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        'Write\nprescription.',
                        style: t.displaySmall?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w300,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${a.patientName} · ${a.issue}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
                      ),
                      _label('Diagnosis / notes'),
                      const DictationLanguageChips(),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _diagnosis,
                        maxLines: 3,
                        maxLength: 1000,
                        decoration: InputDecoration(
                          hintText: 'Findings, diagnosis, observations — or tap 🎤 and speak',
                          suffixIcon: DictateButton(controller: _diagnosis),
                        ),
                      ),
                      _label('Medicines (${_items.length})'),
                      ..._items.asMap().entries.map(
                            (MapEntry<int, PrescriptionItem> e) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ItemCard(
                                number: e.key + 1,
                                item: e.value,
                                onRemove: () =>
                                    setState(() => _items.removeAt(e.key)),
                              ),
                            ),
                          ),
                      MedicineComposer(
                        usage: _usage,
                        onAdd: (PrescriptionItem item) {
                          // Telemedicine rules: no Schedule X / narcotic /
                          // psychotropic medicines in a video consultation.
                          if (widget.appointment.isVideo &&
                              isTeleProhibited(item.name)) {
                            showDialog<void>(
                              context: context,
                              builder: (BuildContext ctx) => AlertDialog(
                                icon: const Icon(Icons.block_rounded, color: AppColors.danger),
                                title: const Text('Not allowed on video visits'),
                                content: Text(
                                  '${item.displayName} is a Schedule X / narcotic or psychotropic '
                                  'medicine. The Telemedicine Practice Guidelines do not allow it '
                                  'in a video consultation. Please see the patient in person.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('OK'),
                                  ),
                                ],
                              ),
                            );
                            return;
                          }
                          setState(() {
                            _items.add(item);
                            _error = null;
                          });
                        },
                      ),
                      _label('Advice'),
                      TextField(
                        controller: _advice,
                        maxLines: 3,
                        maxLength: 1000,
                        decoration: InputDecoration(
                          hintText: 'Diet, rest, precautions — or tap 🎤 and speak',
                          suffixIcon: DictateButton(controller: _advice),
                        ),
                      ),
                      _label('Prescription valid for'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final int d in const <int>[7, 15, 30, 90])
                            ChoiceChip(
                              label: Text('$d days'),
                              selected: _validDays == d,
                              onSelected: (_) => setState(() => _validDays = d),
                              selectedColor: AppColors.red,
                              labelStyle: TextStyle(
                                color: _validDays == d ? AppColors.onRed : AppColors.ink,
                                fontWeight: FontWeight.w600,
                              ),
                              showCheckmark: false,
                            ),
                        ],
                      ),
                      _label('Follow-up'),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickFollowUp,
                              icon: const Icon(Icons.event_rounded),
                              label: Text(
                                _followUp.isEmpty
                                    ? 'Set follow-up date & time (optional)'
                                    : 'Follow-up: ${prettyDate(_followUp)}, ${prettyTime(_followUpTime)}',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.ink,
                                side: const BorderSide(color: AppColors.line),
                                shape: const StadiumBorder(),
                                minimumSize: const Size.fromHeight(50),
                              ),
                            ),
                          ),
                          if (_followUp.isNotEmpty)
                            IconButton(
                              onPressed: () => setState(() {
                                _followUp = '';
                                _followUpTime = '';
                              }),
                              icon: const Icon(
                                Icons.close_rounded,
                                color: AppColors.inkMuted,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (_error != null) ...[
                        Text(
                          _error!,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                        const SizedBox(height: 12),
                      ],
                      SizedBox(
                        width: double.infinity,
                        child: PrimaryButton(
                          label: 'Save & send to patient on WhatsApp',
                          icon: Icons.send_rounded,
                          loading: _saving,
                          onPressed: _saveAndSend,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Optional. Or just go back and tap "Finish consultation": '
                        'it saves this prescription and sends it to the patient '
                        'on WhatsApp as a message.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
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

class _ItemCard extends StatelessWidget {
  final int number;
  final PrescriptionItem item;
  final VoidCallback onRemove;

  const _ItemCard({
    required this.number,
    required this.item,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Text(
            '$number.',
            style: t.titleMedium?.copyWith(
              color: AppColors.red,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.displayName,
                  style: t.titleSmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  item.directions,
                  style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
                if (item.notes.isNotEmpty)
                  Text(
                    item.notes,
                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
          ),
        ],
      ),
    );
  }
}
