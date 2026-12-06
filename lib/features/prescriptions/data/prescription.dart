import 'package:cloud_firestore/cloud_firestore.dart';

/// One medicine line on a prescription.
class PrescriptionItem {
  final String name;
  final String form;
  final String strength;
  final String frequency; // e.g. 1-0-1 (morning-afternoon-night)
  final int durationDays; // 0 means ongoing / as needed
  final String timing; // e.g. After food
  final String notes;

  const PrescriptionItem({
    required this.name,
    required this.form,
    required this.strength,
    required this.frequency,
    required this.durationDays,
    required this.timing,
    required this.notes,
  });

  factory PrescriptionItem.fromMap(Map<String, dynamic> m) {
    return PrescriptionItem(
      name: (m['name'] as String?) ?? '',
      form: (m['form'] as String?) ?? '',
      strength: (m['strength'] as String?) ?? '',
      frequency: (m['frequency'] as String?) ?? '',
      durationDays: (m['durationDays'] as num?)?.toInt() ?? 0,
      timing: (m['timing'] as String?) ?? '',
      notes: (m['notes'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'name': name,
      'form': form,
      'strength': strength,
      'frequency': frequency,
      'durationDays': durationDays,
      'timing': timing,
      'notes': notes,
    };
  }

  static String _prefix(String form) {
    switch (form) {
      case 'Tablet':
        return 'Tab';
      case 'Capsule':
        return 'Cap';
      case 'Syrup':
        return 'Syp';
      case 'Drops':
        return 'Drops';
      case 'Cream':
        return 'Cream';
      case 'Ointment':
        return 'Oint';
      case 'Gel':
        return 'Gel';
      case 'Inhaler':
        return 'Inh';
      case 'Sachet':
        return 'Sachet';
      case 'Lotion':
        return 'Lotion';
      case 'Solution':
        return 'Soln';
      case 'Mouthwash':
        return 'Mouthwash';
      default:
        return '';
    }
  }

  /// "Tab Paracetamol 500 mg"
  String get displayName {
    return <String>[_prefix(form), name, strength]
        .where((String s) => s.isNotEmpty)
        .join(' ');
  }

  String get durationLabel {
    if (durationDays <= 0) return 'Ongoing';
    return '$durationDays ${durationDays == 1 ? 'day' : 'days'}';
  }

  /// "1-0-1 · 5 days · After food"
  String get directions {
    return <String>[frequency, durationLabel, timing]
        .where((String s) => s.isNotEmpty)
        .join(' · ');
  }
}

/// A doctor's prescription for one appointment
/// (collection: prescriptions/{appointmentId}).
class Prescription {
  final String appointmentId;
  final String doctorUid;
  final String patientUid;
  final String doctorName;
  final String doctorSpeciality;
  final String patientName;
  final String date; // yyyy-MM-dd of the visit
  final String diagnosis;
  final String advice;
  final String followUpDate; // yyyy-MM-dd or empty
  final List<PrescriptionItem> items;
  final DateTime? updatedAt;

  const Prescription({
    required this.appointmentId,
    required this.doctorUid,
    required this.patientUid,
    required this.doctorName,
    required this.doctorSpeciality,
    required this.patientName,
    required this.date,
    required this.diagnosis,
    required this.advice,
    required this.followUpDate,
    required this.items,
    this.updatedAt,
  });

  factory Prescription.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    final Object? rawItems = d['items'];
    final Object? ts = d['updatedAt'];
    return Prescription(
      appointmentId: doc.id,
      doctorUid: (d['doctorUid'] as String?) ?? '',
      patientUid: (d['patientUid'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      doctorSpeciality: (d['doctorSpeciality'] as String?) ?? '',
      patientName: (d['patientName'] as String?) ?? '',
      date: (d['date'] as String?) ?? '',
      diagnosis: (d['diagnosis'] as String?) ?? '',
      advice: (d['advice'] as String?) ?? '',
      followUpDate: (d['followUpDate'] as String?) ?? '',
      items: rawItems is List
          ? rawItems
              .map(
                (Object? e) => PrescriptionItem.fromMap(
                  Map<String, dynamic>.from(e! as Map),
                ),
              )
              .toList()
          : <PrescriptionItem>[],
      updatedAt: ts is Timestamp ? ts.toDate() : null,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'appointmentId': appointmentId,
      'doctorUid': doctorUid,
      'patientUid': patientUid,
      'doctorName': doctorName,
      'doctorSpeciality': doctorSpeciality,
      'patientName': patientName,
      'date': date,
      'diagnosis': diagnosis,
      'advice': advice,
      'followUpDate': followUpDate,
      'items': items.map((PrescriptionItem i) => i.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
