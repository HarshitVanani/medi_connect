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
  final String openTime; // HH:mm clinic opens ('' = not set)
  final String closeTime; // HH:mm clinic closes
  final String regNo; // MCI / NMC / state council registration number
  /// Base64 PNG drawn by the doctor ('' = none). Only filled for the doctor
  /// themselves (from doctors/{uid}/private/signature) or old profiles.
  final String signaturePng;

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
    this.openTime = '',
    this.closeTime = '',
    this.regNo = '',
    this.signaturePng = '',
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
      openTime: (d['openTime'] as String?) ?? '',
      closeTime: (d['closeTime'] as String?) ?? '',
      regNo: (d['regNo'] as String?) ?? '',
      signaturePng: (d['signaturePng'] as String?) ?? '',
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
      'openTime': openTime,
      'closeTime': closeTime,
      'regNo': regNo,
      // The signature is NOT stored on the public profile (anyone signed in
      // can read it). DoctorRepository.save keeps it in doctors/{uid}/private.
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// "Dr. Name" without doubling the prefix if the doctor already typed it.
  String get displayName {
    final String n = name.trim();
    if (RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(n)) return n;
    return 'Dr. $n';
  }

  bool get hasHours => openTime.isNotEmpty && closeTime.isNotEmpty;

  /// Minutes since midnight for "HH:mm" (null if empty / invalid).
  static int? minutesOf(String hhmm) {
    final List<String> p = hhmm.split(':');
    if (p.length != 2) return null;
    final int? h = int.tryParse(p[0]);
    final int? m = int.tryParse(p[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  /// True if [hhmm] is within clinic hours (always true if hours not set).
  bool isOpenAt(String hhmm) {
    if (!hasHours) return true;
    final int? t = minutesOf(hhmm);
    final int? o = minutesOf(openTime);
    final int? c = minutesOf(closeTime);
    if (t == null || o == null || c == null) return true;
    return t >= o && t < c;
  }

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
}
