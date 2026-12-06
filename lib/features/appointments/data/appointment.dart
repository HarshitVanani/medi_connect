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
  });

  factory Appointment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    final Object? ts = d['createdAt'];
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
      createdAt: ts is Timestamp ? ts.toDate() : null,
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
