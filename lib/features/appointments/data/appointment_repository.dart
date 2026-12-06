import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import 'appointment.dart';
import 'queue_state.dart';

class AppointmentRepository {
  AppointmentRepository._();
  static final AppointmentRepository instance = AppointmentRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('appointments');

  DocumentReference<Map<String, dynamic>> _queueRef(
    String doctorUid,
    String date,
  ) {
    return _db.collection('queues').doc('${doctorUid}_$date');
  }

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

  /// Live state of a doctor's queue for a given day.
  Stream<QueueState> watchQueue(String doctorUid, String date) {
    return _queueRef(doctorUid, date).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) =>
              d.exists ? QueueState.fromDoc(d) : QueueState.empty,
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
        _queueRef(a.doctorUid, a.date);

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

      tx.set(queueRef, <String, dynamic>{
        'doctorUid': a.doctorUid,
        'date': a.date,
        'lastToken': token,
        'nowServing': (q['nowServing'] as num?)?.toInt() ?? 0,
        'servedUpTo': (q['servedUpTo'] as num?)?.toInt() ?? 0,
        'avgMinutes': (q['avgMinutes'] as num?)?.toInt() ?? 10,
      });
      tx.update(apptRef, <String, dynamic>{
        'status': AppointmentStatus.accepted,
        'token': token,
        'acceptedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Doctor moves the queue: finishes [current] (if any) and, when [next] is
  /// given, calls that patient in. Also refreshes the average consultation time.
  Future<void> advanceQueue({
    required String doctorUid,
    required String date,
    required int avgMinutes,
    Appointment? current,
    Appointment? next,
  }) async {
    final DocumentReference<Map<String, dynamic>> queueRef =
        _queueRef(doctorUid, date);

    await _db.runTransaction((Transaction tx) async {
      // All reads first.
      DocumentSnapshot<Map<String, dynamic>>? currentSnap;
      DocumentSnapshot<Map<String, dynamic>>? nextSnap;
      if (current != null) currentSnap = await tx.get(_col.doc(current.id));
      if (next != null) nextSnap = await tx.get(_col.doc(next.id));
      final DocumentSnapshot<Map<String, dynamic>> queueSnap =
          await tx.get(queueRef);

      if (next != null &&
          nextSnap?.data()?['status'] != AppointmentStatus.accepted) {
        throw const AppException(
          'That patient is no longer in the queue. The list has been refreshed.',
        );
      }

      final Map<String, dynamic> q = queueSnap.data() ?? <String, dynamic>{};
      final int lastToken = (q['lastToken'] as num?)?.toInt() ?? 0;
      int servedUpTo = (q['servedUpTo'] as num?)?.toInt() ?? 0;
      int nowServing = 0;

      // Then the writes.
      if (current != null &&
          currentSnap?.data()?['status'] == AppointmentStatus.examining) {
        tx.update(_col.doc(current.id), <String, dynamic>{
          'status': AppointmentStatus.completed,
          'completedAt': FieldValue.serverTimestamp(),
        });
      }
      if (next != null) {
        tx.update(_col.doc(next.id), <String, dynamic>{
          'status': AppointmentStatus.examining,
          'startedAt': FieldValue.serverTimestamp(),
        });
        nowServing = next.token ?? 0;
        if (nowServing > servedUpTo) servedUpTo = nowServing;
      }

      tx.set(queueRef, <String, dynamic>{
        'doctorUid': doctorUid,
        'date': date,
        'lastToken': lastToken,
        'nowServing': nowServing,
        'servedUpTo': servedUpTo,
        'avgMinutes': avgMinutes,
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
