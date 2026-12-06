import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import 'appointment.dart';

class AppointmentRepository {
  AppointmentRepository._();
  static final AppointmentRepository instance = AppointmentRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('appointments');

  Stream<List<Appointment>> watchForPatient(String uid) {
    return _col.where('patientUid', isEqualTo: uid).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> s) =>
              s.docs.map(Appointment.fromDoc).toList(),
        );
  }

  Stream<List<Appointment>> watchForDoctor(String uid) {
    return _col.where('doctorUid', isEqualTo: uid).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> s) =>
              s.docs.map(Appointment.fromDoc).toList(),
        );
  }

  /// Patient sends a booking request (status pending).
  Future<void> book(Appointment a) async {
    final QuerySnapshot<Map<String, dynamic>> mine =
        await _col.where('patientUid', isEqualTo: a.patientUid).get();
    final bool clash = mine.docs
        .map(Appointment.fromDoc)
        .any((Appointment x) =>
            x.doctorUid == a.doctorUid && x.date == a.date && x.isActive);
    if (clash) {
      throw const AppException(
        'You already have an active appointment with this doctor today.',
      );
    }
    await _col.add(a.toCreateMap());
  }

  /// Doctor accepts: the token number is assigned inside a transaction, so
  /// two requests can never receive the same token.
  Future<void> accept(Appointment a) async {
    final DocumentReference<Map<String, dynamic>> apptRef = _col.doc(a.id);
    final DocumentReference<Map<String, dynamic>> queueRef =
        _db.collection('queues').doc('${a.doctorUid}_${a.date}');

    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> apptSnap =
          await tx.get(apptRef);
      if (apptSnap.data()?['status'] != AppointmentStatus.pending) {
        throw const AppException('This request was already handled.');
      }

      final DocumentSnapshot<Map<String, dynamic>> queueSnap =
          await tx.get(queueRef);
      final Map<String, dynamic> q = queueSnap.data() ?? <String, dynamic>{};
      final int token = ((q['lastToken'] as num?)?.toInt() ?? 0) + 1;
      final int nowServing = (q['nowServing'] as num?)?.toInt() ?? 0;

      tx.set(queueRef, <String, dynamic>{
        'doctorUid': a.doctorUid,
        'date': a.date,
        'lastToken': token,
        'nowServing': nowServing,
      });
      tx.update(apptRef, <String, dynamic>{
        'status': AppointmentStatus.accepted,
        'token': token,
        'acceptedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> decline(Appointment a) {
    return _col.doc(a.id).update(<String, dynamic>{
      'status': AppointmentStatus.declined,
    });
  }

  Future<void> cancel(Appointment a) {
    return _col.doc(a.id).update(<String, dynamic>{
      'status': AppointmentStatus.cancelled,
    });
  }
}
