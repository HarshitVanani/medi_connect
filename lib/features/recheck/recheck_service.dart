import 'package:flutter/foundation.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/name_utils.dart';
import '../appointments/data/appointment.dart';
import '../appointments/data/appointment_repository.dart';
import '../prescriptions/data/prescription.dart';

/// A re-checkup appointment the app booked automatically.
class AutoBooked {
  final Appointment original;
  final Prescription prescription;

  const AutoBooked(this.original, this.prescription);

  String get whenLabel =>
      '${prettyDate(prescription.followUpDate)}, ${prettyTime(prescription.followUpTime)}';

  /// Confirmation text the patient can save in WhatsApp.
  String get whatsAppText =>
      '✅ *MediConnect* — Follow-up visit confirmed\n\n'
      'Hello ${original.patientName}, your follow-up visit with '
      '${withDr(original.doctorName)}'
      '${original.doctorSpeciality.isNotEmpty ? ' (${original.doctorSpeciality})' : ''} '
      'is confirmed for *$whenLabel*.\n\n'
      'Reason: follow-up for "${original.issue}".\n'
      'It is confirmed — no need to wait for approval. Your token number is '
      'given at your time slot, after patients who booked before it.\n\n'
      '— Sent via MediConnect';
}

/// Books re-checkup appointments automatically.
///
/// Rule: when a prescription's re-checkup is 1 day (24 h) away or less, and
/// it hasn't been booked yet, a new appointment is created with the same
/// details as the original visit, for the re-checkup date. The doctor sees
/// it as a normal request on that day.
///
/// Free-plan version: runs on the patient's phone while MediConnect is open.
/// With the Blaze plan, a Cloud Function will do the same with the app closed.
class RecheckService {
  RecheckService._();

  /// Appointment IDs already handled while the app is open (prevents
  /// double-booking when two screens run this at the same time).
  static final Set<String> _handled = <String>{};

  /// True if the patient cancelled the auto-booked re-checkup (it is then
  /// not booked again; the patient can book a new visit themselves).
  static bool isCancelled(Prescription p, List<Appointment> appointments) {
    return appointments.any((Appointment a) =>
        a.recheckOf == p.appointmentId &&
        a.status == AppointmentStatus.cancelled);
  }

  /// True if a re-checkup for [p] already exists in [appointments]
  /// (including a cancelled one, so it is never re-booked automatically).
  static bool isBooked(Prescription p, List<Appointment> appointments) {
    return appointments.any((Appointment a) =>
        a.recheckOf == p.appointmentId ||
        (a.doctorUid == p.doctorUid &&
            a.date == p.followUpDate &&
            a.id != p.appointmentId &&
            a.status != AppointmentStatus.cancelled &&
            a.status != AppointmentStatus.declined));
  }

  static Future<List<AutoBooked>> bookDue({
    required List<Prescription> prescriptions,
    required List<Appointment> appointments,
  }) async {
    final DateTime now = DateTime.now();
    final List<AutoBooked> booked = <AutoBooked>[];

    for (final Prescription p in prescriptions) {
      final DateTime? at = p.followUpAt;
      if (at == null || at.isBefore(now)) continue;
      if (at.difference(now) > const Duration(days: 1)) continue;
      if (_handled.contains(p.appointmentId)) continue;
      if (isBooked(p, appointments)) continue;

      Appointment? original;
      for (final Appointment a in appointments) {
        if (a.id == p.appointmentId) original = a;
      }
      if (original == null) continue;

      _handled.add(p.appointmentId);
      try {
        await AppointmentRepository.instance.createRecheck(<String, dynamic>{
          ...original.toCreateMap(),
          'issue': (original.issue.startsWith('Re-checkup') || original.issue.startsWith('Follow-up'))
              ? original.issue
              : 'Follow-up: ${original.issue}',
          'previousVisit': true,
          'previousDoctor': original.doctorName,
          'date': p.followUpDate,
          'recheckOf': p.appointmentId,
          'recheckTime': p.followUpTime,
          'autoBooked': true,
        });
        booked.add(AutoBooked(original, p));
      } catch (e) {
        _handled.remove(p.appointmentId);
        debugPrint('MEDICONNECT ERROR (recheck auto-book): $e');
      }
    }
    return booked;
  }
}
