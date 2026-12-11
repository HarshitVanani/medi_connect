import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentStatus {
  AppointmentStatus._();

  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String examining = 'examining';
  static const String completed = 'completed';
  static const String cancelled = 'cancelled';
  static const String declined = 'declined';
  /// Doctor marked patient as no-show during 2-min timer.
  /// Patient must re-book to get a new appointment.
  static const String noShow = 'no_show';

  /// Statuses where the patient still holds a place in today's queue.
  static const List<String> active = [pending, accepted, examining];
}

class VisitType {
  VisitType._();

  static const String inPerson = 'in_person';
  static const String video = 'video';
}

/// One booking request (collection: appointments/{id}).
class Appointment {
  final String id;
  final String patientUid;
  final String doctorUid;
  final String doctorName;
  final String doctorSpeciality;
  final String patientName;
  final String contact;
  final String address;
  final String city;
  final String pincode;
  final String issue;
  final bool previousVisit;
  final String previousDoctor;
  final String date; // yyyy-MM-dd
  final String status;
  final String visitType; // in_person or video
  final int? patientAge; // years
  final String patientSex; // Male / Female / Other ('' = not given)
  final double? patientWeightKg; // optional (asked for children)
  final int? token;
  final String? noShowReason;
  final String? recheckOf; // original appointment ID if this is an auto-booked re-checkup
  final String? recheckTime; // HH:mm the doctor set for the re-checkup
  final int? bookingNo; // order the request arrived in (server-numbered, per doctor per day)
  final String? declineReason;
  final bool priority; // doctor gave emergency priority
  final String? priorityReason;
  final List<String> urgentSigns; // warning signs the patient reported
  final String? urgentReview; // 'prioritized' | 'not_urgent' | null (not reviewed)
  final DateTime? acceptedAt;
  final DateTime? priorityAt;
  final DateTime? createdAt;
  final DateTime? startedAt; // when the doctor called the patient in
  final DateTime? completedAt; // when the consultation finished
  final DateTime? calledAt; // when "Start Next" was tapped (2-min timer start)

  const Appointment({
    required this.id,
    required this.patientUid,
    required this.doctorUid,
    required this.doctorName,
    required this.doctorSpeciality,
    required this.patientName,
    required this.contact,
    required this.address,
    required this.city,
    required this.pincode,
    required this.issue,
    required this.previousVisit,
    required this.previousDoctor,
    required this.date,
    required this.status,
    this.visitType = VisitType.inPerson,
    this.patientAge,
    this.patientSex = '',
    this.patientWeightKg,
    this.token,
    this.noShowReason,
    this.recheckOf,
    this.recheckTime,
    this.bookingNo,
    this.declineReason,
    this.priority = false,
    this.priorityReason,
    this.urgentSigns = const <String>[],
    this.urgentReview,
    this.acceptedAt,
    this.priorityAt,
    this.createdAt,
    this.startedAt,
    this.completedAt,
    this.calledAt,
  });

  static DateTime? _time(Object? v) => v is Timestamp ? v.toDate() : null;

  factory Appointment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return Appointment(
      id: doc.id,
      patientUid: (d['patientUid'] as String?) ?? '',
      doctorUid: (d['doctorUid'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      doctorSpeciality: (d['doctorSpeciality'] as String?) ?? '',
      patientName: (d['patientName'] as String?) ?? '',
      contact: (d['contact'] as String?) ?? '',
      address: (d['address'] as String?) ?? '',
      city: (d['city'] as String?) ?? '',
      pincode: (d['pincode'] as String?) ?? '',
      issue: (d['issue'] as String?) ?? '',
      previousVisit: (d['previousVisit'] as bool?) ?? false,
      previousDoctor: (d['previousDoctor'] as String?) ?? '',
      date: (d['date'] as String?) ?? '',
      status: (d['status'] as String?) ?? AppointmentStatus.pending,
      visitType: (d['visitType'] as String?) ?? VisitType.inPerson,
      patientAge: (d['patientAge'] as num?)?.toInt(),
      patientSex: (d['patientSex'] as String?) ?? '',
      patientWeightKg: (d['patientWeightKg'] as num?)?.toDouble(),
      token: (d['token'] as num?)?.toInt(),
      noShowReason: d['noShowReason'] as String?,
      recheckOf: d['recheckOf'] as String?,
      recheckTime: d['recheckTime'] as String?,
      bookingNo: (d['bookingNo'] as num?)?.toInt(),
      declineReason: d['declineReason'] as String?,
      priority: d['priority'] == true,
      priorityReason: d['priorityReason'] as String?,
      urgentSigns: ((d['urgentSigns'] as List<dynamic>?) ?? <dynamic>[])
          .whereType<String>()
          .toList(),
      urgentReview: d['urgentReview'] as String?,
      acceptedAt: _time(d['acceptedAt']),
      priorityAt: _time(d['priorityAt']),
      createdAt: _time(d['createdAt']),
      startedAt: _time(d['startedAt']),
      completedAt: _time(d['completedAt']),
      calledAt: _time(d['calledAt']),
    );
  }

  /// Fields written when a patient books (status is always pending).
  Map<String, dynamic> toCreateMap() {
    return <String, dynamic>{
      'patientUid': patientUid,
      'doctorUid': doctorUid,
      'doctorName': doctorName,
      'doctorSpeciality': doctorSpeciality,
      'patientName': patientName,
      'contact': contact,
      'address': address,
      'city': city,
      'pincode': pincode,
      'issue': issue,
      'previousVisit': previousVisit,
      'previousDoctor': previousDoctor,
      'date': date,
      'status': AppointmentStatus.pending,
      'visitType': visitType,
      if (patientAge != null) 'patientAge': patientAge,
      if (patientSex.isNotEmpty) 'patientSex': patientSex,
      if (patientWeightKg != null) 'patientWeightKg': patientWeightKg,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  bool get isVideo => visitType == VisitType.video;

  /// An auto-booked re-checkup: confirmed, holds a time slot, gets its token
  /// at that time (after patients who booked before it).
  bool get isRecheck => recheckOf != null;

  /// Confirmed re-checkup still waiting for its token number.
  bool get isReservedRecheck =>
      isRecheck && status == AppointmentStatus.accepted && token == null;

  /// The re-checkup's reserved moment (date + doctor's time; 10:00 AM default).
  DateTime? get slotAt {
    if (!isRecheck) return null;
    final DateTime? d = DateTime.tryParse(date);
    if (d == null) return null;
    final List<String> p = (recheckTime ?? '').split(':');
    final int h = p.length == 2 ? (int.tryParse(p[0]) ?? 10) : 10;
    final int m = p.length == 2 ? (int.tryParse(p[1]) ?? 0) : 0;
    return DateTime(d.year, d.month, d.day, h, m);
  }

  /// Patient reported warning signs that the doctor hasn't reviewed yet.
  bool get urgentPending => urgentSigns.isNotEmpty && urgentReview == null;

  /// Arrival order: booking number first, then server time (older requests
  /// made before booking numbers existed).
  static int byArrival(Appointment a, Appointment b) {
    final int? x = a.bookingNo, y = b.bookingNo;
    if (x != null && y != null && x != y) return x.compareTo(y);
    return a.sortTime.compareTo(b.sortTime);
  }

  bool get isActive => AppointmentStatus.active.contains(status);

  /// Short human-friendly appointment number, e.g. "A-7F3K2Q".
  String get code {
    final int n = id.length < 6 ? id.length : 6;
    return 'A-${id.substring(0, n).toUpperCase()}';
  }

  /// Booking time; while the server timestamp is pending we use "now".
  DateTime get sortTime => createdAt ?? DateTime.now();
}

/// Average consultation length in minutes, from the doctor's recent finished
/// consultations (default 10 when there is no data yet). Pass [finishing] to
/// include the consultation that is being finished right now.
int averageConsultMinutes(List<Appointment> all, {Appointment? finishing}) {
  final List<Appointment> done = all
      .where((Appointment a) => a.startedAt != null && a.completedAt != null)
      .toList()
    ..sort(
      (Appointment a, Appointment b) => b.completedAt!.compareTo(a.completedAt!),
    );

  final List<double> minutes = <double>[];
  for (final Appointment a in done.take(20)) {
    final double m = a.completedAt!.difference(a.startedAt!).inSeconds / 60.0;
    if (m >= 0.3 && m <= 60) minutes.add(m);
  }

  final DateTime? startedNow = finishing?.startedAt;
  if (startedNow != null) {
    final double m = DateTime.now().difference(startedNow).inSeconds / 60.0;
    if (m >= 0.3 && m <= 60) minutes.add(m);
  }

  if (minutes.isEmpty) return 10;
  final double avg = minutes.reduce((double x, double y) => x + y) / minutes.length;
  final int rounded = avg.round();
  if (rounded < 1) return 1;
  if (rounded > 60) return 60;
  return rounded;
}
