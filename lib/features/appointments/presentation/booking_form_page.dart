import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/auth_scaffold.dart';
import '../../../shared/widgets/option_chips.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/data/auth_service.dart';
import '../../profile/patient_details.dart';
import '../../doctors/data/doctor.dart';
import '../../shell/shell_navigation.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';

/// Patient fills in details and sends a booking request to a doctor.
class BookingFormPage extends StatefulWidget {
  final Doctor doctor;
  final String initialVisitType;

  const BookingFormPage({
    super.key,
    required this.doctor,
    this.initialVisitType = VisitType.inPerson,
  });

  @override
  State<BookingFormPage> createState() => _BookingFormPageState();
}

class _BookingFormPageState extends State<BookingFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final TextEditingController _contact = TextEditingController();
  final TextEditingController _age = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  String _sex = '';
  final TextEditingController _address = TextEditingController();
  final TextEditingController _city = TextEditingController();
  final TextEditingController _pincode = TextEditingController();
  final TextEditingController _issue = TextEditingController();
  final TextEditingController _previousDoctor = TextEditingController();
  late String _visitType;
  bool _previousVisit = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _visitType = widget.initialVisitType;
    _name = TextEditingController(
      text: AuthService.instance.currentUser?.displayName ?? '',
    );
    _prefill();
  }

  /// Fill empty fields from My Health → Edit details (the patient can still change them).
  Future<void> _prefill() async {
    final String? uid = AuthService.instance.currentUser?.uid;
    if (uid == null) return;
    final PatientDetails d = await PatientDetails.load(uid);
    if (!mounted) return;
    void put(TextEditingController c, String v) {
      if (c.text.trim().isEmpty && v.isNotEmpty) c.text = v;
    }
    setState(() {
      put(_contact, d.phone);
      put(_age, d.age?.toString() ?? '');
      put(_weight, d.weightKg == null ? '' : d.weightKg!.toStringAsFixed(d.weightKg! % 1 == 0 ? 0 : 1));
      put(_address, d.address);
      put(_city, d.city);
      put(_pincode, d.pincode);
      if (_sex.isEmpty) _sex = d.sex;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    _address.dispose();
    _city.dispose();
    _pincode.dispose();
    _issue.dispose();
    _previousDoctor.dispose();
    _age.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_sex.isEmpty) {
      setState(() => _error = 'Please select the patient\'s sex (needed on the prescription).');
      return;
    }
    final String? uid = AuthService.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final Appointment appointment = Appointment(
        id: '',
        patientUid: uid,
        doctorUid: widget.doctor.uid,
        doctorName: widget.doctor.displayName,
        doctorSpeciality: widget.doctor.speciality,
        patientName: _name.text.trim(),
        contact: _contact.text.trim(),
        address: _address.text.trim(),
        city: _city.text.trim(),
        pincode: _pincode.text.trim(),
        issue: _issue.text.trim(),
        previousVisit: _previousVisit,
        previousDoctor: _previousVisit ? _previousDoctor.text.trim() : '',
        date: todayKey(),
        status: AppointmentStatus.pending,
        visitType: _visitType,
        patientAge: int.tryParse(_age.text.trim()),
        patientSex: _sex,
        patientWeightKg: double.tryParse(_weight.text.trim()),
      );
      await AppointmentRepository.instance.book(appointment);

      if (!mounted) return;
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      ShellNavigation.requestedTab.value = 0; // go to Home
      Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Request sent. You will get a token once the doctor accepts.'),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return AuthScaffold(
      showBack: true,
      title: 'Book an\nappointment.',
      subtitle: 'With ${widget.doctor.displayName} · ${widget.doctor.speciality}',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CONSULTATION TYPE',
              style: t.labelSmall?.copyWith(
                color: AppColors.inkMuted,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 10),
            OptionChips(
              options: const ['In-clinic (OPD)', 'Video consultation'],
              selected: _visitType == VisitType.video ? 'Video consultation' : 'In-clinic (OPD)',
              onSelected: (String s) => setState(() {
                _visitType =
                    s == 'Video consultation' ? VisitType.video : VisitType.inPerson;
              }),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Patient name',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: (String? v) =>
                  (v == null || v.trim().length < 2) ? 'Enter the patient name' : null,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _age,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Age (years)',
                      prefixIcon: Icon(Icons.cake_outlined),
                    ),
                    validator: (String? v) {
                      final int? n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 0 || n > 120) return 'Enter 0–120';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _weight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: (int.tryParse(_age.text.trim()) ?? 99) < 12
                          ? 'Weight (kg)'
                          : 'Weight (kg, optional)',
                      prefixIcon: const Icon(Icons.monitor_weight_outlined),
                    ),
                    validator: (String? v) {
                      final String t = (v ?? '').trim();
                      final int age = int.tryParse(_age.text.trim()) ?? 99;
                      if (t.isEmpty) {
                        return age < 12 ? 'Needed for children’s medicine doses' : null;
                      }
                      final double? w = double.tryParse(t);
                      if (w == null || w <= 0 || w > 300) return 'Enter a valid weight';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final String s in const <String>['Male', 'Female', 'Other'])
                  ChoiceChip(
                    label: Text(s),
                    selected: _sex == s,
                    onSelected: (_) => setState(() => _sex = s),
                    selectedColor: AppColors.red,
                    labelStyle: TextStyle(
                      color: _sex == s ? AppColors.onRed : AppColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _contact,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Contact number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (String? v) {
                if (!RegExp(r'^[+0-9 \-]{7,15}$').hasMatch((v ?? '').trim())) {
                  return 'Enter a valid phone number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(
                labelText: 'Address',
                prefixIcon: Icon(Icons.home_outlined),
              ),
              validator: (String? v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter your address' : null,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _city,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'City'),
                    validator: (String? v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _pincode,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Pincode'),
                    validator: (String? v) =>
                        RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                            ? null
                            : '6 digits',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _issue,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Chief complaint (your symptoms)',
                alignLabelWithHint: true,
              ),
              validator: (String? v) => (v == null || v.trim().length < 3)
                  ? 'Describe your symptoms briefly'
                  : null,
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Consulted a doctor for this before?',
                    style: t.bodyMedium?.copyWith(color: AppColors.ink),
                  ),
                ),
                Switch(
                  value: _previousVisit,
                  onChanged: (bool v) => setState(() => _previousVisit = v),
                ),
              ],
            ),
            if (_previousVisit) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: _previousDoctor,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Previous doctor name',
                  prefixIcon: Icon(Icons.medical_services_outlined),
                ),
                validator: (String? v) => (_previousVisit &&
                        (v == null || v.trim().isEmpty))
                    ? 'Enter the doctor name'
                    : null,
              ),
            ],
            const SizedBox(height: 20),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                label: 'Request appointment',
                icon: Icons.send_rounded,
                loading: _loading,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
