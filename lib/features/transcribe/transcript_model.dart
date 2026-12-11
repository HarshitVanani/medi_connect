import 'package:cloud_firestore/cloud_firestore.dart';

/// A saved conversation transcript linked to one appointment.
/// Stored in Firestore: transcripts/{appointmentId}
class Transcript {
  final String appointmentId;
  final String patientUid;
  final String doctorUid;
  final String doctorName;
  final String doctorSpeciality;
  final String patientName;
  final String date; // yyyy-MM-dd
  final String text; // full transcript text
  final DateTime? savedAt;

  const Transcript({
    required this.appointmentId,
    required this.patientUid,
    required this.doctorUid,
    required this.doctorName,
    required this.doctorSpeciality,
    required this.patientName,
    required this.date,
    required this.text,
    this.savedAt,
  });

  factory Transcript.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? {};
    return Transcript(
      appointmentId: doc.id,
      patientUid: (d['patientUid'] as String?) ?? '',
      doctorUid: (d['doctorUid'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      doctorSpeciality: (d['doctorSpeciality'] as String?) ?? '',
      patientName: (d['patientName'] as String?) ?? '',
      date: (d['date'] as String?) ?? '',
      text: (d['text'] as String?) ?? '',
      savedAt: d['savedAt'] is Timestamp
          ? (d['savedAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'patientUid': patientUid,
        'doctorUid': doctorUid,
        'doctorName': doctorName,
        'doctorSpeciality': doctorSpeciality,
        'patientName': patientName,
        'date': date,
        'text': text,
        'savedAt': FieldValue.serverTimestamp(),
      };
}
