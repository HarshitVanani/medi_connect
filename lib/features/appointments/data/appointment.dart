import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentStatus {
  AppointmentStatus._();

  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String examining = 'examining';
  static const String completed = 'completed';
  static const String cancelled = 'cancelled';
  static const String declined = 'declined';

  /// Statuses where the patient still holds a place in today's queue.
  static const List<String> active = [pending, accepted, examining];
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
  final int? token;
  final DateTime? createdAt;
  final DateTime? startedAt; // when the doctor called the patient in
  final DateTime? completedAt; // when the consultation finished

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
    this.token,
    this.createdAt,
    this.startedAt,
    this.completedAt,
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
      token: (d['token'] as num?)?.toInt(),
      createdAt: _time(d['createdAt']),
      startedAt: _time(d['startedAt']),
      completedAt: _time(d['completedAt']),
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
      'createdAt': FieldValue.serverTimestamp(),
    };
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
