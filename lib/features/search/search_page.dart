import 'package:flutter/material.dart';

import '../../core/constants/specialities.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_card.dart';
import '../doctors/data/doctor.dart';
import '../doctors/data/doctor_repository.dart';
import '../doctors/presentation/doctor_detail_page.dart';
import '../../shared/widgets/responsive.dart';

/// Patient's Search tab: find doctors by name, speciality or city.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _query = '';
  String? _speciality; // null means "All"

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Text(
              'Find a\ndoctor.',
              style: t.displaySmall?.copyWith(
                color: AppColors.ink,
                fontWeight: FontWeight.w300,
                height: 1.1,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TextField(
              onChanged: (String v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search by name, speciality or city',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                _chip('All', _speciality == null, () {
                  setState(() => _speciality = null);
                }),
                ...kSpecialities.map(
                  (String s) => _chip(s, _speciality == s, () {
                    setState(() => _speciality = s);
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<List<Doctor>>(
              stream: DoctorRepository.instance.watchAll(),
              builder: (BuildContext context, AsyncSnapshot<List<Doctor>> snap) {
                if (snap.hasError) {
                  return const _Message(
                    'Could not load doctors. Check your internet and the Firestore rules.',
                  );
                }
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.red),
                  );
                }
                final List<Doctor> all = snap.data!;
                if (all.isEmpty) {
                  return const _Message('No doctors have joined yet.');
                }

                final String q = _query.trim().toLowerCase();
                final List<Doctor> list = all.where((Doctor d) {
                  final bool matchesQuery = q.isEmpty ||
                      d.name.toLowerCase().contains(q) ||
                      d.speciality.toLowerCase().contains(q) ||
                      d.city.toLowerCase().contains(q);
                  final bool matchesSpeciality =
                      _speciality == null || d.speciality == _speciality;
                  return matchesQuery && matchesSpeciality;
                }).toList()
                  ..sort(
                    (Doctor a, Doctor b) =>
                        a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                  );

                if (list.isEmpty) {
                  return const _Message('No doctors match your search.');
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (BuildContext context, int i) =>
                      _DoctorCard(doctor: list[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.creamDeep,
        backgroundColor: AppColors.surface,
        labelStyle: const TextStyle(color: AppColors.ink),
        side: BorderSide(
          color: selected ? AppColors.red : AppColors.line,
        ),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  final Doctor doctor;

  const _DoctorCard({required this.doctor});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final String meta = <String>[
      if (doctor.city.isNotEmpty) doctor.city,
      '${doctor.experienceYears} yrs exp',
    ].join(' · ');

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        AppRoute<void>(
          builder: (_) => DoctorDetailPage(doctor: doctor),
        ),
      ),
      child: AppCard(
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.red,
              child: Text(
                doctor.initial,
                style: const TextStyle(
                  color: AppColors.onRed,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.displayName,
                    style: t.titleMedium?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    doctor.speciality,
                    style: t.bodyMedium?.copyWith(color: AppColors.red),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
          ],
        ),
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
