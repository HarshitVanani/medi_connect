import 'package:flutter/material.dart';

import '../../core/data/concerns.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/primary_button.dart';
import '../home/concern_doctors_page.dart';
import 'health_ai_data.dart';
import '../../shared/widgets/responsive.dart';

/// Describe a problem -> suggested doctor type, exercises and self-care.
/// Never recommends medicines.
class HealthAiPage extends StatefulWidget {
  const HealthAiPage({super.key});

  @override
  State<HealthAiPage> createState() => _HealthAiPageState();
}

class _HealthAiPageState extends State<HealthAiPage> {
  final TextEditingController _controller = TextEditingController();
  HealthResult? _result;
  bool _searched = false;

  static const List<String> _examples = [
    'Knee pain when climbing stairs',
    'Lower back pain',
    'Cold and cough',
    'Toothache',
    'Headache',
    'Feeling anxious',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _analyse([String? preset]) {
    if (preset != null) _controller.text = preset;
    final String text = _controller.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _result = analyseSymptoms(text);
      _searched = true;
    });
  }

  Concern _concernFor(HealthTopic topic) =>
      kConcerns.firstWhere((Concern c) => c.label == topic.concernLabel, orElse: () => kConcerns.first);

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 130),
        children: [
          Text('Health AI',
              style: t.displaySmall?.copyWith(
                  color: AppColors.ink, fontWeight: FontWeight.w300, height: 1.1)),
          const SizedBox(height: 6),
          Text(
            'Tell me what is troubling you. I will suggest the right doctor and gentle exercises. I do not recommend medicines.',
            style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              hintText: 'e.g. my knee hurts when I climb stairs',
            ),
          ),
          const SizedBox(height: 4),
          PrimaryButton(label: 'Get suggestions', onPressed: _analyse),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final String e in _examples)
                ActionChip(
                  label: Text(e),
                  backgroundColor: AppColors.creamDeep,
                  side: BorderSide.none,
                  labelStyle: const TextStyle(color: AppColors.ink, fontSize: 12.5),
                  onPressed: () => _analyse(e),
                ),
            ],
          ),
          const SizedBox(height: 22),
          if (_searched) _buildResult(context),
          const SizedBox(height: 16),
          Text(
            'This is general guidance, not a diagnosis. If you feel very unwell, see a doctor.',
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildResult(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final HealthResult r = _result!;

    if (r.emergency) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 32),
            const SizedBox(height: 10),
            Text('This may be an emergency',
                style: t.titleMedium?.copyWith(
                    color: AppColors.danger, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              'Please call emergency services (112 in India) or go to the nearest hospital right now. Do not wait for an appointment.',
              style: t.bodyMedium?.copyWith(color: AppColors.ink),
            ),
          ],
        ),
      );
    }

    final HealthTopic? topic = r.topic;
    if (topic == null) {
      return AppCard(
        child: Text(
          'I could not match that to a common problem. Try describing the body part or symptom, or search for a General Physician who can examine you.',
          style: t.bodyMedium?.copyWith(color: AppColors.ink),
        ),
      );
    }

    final Concern concern = _concernFor(topic);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(topic.title,
                  style: t.titleLarge?.copyWith(
                      color: AppColors.ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(topic.summary,
                  style: t.bodyMedium?.copyWith(color: AppColors.ink, height: 1.4)),
              const SizedBox(height: 14),
              Text('Suggested doctors',
                  style: t.labelLarge?.copyWith(color: AppColors.inkMuted)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final String s in concern.specialities)
                    Chip(
                      label: Text(s),
                      backgroundColor: AppColors.creamDeep,
                      side: BorderSide.none,
                      labelStyle: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: 'Find these doctors',
                onPressed: () => Navigator.of(context).push(
                  AppRoute<void>(
                    builder: (_) => ConcernDoctorsPage(concern: concern),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (topic.exercises.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ListCard(
            title: 'Gentle exercises',
            icon: Icons.self_improvement_rounded,
            items: topic.exercises,
          ),
        ],
        if (topic.selfCare.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ListCard(
            title: 'Self-care',
            icon: Icons.favorite_border_rounded,
            items: topic.selfCare,
          ),
        ],
        if (topic.seeDoctorIf.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ListCard(
            title: 'See a doctor soon if',
            icon: Icons.priority_high_rounded,
            items: topic.seeDoctorIf,
            accent: AppColors.danger,
          ),
        ],
        const SizedBox(height: 8),
        Text('Stop any exercise that increases your pain.',
            style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
      ],
    );
  }
}

class _ListCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<String> items;
  final Color accent;

  const _ListCard({
    required this.title,
    required this.icon,
    required this.items,
    this.accent = AppColors.red,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Text(title,
                  style: t.titleMedium?.copyWith(
                      color: AppColors.ink, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 10),
          for (final String s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Icon(Icons.circle, size: 6, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s,
                        style: t.bodyMedium?.copyWith(color: AppColors.ink, height: 1.4)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
