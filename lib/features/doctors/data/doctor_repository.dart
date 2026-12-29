import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'doctor.dart';

class DoctorRepository {
  DoctorRepository._();
  static final DoctorRepository instance = DoctorRepository._();

  final CollectionReference<Map<String, dynamic>> _col =
      FirebaseFirestore.instance.collection('doctors');

  /// doctors/{uid}/private/signature: readable by that doctor only.
  DocumentReference<Map<String, dynamic>> _signatureRef(String uid) =>
      _col.doc(uid).collection('private').doc('signature');

  /// All doctors (fine for a small app; we add server-side search later).
  Stream<List<Doctor>> watchAll() {
    return _col.limit(200).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> s) =>
              s.docs.map(Doctor.fromDoc).toList(),
        );
  }

  Stream<Doctor?> watchOne(String uid) {
    return _col.doc(uid).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) =>
              d.exists ? Doctor.fromDoc(d) : null,
        );
  }

  /// Saves the public profile and, separately, the private signature.
  Future<void> save(String uid, Doctor doctor) async {
    final WriteBatch b = FirebaseFirestore.instance.batch();
    b.set(_col.doc(uid), doctor.toMap());
    if (doctor.signaturePng.isNotEmpty) {
      b.set(_signatureRef(uid), <String, dynamic>{
        'png': doctor.signaturePng,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await b.commit();
  }

  /// The doctor's own signature ('' if none or not allowed to read it).
  Future<String> signature(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d = await _signatureRef(uid).get();
      return (d.data()?['png'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Older profiles kept the signature on the public doc. Moves it to the
  /// private doc and removes it from the public one. Safe to call every time
  /// the doctor opens the app.
  Future<void> migrateSignature(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> pub = await _col.doc(uid).get();
      final String png = (pub.data()?['signaturePng'] as String?) ?? '';
      if (!pub.exists || !(pub.data()?.containsKey('signaturePng') ?? false)) return;
      final WriteBatch b = FirebaseFirestore.instance.batch();
      if (png.isNotEmpty) {
        b.set(_signatureRef(uid), <String, dynamic>{
          'png': png,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      b.update(_col.doc(uid), <String, dynamic>{'signaturePng': FieldValue.delete()});
      await b.commit();
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (signature migration): $e');
    }
  }

  /// Account deletion: the private signature goes before the profile.
  Future<void> deletePrivate(String uid) async {
    try {
      await _signatureRef(uid).delete();
    } catch (_) {}
  }
}
