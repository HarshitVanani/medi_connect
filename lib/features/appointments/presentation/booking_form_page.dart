import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/widgets/auth_scaffold.dart';
import '../../../shared/widgets/coral_button.dart';
import '../../auth/data/auth_service.dart';
import '../../doctors/data/doctor.dart';
import '../../shell/shell_navigation.dart';
import '../data/appointment.dart';
import '../data/appointment_repository.dart';

/// Patient fills in details and sends a booking request to a doctor.
class BookingFormPage extends StatefulWidget {
  final Doctor doctor;

  const BookingFormPage({super.key, required this.doctor});

  @override
  State<BookingFormPage> createState() => _BookingFormPageState();
}

class _BookingFormPageState extends State<BookingFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final TextEditingController _contact = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _city = TextEditingController();
  final TextEditingController _pincode = TextEditingController();
  final TextEditingController _issue = TextEditingController();
  final TextEditingController _previousDoctor = TextEditingController();
  bool _previousVisit = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: AuthService.instance.currentUser?.displayName ?? '',
    );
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
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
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
                labelText: 'Health issue',
                alignLabelWithHint: true,
              ),
              validator: (String? v) => (v == null || v.trim().length < 3)
                  ? 'Describe the problem briefly'
                  : null,
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Visited a doctor for this before?',
                    style: t.bodyMedium?.copyWith(color: AppColors.cream),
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
              child: CoralButton(
                label: 'Send request',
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
