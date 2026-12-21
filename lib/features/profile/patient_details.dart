import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/primary_button.dart';
import '../auth/data/auth_service.dart';

/// The patient's saved details (users/{uid}.details). They pre-fill the booking form.
class PatientDetails {
  final String phone, sex, address, city, pincode;
  final int? age;
  final double? weightKg;

  const PatientDetails({
    this.phone = '',
    this.sex = '',
    this.address = '',
    this.city = '',
    this.pincode = '',
    this.age,
    this.weightKg,
  });

  factory PatientDetails.fromMap(Map<String, dynamic>? d) {
    final Map<String, dynamic> m = d ?? <String, dynamic>{};
    return PatientDetails(
      phone: (m['phone'] as String?) ?? '',
      sex: (m['sex'] as String?) ?? '',
      address: (m['address'] as String?) ?? '',
      city: (m['city'] as String?) ?? '',
      pincode: (m['pincode'] as String?) ?? '',
      age: (m['age'] as num?)?.toInt(),
      weightKg: (m['weightKg'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'phone': phone,
        'sex': sex,
        'address': address,
        'city': city,
        'pincode': pincode,
        'age': age,
        'weightKg': weightKg,
      };

  /// Reads the signed-in patient's saved details (empty if none yet).
  static Future<PatientDetails> load(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> u =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      return PatientDetails.fromMap(u.data()?['details'] as Map<String, dynamic>?);
    } catch (_) {
      return const PatientDetails();
    }
  }
}

/// Changes the patient's name everywhere it is stored.
///
/// Updated: login name, users doc, and every appointment, prescription, report and
/// transcript of this patient that was under the OLD name. Visits booked for someone
/// else (a family member, under a different name) keep that person's name.
/// Not possible: PDFs / WhatsApp messages already sent (they are copies); the
/// pharmacist check page keeps the initials printed on the original prescription.
class PatientRename {
  PatientRename._();

  static String _key(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Returns how many records were updated.
  static Future<int> apply(String uid, String oldName, String newName) async {
    final String n = newName.trim();
    final user = AuthService.instance.currentUser;
    if (user != null && (user.displayName ?? '') != n) {
      await user.updateDisplayName(n);
      await user.reload();
    }
    final FirebaseFirestore db = FirebaseFirestore.instance;
    await db.collection('users').doc(uid).set(<String, dynamic>{'name': n}, SetOptions(merge: true));

    final String old = _key(oldName);
    if (old.isEmpty || old == _key(n)) return 0;
    int changed = 0;
    for (final String col in const <String>['appointments', 'prescriptions', 'reports', 'transcripts']) {
      try {
        final QuerySnapshot<Map<String, dynamic>> q =
            await db.collection(col).where('patientUid', isEqualTo: uid).get();
        WriteBatch b = db.batch();
        int inBatch = 0;
        for (final QueryDocumentSnapshot<Map<String, dynamic>> d in q.docs) {
          if (_key((d.data()['patientName'] as String?) ?? '') != old) continue;
          b.update(d.reference, <String, dynamic>{'patientName': n});
          changed++;
          if (++inBatch == 400) {
            await b.commit();
            b = db.batch();
            inBatch = 0;
          }
        }
        if (inBatch > 0) await b.commit();
      } catch (e) {
        debugPrint('MEDICONNECT ERROR (rename in $col): $e');
      }
    }
    return changed;
  }
}

/// My Health → Edit details.
class EditPatientDetailsPage extends StatefulWidget {
  const EditPatientDetailsPage({super.key});

  @override
  State<EditPatientDetailsPage> createState() => _EditPatientDetailsPageState();
}

class _EditPatientDetailsPageState extends State<EditPatientDetailsPage> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _age = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _city = TextEditingController();
  final TextEditingController _pincode = TextEditingController();
  String _sex = '';
  String _oldName = '';
  bool _ready = false, _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    String name = (user.displayName ?? '').trim();
    PatientDetails d = const PatientDetails();
    try {
      final DocumentSnapshot<Map<String, dynamic>> u =
          await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final String docName = ((u.data()?['name'] as String?) ?? '').trim();
      if (docName.isNotEmpty) name = docName;
      d = PatientDetails.fromMap(u.data()?['details'] as Map<String, dynamic>?);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _oldName = name;
      _name.text = name;
      _phone.text = d.phone;
      _age.text = d.age?.toString() ?? '';
      _weight.text = d.weightKg == null ? '' : d.weightKg!.toStringAsFixed(d.weightKg! % 1 == 0 ? 0 : 1);
      _address.text = d.address;
      _city.text = d.city;
      _pincode.text = d.pincode;
      _sex = d.sex;
      _ready = true;
    });
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[_name, _phone, _age, _weight, _address, _city, _pincode]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final PatientDetails d = PatientDetails(
        phone: _phone.text.trim(),
        sex: _sex,
        address: _address.text.trim(),
        city: _city.text.trim(),
        pincode: _pincode.text.trim(),
        age: int.tryParse(_age.text.trim()),
        weightKg: double.tryParse(_weight.text.trim()),
      );
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
          <String, dynamic>{'details': d.toMap()}, SetOptions(merge: true));
      final int changed = await PatientRename.apply(user.uid, _oldName, _name.text);
      if (!mounted) return;
      final ScaffoldMessengerState m = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      m.showSnackBar(SnackBar(
        content: Text(changed > 0
            ? 'Details saved. Name updated in $changed ${changed == 1 ? 'record' : 'records'}.'
            : 'Details saved.'),
      ));
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return AuthScaffold(
      showBack: true,
      title: 'Edit your\ndetails.',
      subtitle: 'Your name is updated on your appointments, prescriptions, reports and transcripts. '
          'The other details fill in the booking form for you.',
      child: !_ready
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          : Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (String? v) =>
                        (v == null || v.trim().length < 2) ? 'Enter your name' : null,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _age,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Age (optional)',
                            prefixIcon: Icon(Icons.cake_outlined),
                          ),
                          validator: (String? v) {
                            final String s = (v ?? '').trim();
                            if (s.isEmpty) return null;
                            final int? n = int.tryParse(s);
                            return (n == null || n < 0 || n > 120) ? 'Enter 0–120' : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _weight,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Weight kg (optional)',
                            prefixIcon: Icon(Icons.monitor_weight_outlined),
                          ),
                          validator: (String? v) {
                            final String s = (v ?? '').trim();
                            if (s.isEmpty) return null;
                            final double? w = double.tryParse(s);
                            return (w == null || w <= 0 || w > 300) ? 'Enter a valid weight' : null;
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
                          onSelected: (_) => setState(() => _sex = _sex == s ? '' : s),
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
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Contact number (optional)',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    validator: (String? v) {
                      final String s = (v ?? '').trim();
                      if (s.isEmpty) return null;
                      return RegExp(r'^[+0-9 \-]{7,15}$').hasMatch(s) ? null : 'Enter a valid phone number';
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _address,
                    decoration: const InputDecoration(
                      labelText: 'Address (optional)',
                      prefixIcon: Icon(Icons.home_outlined),
                    ),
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
                          decoration: const InputDecoration(labelText: 'City (optional)'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _pincode,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Pincode'),
                          validator: (String? v) {
                            final String s = (v ?? '').trim();
                            if (s.isEmpty) return null;
                            return RegExp(r'^\d{6}$').hasMatch(s) ? null : '6 digits';
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Visits you booked for someone else keep that person\'s name. '
                    'Prescription PDFs already sent on WhatsApp are copies and cannot change.',
                    style: t.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null) ...[
                    Text(_error!, style: const TextStyle(color: AppColors.danger)),
                    const SizedBox(height: 12),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                      label: 'Save details',
                      icon: Icons.check_rounded,
                      loading: _saving,
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
