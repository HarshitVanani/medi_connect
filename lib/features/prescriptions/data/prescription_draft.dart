import '../../appointments/data/appointment.dart';
import 'prescription.dart';

/// What the doctor has typed on the prescription page but not saved yet.
class PrescriptionDraft {
  final String diagnosis;
  final String advice;
  final String followUp;
  final String followUpTime;
  final int validDays;
  final List<PrescriptionItem> items;

  const PrescriptionDraft({
    required this.diagnosis,
    required this.advice,
    required this.followUp,
    this.followUpTime = '',
    this.validDays = 30,
    required this.items,
  });

  Prescription toPrescription(Appointment a) => Prescription(
        appointmentId: a.id,
        doctorUid: a.doctorUid,
        patientUid: a.patientUid,
        doctorName: a.doctorName,
        doctorSpeciality: a.doctorSpeciality,
        patientName: a.patientName,
        date: a.date,
        diagnosis: diagnosis,
        advice: advice,
        followUpDate: followUp,
        followUpTime: followUpTime,
        items: List<PrescriptionItem>.from(items),
      );
}

/// Keeps unsaved prescriptions while the app is open, keyed by appointment ID.
///
/// The doctor can write the prescription, press back, and tap
/// "Finish consultation": the draft is then saved and sent automatically.
class PrescriptionDrafts {
  PrescriptionDrafts._();

  static final Map<String, PrescriptionDraft> _drafts =
      <String, PrescriptionDraft>{};

  static PrescriptionDraft? get(String appointmentId) => _drafts[appointmentId];

  static void put(String appointmentId, PrescriptionDraft d) =>
      _drafts[appointmentId] = d;

  static void remove(String appointmentId) => _drafts.remove(appointmentId);
}
