import 'package:cloud_firestore/cloud_firestore.dart';

import 'doctor.dart';

class DoctorRepository {
  DoctorRepository._();
  static final DoctorRepository instance = DoctorRepository._();

  final CollectionReference<Map<String, dynamic>> _col =
      FirebaseFirestore.instance.collection('doctors');

  /// All doctors (fine for a small app; we add server-side search later).
  Stream<List<Doctor>> watchAll() {
    return _col.limit(200).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> s) =>
              s.docs.map(Doctor.fromDoc).toList(),
        );
  }

  Stream<Doctor?> watchOne(String uid) {
    return _col.doc(uid).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) =>
              d.exists ? Doctor.fromDoc(d) : null,
        );
  }

  Future<void> save(String uid, Doctor doctor) {
    return _col.doc(uid).set(doctor.toMap());
  }
}
