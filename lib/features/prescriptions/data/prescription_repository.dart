import 'package:cloud_firestore/cloud_firestore.dart';

import 'prescription.dart';

class PrescriptionRepository {
  PrescriptionRepository._();
  static final PrescriptionRepository instance = PrescriptionRepository._();

  final CollectionReference<Map<String, dynamic>> _col =
      FirebaseFirestore.instance.collection('prescriptions');

  Future<Prescription?> get(String appointmentId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _col.doc(appointmentId).get();
    return doc.exists ? Prescription.fromDoc(doc) : null;
  }

  Future<void> save(Prescription p) => _col.doc(p.appointmentId).set(p.toMap());

  /// True if the WhatsApp prescription message was already sent for this visit.
  Future<bool> messageAlreadySent(String appointmentId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _col.doc(appointmentId).get();
    return doc.data()?['messageSentAt'] != null;
  }

  Future<void> markMessageSent(String appointmentId) => _col
      .doc(appointmentId)
      .update(<String, dynamic>{'messageSentAt': FieldValue.serverTimestamp()});

  /// A patient's prescriptions (their receipts).
  Stream<List<Prescription>> watchForPatient(String patientUid) {
    return _col.where('patientUid', isEqualTo: patientUid).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> s) =>
              s.docs.map(Prescription.fromDoc).toList(),
        );
  }

  /// Other re-checkups this doctor already set for [date] at [time]
  /// (to warn about two patients in the same slot).
  Future<List<Prescription>> recheckSlotTaken({
    required String doctorUid,
    required String date,
    required String time,
    required String exceptAppointmentId,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _col.where('doctorUid', isEqualTo: doctorUid).get();
    return snap.docs
        .map(Prescription.fromDoc)
        .where((Prescription p) =>
            p.appointmentId != exceptAppointmentId &&
            p.followUpDate == date &&
            (p.followUpTime.isEmpty ? '10:00' : p.followUpTime) == time)
        .toList();
  }

  /// This patient's earlier prescriptions from this doctor, newest first
  /// (for "Repeat last prescription" and the patient summary card).
  Future<List<Prescription>> history({
    required String doctorUid,
    required String patientUid,
    String exceptAppointmentId = '',
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _col
        .where('doctorUid', isEqualTo: doctorUid)
        .where('patientUid', isEqualTo: patientUid)
        .get();
    final List<Prescription> list = snap.docs
        .map(Prescription.fromDoc)
        .where((Prescription p) => p.appointmentId != exceptAppointmentId && p.items.isNotEmpty)
        .toList();
    list.sort((Prescription a, Prescription b) {
      final int byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      final DateTime ea = a.updatedAt ?? DateTime(2000), eb = b.updatedAt ?? DateTime(2000);
      return eb.compareTo(ea);
    });
    return list;
  }

  /// All prescriptions this doctor issued (for practice analytics).
  Future<List<Prescription>> forDoctor(String doctorUid) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _col.where('doctorUid', isEqualTo: doctorUid).limit(1000).get();
    return snap.docs.map(Prescription.fromDoc).toList();
  }

  /// How often this doctor has prescribed each medicine (lowercase name to
  /// count). Used to rank their favourite medicines first in suggestions.
  Future<Map<String, int>> usageCounts(String doctorUid) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _col
        .where('doctorUid', isEqualTo: doctorUid)
        .limit(200)
        .get();

    final Map<String, int> counts = <String, int>{};
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      for (final PrescriptionItem item in Prescription.fromDoc(doc).items) {
        final String key = item.name.toLowerCase();
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
    return counts;
  }
}
