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

  /// Per doctor, per day: how many requests have arrived (booking numbers).
  DocumentReference<Map<String, dynamic>> _counterRef(
    String doctorUid,
    String date,
  ) {
    return _db.collection('bookingCounters').doc('${doctorUid}_$date');
  }

  /// Creates an appointment with the next booking number for that doctor and
  /// day, in one transaction. The number and the server time decide the
  /// order of the queue — the doctor cannot change it.
  Future<void> createWithBookingNo(Map<String, dynamic> data) async {
    final String doctorUid = data['doctorUid'] as String;
    final String date = data['date'] as String;
    final DocumentReference<Map<String, dynamic>> counter =
        _counterRef(doctorUid, date);
    final DocumentReference<Map<String, dynamic>> newDoc = _col.doc();
    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> c = await tx.get(counter);
      final int next = ((c.data()?['last'] as num?)?.toInt() ?? 0) + 1;
      tx.set(counter, <String, dynamic>{
        'doctorUid': doctorUid,
        'date': date,
        'last': next,
      });
      tx.set(newDoc, <String, dynamic>{
        ...data,
        'bookingNo': next,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Auto-booked re-checkup: confirmed straight away (status accepted, no
  /// token yet). Its token is given by its time slot — see _acceptTx and
  /// assignRecheckTokens.
  Future<void> createRecheck(Map<String, dynamic> data) {
    return _col.add(<String, dynamic>{
      ...data,
      'status': AppointmentStatus.accepted,
      'confirmedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Gives token numbers to confirmed re-checkups (in slot order) that are
  /// due now. Returns how many were numbered.
  Future<int> assignRecheckTokens(List<Appointment> rechecks) async {
    if (rechecks.isEmpty) return 0;
    final Appointment first = rechecks.first;
    final DocumentReference<Map<String, dynamic>> queueRef =
        _queueRef(first.doctorUid, first.date);
    int n = 0;
    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> queueSnap =
          await tx.get(queueRef);
      final List<DocumentSnapshot<Map<String, dynamic>>> snaps =
          <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final Appointment r in rechecks) {
        snaps.add(await tx.get(_col.doc(r.id)));
      }
      int last = (queueSnap.data()?['lastToken'] as num?)?.toInt() ?? 0;
      for (final DocumentSnapshot<Map<String, dynamic>> s in snaps) {
        final Map<String, dynamic>? d = s.data();
        if (d == null ||
            d['status'] != AppointmentStatus.accepted ||
            d['token'] != null) {
          continue;
        }
        last++;
        n++;
        tx.update(s.reference, <String, dynamic>{
          'token': last,
          'tokenAt': FieldValue.serverTimestamp(),
        });
      }
      tx.set(queueRef, <String, dynamic>{
        'doctorUid': first.doctorUid,
        'date': first.date,
        'lastToken': last,
      }, SetOptions(merge: true));
    });
    return n;
  }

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

  /// Patient sends a booking request (status pending, no token yet).
  /// Token is assigned later when the doctor accepts it into the queue.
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
    await createWithBookingNo(a.toCreateMap());
  }

  /// Doctor accepts a pending request and assigns the next token number.
  /// Token order is strictly first-come-first-served: the doctor can NEVER
  /// choose which patient to accept first — requests are shown oldest first
  /// and Accept adds them to the queue in arrival order.
  /// Accepts [a] only if it is the oldest waiting request ([pendingInOrder]
  /// is today's pending list sorted by arrival). Token = arrival order.
  Future<void> accept(
    Appointment a, {
    required List<Appointment> pendingInOrder,
    List<Appointment> reservedRechecks = const <Appointment>[],
  }) async {
    if (pendingInOrder.isNotEmpty && pendingInOrder.first.id != a.id) {
      final Appointment first = pendingInOrder.first;
      throw AppException(
        'Requests are accepted in the order they arrived. '
        'Please accept request #${first.bookingNo ?? '-'} (${first.patientName}) first.',
      );
    }
    await _acceptTx(a, reservedRechecks: reservedRechecks);
  }

  /// Accepts every waiting request, oldest first.
  Future<int> acceptAllInOrder(
    List<Appointment> pendingInOrder, {
    List<Appointment> reservedRechecks = const <Appointment>[],
  }) async {
    int n = 0;
    for (final Appointment a in pendingInOrder) {
      await _acceptTx(a, reservedRechecks: reservedRechecks);
      n++;
    }
    return n;
  }

  /// Re-checkups whose reserved time is BEFORE this request was booked:
  /// they must get their token first.
  static List<Appointment> _rechecksBefore(
      Appointment a, List<Appointment> reserved) {
    final DateTime booked = a.createdAt ?? DateTime.now();
    final List<Appointment> list = reserved
        .where((Appointment r) =>
            r.slotAt != null && r.slotAt!.isBefore(booked))
        .toList()
      ..sort((Appointment x, Appointment y) => x.slotAt!.compareTo(y.slotAt!));
    return list;
  }

  Future<void> _acceptTx(
    Appointment a, {
    String? priorityReason,
    List<Appointment> reservedRechecks = const <Appointment>[],
  }) async {
    final DocumentReference<Map<String, dynamic>> apptRef = _col.doc(a.id);
    final DocumentReference<Map<String, dynamic>> queueRef =
        _queueRef(a.doctorUid, a.date);
    // Emergency priority skips the time-slot rule; normal accepts don't.
    final List<Appointment> before = priorityReason != null
        ? const <Appointment>[]
        : _rechecksBefore(a, reservedRechecks);

    await _db.runTransaction((Transaction tx) async {
      // Reads first.
      final DocumentSnapshot<Map<String, dynamic>> apptSnap =
          await tx.get(apptRef);
      if (apptSnap.data()?['status'] != AppointmentStatus.pending) {
        throw const AppException('This request was already handled.');
      }
      final DocumentSnapshot<Map<String, dynamic>> queueSnap =
          await tx.get(queueRef);
      final List<DocumentSnapshot<Map<String, dynamic>>> recheckSnaps =
          <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final Appointment r in before) {
        recheckSnaps.add(await tx.get(_col.doc(r.id)));
      }

      final Map<String, dynamic> q = queueSnap.data() ?? <String, dynamic>{};
      int last = (q['lastToken'] as num?)?.toInt() ?? 0;

      // Re-checkups reserved before this booking time get their tokens first.
      for (final DocumentSnapshot<Map<String, dynamic>> s in recheckSnaps) {
        final Map<String, dynamic>? d = s.data();
        if (d == null ||
            d['status'] != AppointmentStatus.accepted ||
            d['token'] != null) {
          continue;
        }
        last++;
        tx.update(s.reference, <String, dynamic>{
          'token': last,
          'tokenAt': FieldValue.serverTimestamp(),
        });
      }
      final int token = last + 1;

      tx.set(queueRef, <String, dynamic>{
        'doctorUid': a.doctorUid,
        'date': a.date,
        'lastToken': token,
        'nowServing': (q['nowServing'] as num?)?.toInt() ?? 0,
        'servedUpTo': (q['servedUpTo'] as num?)?.toInt() ?? 0,
        'avgMinutes': (q['avgMinutes'] as num?)?.toInt() ?? 10,
        if (a.bookingNo != null)
          'handledNos': FieldValue.arrayUnion(<int>[a.bookingNo!]),
      }, SetOptions(merge: true));
      tx.update(apptRef, <String, dynamic>{
        'status': AppointmentStatus.accepted,
        'token': token,
        'acceptedAt': FieldValue.serverTimestamp(),
        if (priorityReason != null) ...<String, dynamic>{
          'priority': true,
          'priorityReason': priorityReason,
          'priorityAt': FieldValue.serverTimestamp(),
          'urgentReview': 'prioritized',
        },
      });
      if (priorityReason != null) {
        tx.set(queueRef, <String, dynamic>{
          'priorityCount': FieldValue.increment(1),
        }, SetOptions(merge: true));
      }
    });
  }

  /// Emergency priority: the patient goes to the front of the queue.
  /// Needs a reason; it is recorded and waiting patients see that an urgent
  /// case was seen first (no names).
  Future<void> prioritize(Appointment a, String reason) async {
    if (a.status == AppointmentStatus.pending) {
      await _acceptTx(a, priorityReason: reason);
      return;
    }
    if (a.status != AppointmentStatus.accepted) {
      throw const AppException('Only waiting patients can be given priority.');
    }
    final WriteBatch b = _db.batch();
    b.update(_col.doc(a.id), <String, dynamic>{
      'priority': true,
      'priorityReason': reason,
      'priorityAt': FieldValue.serverTimestamp(),
      'urgentReview': 'prioritized',
    });
    b.set(_queueRef(a.doctorUid, a.date), <String, dynamic>{
      'doctorUid': a.doctorUid,
      'date': a.date,
      'priorityCount': FieldValue.increment(1),
    }, SetOptions(merge: true));
    await b.commit();
  }

  /// Doctor reviewed the patient's urgent flag: not urgent, keeps their place.
  Future<void> markNotUrgent(Appointment a) {
    return _col.doc(a.id).update(<String, dynamic>{
      'urgentReview': 'not_urgent',
      'urgentReviewedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Patient reports warning signs (the doctor decides what happens).
  Future<void> flagUrgent(Appointment a, List<String> signs) {
    return _col.doc(a.id).update(<String, dynamic>{
      'urgentSigns': signs,
      'urgentAt': FieldValue.serverTimestamp(),
    });
  }

  /// Doctor calls the next patient in. Sets status → examining and records
  /// [calledAt] so the 2-min no-show timer can start.
  /// Finishes [current] consultation (if any) first.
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
          // calledAt starts the 2-min no-show countdown on doctor's screen.
          'calledAt': FieldValue.serverTimestamp(),
        });
        // Read the token from the database: a re-checkup may have just
        // been numbered in this same tap.
        nowServing = (nextSnap?.data()?['token'] as num?)?.toInt() ?? next.token ?? 0;
        // Emergency-priority tokens jump the line, so they must not move
        // servedUpTo (that would make earlier patients look already served).
        if (!next.priority && nowServing > servedUpTo) servedUpTo = nowServing;
      }

      tx.set(queueRef, <String, dynamic>{
        'doctorUid': doctorUid,
        'date': date,
        'lastToken': lastToken,
        'nowServing': nowServing,
        'servedUpTo': servedUpTo,
        'avgMinutes': avgMinutes,
      }, SetOptions(merge: true));
    });
  }

  /// Doctor marks the current patient as no-show (must re-book).
  /// Status → no_show, slot is freed, next patient can be called.
  Future<void> markNoShow({
    required Appointment appointment,
    required String reason,
    required String doctorUid,
    required String date,
    required int avgMinutes,
  }) async {
    final DocumentReference<Map<String, dynamic>> apptRef =
        _col.doc(appointment.id);
    final DocumentReference<Map<String, dynamic>> queueRef =
        _queueRef(doctorUid, date);

    await _db.runTransaction((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> apptSnap =
          await tx.get(apptRef);
      final DocumentSnapshot<Map<String, dynamic>> queueSnap =
          await tx.get(queueRef);

      if (apptSnap.data()?['status'] != AppointmentStatus.examining) {
        throw const AppException('This appointment is no longer active.');
      }

      final Map<String, dynamic> q = queueSnap.data() ?? <String, dynamic>{};

      tx.update(apptRef, <String, dynamic>{
        'status': AppointmentStatus.noShow,
        'noShowReason': reason,
        'noShowAt': FieldValue.serverTimestamp(),
      });

      // Clear the room — nobody is being served now.
      tx.set(queueRef, <String, dynamic>{
        'doctorUid': doctorUid,
        'date': date,
        'lastToken': (q['lastToken'] as num?)?.toInt() ?? 0,
        'nowServing': 0,
        'servedUpTo': (q['servedUpTo'] as num?)?.toInt() ?? 0,
        'avgMinutes': avgMinutes,
      }, SetOptions(merge: true));
    });
  }

  Future<void> decline(Appointment a, String reason) async {
    final WriteBatch b = _db.batch();
    b.update(_col.doc(a.id), <String, dynamic>{
      'status': AppointmentStatus.declined,
      'declineReason': reason,
      'declinedAt': FieldValue.serverTimestamp(),
    });
    if (a.bookingNo != null) {
      b.set(_queueRef(a.doctorUid, a.date), <String, dynamic>{
        'doctorUid': a.doctorUid,
        'date': a.date,
        'handledNos': FieldValue.arrayUnion(<int>[a.bookingNo!]),
      }, SetOptions(merge: true));
    }
    await b.commit();
  }

  Future<void> cancel(Appointment a) {
    return _col.doc(a.id).update(<String, dynamic>{
      'status': AppointmentStatus.cancelled,
    });
  }
}
