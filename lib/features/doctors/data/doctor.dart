import 'package:cloud_firestore/cloud_firestore.dart';

/// A doctor's public professional profile (collection: doctors/{uid}).
class Doctor {
  final String uid;
  final String name;
  final String speciality;
  final String city;
  final String clinicAddress;
  final String phone;
  final String degrees;
  final String college;
  final String about;
  final int experienceYears;

  const Doctor({
    required this.uid,
    required this.name,
    required this.speciality,
    required this.city,
    required this.clinicAddress,
    required this.phone,
    required this.degrees,
    required this.college,
    required this.about,
    required this.experienceYears,
  });

  factory Doctor.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return Doctor(
      uid: doc.id,
      name: (d['name'] as String?) ?? '',
      speciality: (d['speciality'] as String?) ?? '',
      city: (d['city'] as String?) ?? '',
      clinicAddress: (d['clinicAddress'] as String?) ?? '',
      phone: (d['phone'] as String?) ?? '',
      degrees: (d['degrees'] as String?) ?? '',
      college: (d['college'] as String?) ?? '',
      about: (d['about'] as String?) ?? '',
      experienceYears: (d['experienceYears'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'name': name,
      'speciality': speciality,
      'city': city,
      'clinicAddress': clinicAddress,
      'phone': phone,
      'degrees': degrees,
      'college': college,
      'about': about,
      'experienceYears': experienceYears,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// "Dr. Name" without doubling the prefix if the doctor already typed it.
  String get displayName {
    final String n = name.trim();
    if (RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(n)) return n;
    return 'Dr. $n';
  }

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
}
