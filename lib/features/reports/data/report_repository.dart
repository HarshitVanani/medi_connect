import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/date_utils.dart';
import '../../appointments/data/appointment.dart';
import '../../xray/xray_result.dart';
import 'lab_value.dart';
import 'medical_report.dart';
import 'report_images.dart';

class ReportRepository {
  ReportRepository._();
  static final ReportRepository instance = ReportRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('reports');

  /// Saves a report and its page images in one batch.
  ///
  /// With an [appointment] it is shared with that visit's doctor.
  /// Without one it is the patient's own saved document ([patientUid] and
  /// [patientName] are then required).
  Future<void> add({
    Appointment? appointment,
    String? patientUid,
    String? patientName,
    required List<Uint8List> pages, // already compressed JPEGs
    required String title,
    required String type,
    required String reportDate,
    required String uploaderUid,
    required bool byDoctor,
  }) async {
    if (pages.isEmpty) throw Exception('No pages to save.');
    final DocumentReference<Map<String, dynamic>> ref = _col.doc();
    final Uint8List thumb = await ReportImages.thumbnail(pages.first);
    final WriteBatch b = _db.batch();
    b.set(ref, <String, dynamic>{
      'patientUid': appointment?.patientUid ?? patientUid ?? uploaderUid,
      'doctorUid': appointment?.doctorUid ?? '',
      'appointmentId': appointment?.id ?? '',
      'patientName': appointment?.patientName ?? patientName ?? '',
      'doctorName': appointment?.doctorName ?? '',
      'title': title,
      'type': type,
      'reportDate': reportDate.isEmpty ? todayKey() : reportDate,
      'pageCount': pages.length,
      'uploadedBy': byDoctor ? 'doctor' : 'patient',
      'uploaderUid': uploaderUid,
      'thumb': base64Encode(thumb),
      'sourceId': ref.id,
      // A report the doctor adds is already seen by them.
      'status': appointment == null
          ? ReportStatus.saved
          : byDoctor
              ? ReportStatus.reviewed
              : ReportStatus.awaiting,
      'doctorNote': '',
      'createdAt': FieldValue.serverTimestamp(),
      if (byDoctor) 'reviewedAt': FieldValue.serverTimestamp(),
    });
    for (int i = 0; i < pages.length; i++) {
      b.set(ref.collection('pages').doc('$i'), <String, dynamic>{
        'n': i,
        'data': base64Encode(pages[i]),
      });
    }
    await b.commit();
  }

  /// Shares one of the patient's saved documents with an appointment's
  /// doctor: a copy (same pages) linked to that visit.
  Future<void> shareSaved(MedicalReport src, Appointment appointment) async {
    final QuerySnapshot<Map<String, dynamic>> s =
        await _col.doc(src.id).collection('pages').get();
    if (s.docs.isEmpty) throw Exception('This document has no pages.');
    final DocumentReference<Map<String, dynamic>> ref = _col.doc();
    final WriteBatch b = _db.batch();
    b.set(ref, <String, dynamic>{
      'patientUid': appointment.patientUid,
      'doctorUid': appointment.doctorUid,
      'appointmentId': appointment.id,
      'patientName': appointment.patientName,
      'doctorName': appointment.doctorName,
      'title': src.title,
      'type': src.type,
      'reportDate': src.reportDate,
      'pageCount': s.docs.length,
      'uploadedBy': 'patient',
      'uploaderUid': appointment.patientUid,
      'thumb': src.thumbB64,
      'sourceId': src.group,
      'status': ReportStatus.awaiting,
      'doctorNote': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in s.docs) {
      b.set(ref.collection('pages').doc(d.id), d.data());
    }
    await b.commit();
  }

  Stream<List<MedicalReport>> watchForPatient(String uid) => _col
      .where('patientUid', isEqualTo: uid)
      .snapshots()
      .map((QuerySnapshot<Map<String, dynamic>> s) =>
          s.docs.map(MedicalReport.fromDoc).toList()..sort(_newestFirst));

  Stream<List<MedicalReport>> watchForDoctor(String uid) => _col
      .where('doctorUid', isEqualTo: uid)
      .snapshots()
      .map((QuerySnapshot<Map<String, dynamic>> s) =>
          s.docs.map(MedicalReport.fromDoc).toList()..sort(_newestFirst));

  static int _newestFirst(MedicalReport a, MedicalReport b) =>
      (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now());

  Future<List<Uint8List>> pages(String reportId) async {
    final QuerySnapshot<Map<String, dynamic>> s =
        await _col.doc(reportId).collection('pages').get();
    final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs = s.docs
      ..sort((a, b) => ((a.data()['n'] as num?) ?? 0).compareTo((b.data()['n'] as num?) ?? 0));
    return docs
        .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
            base64Decode((d.data()['data'] as String?) ?? ''))
        .toList();
  }

  /// Doctor reviewed the report and (optionally) wrote a note for the patient.
  Future<void> review(String reportId, String note) => _col.doc(reportId).update(
        <String, dynamic>{
          'status': ReportStatus.reviewed,
          'doctorNote': note.trim(),
          'reviewedAt': FieldValue.serverTimestamp(),
        },
      );

  /// Doctor approved the values the app read from the report.
  Future<void> saveLabValues(String reportId, List<LabValue> values) =>
      _col.doc(reportId).update(<String, dynamic>{
        'labValues': values.map((LabValue v) => v.toMap()).toList(),
        'labReadAt': FieldValue.serverTimestamp(),
      });

  /// Doctor saved the X-ray AI reading (approved or private).
  Future<void> saveXrayAi(String reportId, XrayAiResult r) =>
      _col.doc(reportId).update(<String, dynamic>{
        'xrayAi': r.toMap(),
        'xrayAiAt': FieldValue.serverTimestamp(),
      });

  /// Deletes reports (and their pages). Only whoever uploaded them can.
  Future<void> deleteAll(Iterable<MedicalReport> reports) async {
    for (final MedicalReport r in reports) {
      final QuerySnapshot<Map<String, dynamic>> s =
          await _col.doc(r.id).collection('pages').get();
      final WriteBatch b = _db.batch();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in s.docs) {
        b.delete(d.reference);
      }
      b.delete(_col.doc(r.id));
      await b.commit();
    }
  }
}
