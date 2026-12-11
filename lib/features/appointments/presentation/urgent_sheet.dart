import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';

/// Warning signs a patient can report. "Severe" ones mean: call an
/// ambulance now — a clinic queue is not the right place.
class UrgentSign {
  final String label;
  final bool severe;

  const UrgentSign(this.label, {this.severe = false});
}

const List<UrgentSign> kUrgentSigns = <UrgentSign>[
  UrgentSign('Chest pain or pressure', severe: true),
  UrgentSign('Severe difficulty breathing', severe: true),
  UrgentSign('Fainting, unconscious or very drowsy', severe: true),
  UrgentSign('Stroke signs: face drooping, arm weakness, slurred speech', severe: true),
  UrgentSign("Heavy bleeding that won't stop", severe: true),
  UrgentSign('Fits / seizure', severe: true),
  UrgentSign('Swelling of face or throat (severe allergy)', severe: true),
  UrgentSign('Poisoning or overdose', severe: true),
  UrgentSign('Pregnant with bleeding or severe stomach pain', severe: true),
  UrgentSign('Baby under 3 months with fever'),
  UrgentSign('High fever (above 103°F / 39.5°C) not coming down'),
  UrgentSign('Severe pain (8–10 out of 10)'),
  UrgentSign('Vomiting or loose motions with very little urine or dizziness'),
  UrgentSign('Injury: possible broken bone or deep cut'),
];

/// Opens the "Report urgent symptoms" sheet for [a].
Future<void> showUrgentSheet(BuildContext context, Appointment a) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _UrgentSheet(appointment: a),
  );
}

class _UrgentSheet extends StatefulWidget {
  final Appointment appointment;

  const _UrgentSheet({required this.appointment});

  @override
  State<_UrgentSheet> createState() => _UrgentSheetState();
}

class _UrgentSheetState extends State<_UrgentSheet> {
  final Set<String> _picked = <String>{};
  bool _confirmed = false;
  bool _sending = false;

  bool get _severe => kUrgentSigns
      .any((UrgentSign s) => s.severe && _picked.contains(s.label));

  Future<void> _call(String number) async {
    try {
      await launchUrl(Uri.parse('tel:$number'));
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (call $number): $e');
    }
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await AppointmentRepository.instance
          .flagUrgent(widget.appointment, _picked.toList());
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Sent. The doctor will review your symptoms and decide.'),
      ));
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (urgent flag): $e');
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not send. Check your internet and try again.'),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      builder: (BuildContext context, ScrollController sc) => ListView(
        controller: sc,
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        children: [
          Text(
            'Report urgent symptoms',
            style: t.titleLarge?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Tick only what is happening now. The doctor sees this and decides '
            'whether you are seen earlier. It does not move you up by itself.',
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted, height: 1.4),
          ),
          const SizedBox(height: 12),
          for (final UrgentSign s in kUrgentSigns)
            CheckboxListTile(
              value: _picked.contains(s.label),
              onChanged: (bool? v) => setState(() {
                if (v == true) {
                  _picked.add(s.label);
                } else {
                  _picked.remove(s.label);
                }
              }),
              title: Text(s.label, style: t.bodyMedium?.copyWith(color: AppColors.ink)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              activeColor: s.severe ? AppColors.danger : AppColors.red,
            ),
          if (_severe) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.danger,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This may be a medical emergency.',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Call an ambulance now. Don't wait in the clinic queue.",
                    style: TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _call('108'),
                          icon: const Icon(Icons.local_hospital_rounded),
                          label: const Text('Call 108'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.danger,
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _call('112'),
                          icon: const Icon(Icons.phone_in_talk_rounded),
                          label: const Text('Call 112'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.danger,
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.creamDeep,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Please use this only for real warning signs. False urgent reports '
              'delay patients who really need help. The doctor checks every report, '
              'and other waiting patients are told when an urgent case is seen first.',
              style: t.bodySmall?.copyWith(color: AppColors.ink, height: 1.4),
            ),
          ),
          CheckboxListTile(
            value: _confirmed,
            onChanged: (bool? v) => setState(() => _confirmed = v ?? false),
            title: Text(
              'I confirm these symptoms are real and happening now.',
              style: t.bodySmall?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            activeColor: AppColors.red,
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: (_picked.isEmpty || !_confirmed || _sending) ? null : _send,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.danger.withValues(alpha: 0.35),
                disabledForegroundColor: Colors.white,
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(52),
                textStyle: const TextStyle(fontWeight: FontWeight.w600),
              ),
              child: Text(_sending
                  ? 'Sending…'
                  : (_severe ? 'Also notify the doctor' : 'Send to the doctor')),
            ),
          ),
        ],
      ),
    );
  }
}
