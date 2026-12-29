import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/data/medicine_rules.dart';
import '../../../core/utils/date_utils.dart';
import '../../appointments/data/appointment.dart';
import '../../doctors/data/doctor.dart';
import '../../doctors/data/doctor_repository.dart';
import 'prescription.dart';
import 'prescription_repository.dart';

/// Turns a written prescription into an ISSUED one: adds the doctor's
/// registration number, qualifications, clinic, the patient's age / sex /
/// weight, a validity date and a unique code, then saves it together with a
/// public verification record the pharmacist can open from the QR code.
class RxIssue {
  RxIssue._();

  /// Public page the QR code opens (Firebase Hosting, free plan).
  static const String verifyBase = 'https://mediconnect-4d773.web.app/verify';

  static String verifyUrl(String code) => '$verifyBase?c=$code';

  static const String _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; // no 0/O/1/I/L
  static final Random _rnd = Random.secure();

  /// e.g. RX-7KQ2-M9PD (31^8 ≈ 850 billion combinations).
  static String newCode() {
    String part() => List<String>.generate(
        4, (_) => _alphabet[_rnd.nextInt(_alphabet.length)]).join();
    return 'RX-${part()}-${part()}';
  }

  static String _initials(String name) {
    final List<String> parts =
        name.trim().split(RegExp(r'\s+')).where((String s) => s.isNotEmpty).toList();
    return parts.map((String s) => '${s[0].toUpperCase()}.').join(' ');
  }

  /// Fills in the issued details. Keeps the same code if this prescription
  /// was issued before (editing it does not create a new code).
  static Future<Prescription> complete(
    Prescription p,
    Appointment a, {
    int validDays = 30,
  }) async {
    Doctor? d;
    try {
      d = await DoctorRepository.instance
          .watchOne(p.doctorUid)
          .first
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (rx doctor): $e');
    }
    String code = p.rxCode;
    if (code.isEmpty) {
      try {
        final Prescription? old = await PrescriptionRepository.instance.get(p.appointmentId);
        code = old?.rxCode ?? '';
      } catch (_) {}
    }
    if (code.isEmpty) code = newCode();
    // Signature: from the doctor's private doc (old profiles: the public one).
    String signature = p.doctorSignature;
    if (signature.isEmpty) signature = d?.signaturePng ?? '';
    if (signature.isEmpty) signature = await DoctorRepository.instance.signature(p.doctorUid);
    final DateTime base = DateTime.tryParse(p.date) ?? DateTime.now();
    final Doctor? doc = d;
    final String address = doc == null
        ? p.clinicAddress
        : <String>[
            if (doc.clinicAddress.isNotEmpty) doc.clinicAddress,
            if (doc.city.isNotEmpty && !doc.clinicAddress.contains(doc.city)) doc.city,
          ].join(', ');
    return Prescription(
      appointmentId: p.appointmentId,
      doctorUid: p.doctorUid,
      patientUid: p.patientUid,
      doctorName: p.doctorName,
      doctorSpeciality: p.doctorSpeciality,
      patientName: p.patientName,
      date: p.date,
      diagnosis: p.diagnosis,
      advice: p.advice,
      followUpDate: p.followUpDate,
      followUpTime: p.followUpTime,
      items: p.items,
      rxCode: code,
      validUntil: dateKey(base.add(Duration(days: validDays))),
      doctorRegNo: d?.regNo ?? p.doctorRegNo,
      doctorDegrees: d?.degrees ?? p.doctorDegrees,
      clinicAddress: address,
      clinicPhone: d?.phone ?? p.clinicPhone,
      patientAge: a.patientAge,
      patientSex: a.patientSex,
      patientWeightKg: a.patientWeightKg,
      doctorSignature: signature,
    );
  }

  /// Saves the prescription AND its public verification record in one batch.
  static Future<void> save(Prescription p) async {
    final FirebaseFirestore db = FirebaseFirestore.instance;
    final WriteBatch b = db.batch();
    b.set(db.collection('prescriptions').doc(p.appointmentId), p.toMap());
    if (p.rxCode.isNotEmpty) {
      b.set(db.collection('rxVerify').doc(p.rxCode), <String, dynamic>{
        'code': p.rxCode,
        'doctorUid': p.doctorUid,
        'doctorName': p.doctorName,
        'doctorSpeciality': p.doctorSpeciality,
        'doctorDegrees': p.doctorDegrees,
        'doctorRegNo': p.doctorRegNo,
        'clinicAddress': p.clinicAddress,
        'clinicPhone': p.clinicPhone,
        // Privacy: initials only, no diagnosis.
        'patientInitials': _initials(p.patientName),
        'patientAge': p.patientAge,
        'patientSex': p.patientSex,
        'date': p.date,
        'validUntil': p.validUntil,
        'items': p.items
            .map((PrescriptionItem i) => <String, dynamic>{
                  'medicine': i.displayName,
                  'dose': i.frequency,
                  'duration': i.durationLabel,
                  'timing': i.timing,
                  'notes': i.notes,
                  'tag': rxTag(i.name, i.form),
                })
            .toList(),
        'status': 'valid',
        'issuedAt': FieldValue.serverTimestamp(),
      });
    }
    await b.commit();
  }
}
