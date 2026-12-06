import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/coral_button.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/hero_background.dart';
import '../../appointments/data/appointment.dart';
import '../../auth/data/auth_service.dart';
import '../data/prescription.dart';
import '../data/prescription_repository.dart';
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
  Map<String, int> _usage = <String, int>{};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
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
      usage = await PrescriptionRepository.instance.usageCounts(
        widget.appointment.doctorUid,
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      if (existing != null) {
        _diagnosis.text = existing.diagnosis;
        _advice.text = existing.advice;
        _followUp = existing.followUpDate;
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
    if (picked != null && mounted) {
      setState(() => _followUp = dateKey(picked));
    }
  }

  Future<void> _save() async {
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
      await PrescriptionRepository.instance.save(
        Prescription(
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
          items: List<PrescriptionItem>.from(_items),
        ),
      );
      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Prescription saved. The patient can see it in Documents.'),
        ),
      );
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
              color: AppColors.coral,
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
      body: HeroBackground(
        child: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.coral),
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
                          color: AppColors.cream,
                        ),
                      ),
                      Text(
                        'Write\nprescription.',
                        style: t.displaySmall?.copyWith(
                          color: AppColors.cream,
                          fontWeight: FontWeight.w300,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${a.patientName} · ${a.issue}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: AppColors.creamMuted),
                      ),
                      _label('Diagnosis / notes'),
                      TextField(
                        controller: _diagnosis,
                        maxLines: 3,
                        maxLength: 1000,
                        decoration: const InputDecoration(
                          hintText: 'Findings, diagnosis, observations',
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
                        onAdd: (PrescriptionItem item) => setState(() {
                          _items.add(item);
                          _error = null;
                        }),
                      ),
                      _label('Advice'),
                      TextField(
                        controller: _advice,
                        maxLines: 3,
                        maxLength: 1000,
                        decoration: const InputDecoration(
                          hintText: 'Diet, rest, precautions',
                        ),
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
                                    ? 'Set follow-up date (optional)'
                                    : 'Follow-up: ${prettyDate(_followUp)}',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.cream,
                                side: const BorderSide(color: AppColors.glassBorder),
                                shape: const StadiumBorder(),
                                minimumSize: const Size.fromHeight(50),
                              ),
                            ),
                          ),
                          if (_followUp.isNotEmpty)
                            IconButton(
                              onPressed: () => setState(() => _followUp = ''),
                              icon: const Icon(
                                Icons.close_rounded,
                                color: AppColors.creamMuted,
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
                        child: CoralButton(
                          label: 'Save prescription',
                          icon: Icons.check_rounded,
                          loading: _saving,
                          onPressed: _save,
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

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Text(
            '$number.',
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
                  item.displayName,
                  style: t.titleSmall?.copyWith(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  item.directions,
                  style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
                ),
                if (item.notes.isNotEmpty)
                  Text(
                    item.notes,
                    style: t.bodySmall?.copyWith(color: AppColors.creamMuted),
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
