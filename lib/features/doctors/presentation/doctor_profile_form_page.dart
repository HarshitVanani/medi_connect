import 'package:flutter/material.dart';

import '../../../core/constants/specialities.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/auth_scaffold.dart';
import '../../../shared/widgets/coral_button.dart';
import '../../auth/data/auth_service.dart';
import '../data/doctor.dart';
import '../data/doctor_repository.dart';

/// Doctor fills in (or edits) the professional profile patients will see.
class DoctorProfileFormPage extends StatefulWidget {
  final Doctor? existing;

  const DoctorProfileFormPage({super.key, this.existing});

  @override
  State<DoctorProfileFormPage> createState() => _DoctorProfileFormPageState();
}

class _DoctorProfileFormPageState extends State<DoctorProfileFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _city;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _degrees;
  late final TextEditingController _college;
  late final TextEditingController _experience;
  late final TextEditingController _about;
  String? _speciality;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final Doctor? d = widget.existing;
    final String accountName = AuthService.instance.currentUser?.displayName ?? '';
    _name = TextEditingController(text: d?.name ?? accountName);
    _city = TextEditingController(text: d?.city ?? '');
    _address = TextEditingController(text: d?.clinicAddress ?? '');
    _phone = TextEditingController(text: d?.phone ?? '');
    _degrees = TextEditingController(text: d?.degrees ?? '');
    _college = TextEditingController(text: d?.college ?? '');
    _experience = TextEditingController(
      text: d == null ? '' : d.experienceYears.toString(),
    );
    _about = TextEditingController(text: d?.about ?? '');
    _speciality = (d != null && kSpecialities.contains(d.speciality))
        ? d.speciality
        : null;
  }

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _address.dispose();
    _phone.dispose();
    _degrees.dispose();
    _college.dispose();
    _experience.dispose();
    _about.dispose();
    super.dispose();
  }

  String? _required(String? v, String message) =>
      (v == null || v.trim().isEmpty) ? message : null;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final String? uid = AuthService.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final Doctor doctor = Doctor(
        uid: uid,
        name: _name.text.trim(),
        speciality: _speciality!,
        city: _city.text.trim(),
        clinicAddress: _address.text.trim(),
        phone: _phone.text.trim(),
        degrees: _degrees.text.trim(),
        college: _college.text.trim(),
        about: _about.text.trim(),
        experienceYears: int.parse(_experience.text.trim()),
      );
      await DoctorRepository.instance.save(uid, doctor);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEdit = widget.existing != null;

    return AuthScaffold(
      showBack: true,
      title: isEdit ? 'Edit your\nprofile.' : 'Complete your\nprofile.',
      subtitle: 'Patients find and book you through this profile.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: (String? v) => _required(v, 'Enter your name'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _speciality,
              isExpanded: true,
              dropdownColor: AppColors.navy,
              decoration: const InputDecoration(
                labelText: 'Speciality',
                prefixIcon: Icon(Icons.local_hospital_outlined),
              ),
              items: kSpecialities
                  .map(
                    (String s) =>
                        DropdownMenuItem<String>(value: s, child: Text(s)),
                  )
                  .toList(),
              onChanged: (String? v) => setState(() => _speciality = v),
              validator: (String? v) =>
                  v == null ? 'Choose your speciality' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _city,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'City',
                prefixIcon: Icon(Icons.location_city_outlined),
              ),
              validator: (String? v) => _required(v, 'Enter your city'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(
                labelText: 'Clinic address',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Reception / clinic number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (String? v) {
                final String value = (v ?? '').trim();
                if (!RegExp(r'^[+0-9 \-]{7,15}$').hasMatch(value)) {
                  return 'Enter a valid phone number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _degrees,
              decoration: const InputDecoration(
                labelText: 'Degrees (e.g. MBBS, MD)',
                prefixIcon: Icon(Icons.school_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _college,
              decoration: const InputDecoration(
                labelText: 'College / university',
                prefixIcon: Icon(Icons.account_balance_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _experience,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Years of experience',
                prefixIcon: Icon(Icons.timeline_rounded),
              ),
              validator: (String? v) {
                final int? n = int.tryParse((v ?? '').trim());
                if (n == null || n < 0 || n > 70) return 'Enter 0 to 70';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _about,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'About you (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: CoralButton(
                label: 'Save profile',
                icon: Icons.check_rounded,
                loading: _loading,
                onPressed: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
