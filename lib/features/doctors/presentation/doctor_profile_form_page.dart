import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/specialities.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/auth_scaffold.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/data/auth_service.dart';
import '../data/doctor.dart';
import '../data/doctor_repository.dart';
import 'signature_pad_page.dart';
import '../../../shared/widgets/responsive.dart';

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
  String _open = ''; // HH:mm
  String _close = '';
  String _regNo = '';
  String _signature = ''; // base64 PNG
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final Doctor? d = widget.existing;
    final String accountName = AuthService.instance.currentUser?.displayName ?? '';
    _name = TextEditingController(text: d?.name ?? accountName);
    _open = d?.openTime ?? '';
    _close = d?.closeTime ?? '';
    _regNo = d?.regNo ?? '';
    _signature = d?.signaturePng ?? '';
    // Registration number comes from sign-up (checked by the admin).
    final String? uid = AuthService.instance.currentUser?.uid;
    if (uid != null) {
      FirebaseFirestore.instance.collection('users').doc(uid).get().then(
        (DocumentSnapshot<Map<String, dynamic>> u) {
          final String n = (u.data()?['mciNumber'] as String?) ?? '';
          if (n.isNotEmpty && mounted) setState(() => _regNo = n);
        },
        onError: (Object e) => debugPrint('MEDICONNECT ERROR (reg no): $e'),
      );
      // The signature lives in the doctor's private doc (not the public profile).
      if (_signature.isEmpty) {
        DoctorRepository.instance.signature(uid).then((String png) {
          if (png.isNotEmpty && mounted && _signature.isEmpty) setState(() => _signature = png);
        });
      }
    }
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

  Widget _timeButton(String label, String value, ValueChanged<String> onPick) {
    return OutlinedButton.icon(
      onPressed: () async {
        final List<String> p = value.split(':');
        final TimeOfDay initial = p.length == 2
            ? TimeOfDay(hour: int.tryParse(p[0]) ?? 10, minute: int.tryParse(p[1]) ?? 0)
            : TimeOfDay(hour: label == 'Opens' ? 10 : 18, minute: 0);
        final TimeOfDay? t = await showTimePicker(
          context: context,
          initialTime: initial,
          helpText: 'Clinic $label'.toUpperCase(),
        );
        if (t != null) {
          onPick('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
        }
      },
      icon: const Icon(Icons.schedule_rounded),
      label: Text(value.isEmpty ? '$label: set' : '$label: ${prettyTime(value)}'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.line),
        shape: const StadiumBorder(),
        minimumSize: const Size.fromHeight(50),
      ),
    );
  }

  Future<void> _save() async {
    if (_open.isNotEmpty && _close.isNotEmpty &&
        (Doctor.minutesOf(_close) ?? 0) <= (Doctor.minutesOf(_open) ?? 0)) {
      setState(() => _error = 'Closing time must be after opening time.');
      return;
    }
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
        openTime: _open,
        closeTime: _close,
        regNo: _regNo,
        signaturePng: _signature,
      );
      await DoctorRepository.instance.save(uid, doctor);
      await _syncAccountName(uid, doctor.name);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Keep the login name and the users doc in step with the profile name, so the
  /// dashboard, sidebar and everything else show the new name too.
  Future<void> _syncAccountName(String uid, String name) async {
    final String n = name.trim();
    if (n.isEmpty) return;
    try {
      final user = AuthService.instance.currentUser;
      if (user != null && (user.displayName ?? '') != n) {
        await user.updateDisplayName(n);
        await user.reload();
      }
      await FirebaseFirestore.instance.collection('users').doc(uid).set(<String, dynamic>{'name': n}, SetOptions(merge: true));
    } catch (_) {
      // The doctor profile itself is saved; the dashboard reads it directly anyway.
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
              dropdownColor: AppColors.white,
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
                labelText: 'Qualifications (e.g. MBBS, MD)',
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
            Text('Medical registration & signature',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.inkMuted)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _regNo.isEmpty
                        ? 'Registration no.: not found (it comes from your sign-up)'
                        : 'Registration no.: $_regNo',
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                  const SizedBox(height: 10),
                  if (_signature.isNotEmpty)
                    Container(
                      height: 70,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Image.memory(base64Decode(_signature), fit: BoxFit.contain),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final String? sig = await Navigator.of(context).push<String>(
                        AppRoute<String>(builder: (_) => const SignaturePadPage()),
                      );
                      if (sig != null && mounted) setState(() => _signature = sig);
                    },
                    icon: const Icon(Icons.draw_outlined),
                    label: Text(_signature.isEmpty ? 'Draw your signature' : 'Redraw signature'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.red,
                      side: const BorderSide(color: AppColors.red),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('OPD hours',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.inkMuted)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _timeButton('Opens', _open, (String v) => setState(() => _open = v))),
                const SizedBox(width: 10),
                Expanded(child: _timeButton('Closes', _close, (String v) => setState(() => _close = v))),
              ],
            ),
            if (_open.isNotEmpty && _close.isNotEmpty &&
                (Doctor.minutesOf(_close) ?? 0) <= (Doctor.minutesOf(_open) ?? 0))
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Closing time must be after opening time.',
                    style: TextStyle(color: AppColors.danger)),
              ),
            const SizedBox(height: 4),
            Text(
              'Used for follow-up slots: follow-ups can only be set during OPD hours.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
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
              child: PrimaryButton(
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
