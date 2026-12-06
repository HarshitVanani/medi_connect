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

  /// A patient's prescriptions (their receipts).
  Stream<List<Prescription>> watchForPatient(String patientUid) {
    return _col.where('patientUid', isEqualTo: patientUid).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> s) =>
              s.docs.map(Prescription.fromDoc).toList(),
        );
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
