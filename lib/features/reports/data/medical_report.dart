import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../xray/xray_result.dart';
import 'lab_value.dart';

/// Kinds of medical report a patient or doctor can add.
class ReportType {
  ReportType._();

  static const String lab = 'lab';
  static const String xray = 'xray';
  static const String scan = 'scan';
  static const String ecg = 'ecg';
  static const String discharge = 'discharge';
  static const String other = 'other';

  static const List<String> all = <String>[lab, xray, scan, ecg, discharge, other];

  static String label(String t) {
    switch (t) {
      case lab:
        return 'Lab test';
      case xray:
        return 'X-ray';
      case scan:
        return 'CT / MRI / Ultrasound';
      case ecg:
        return 'ECG';
      case discharge:
        return 'Discharge summary';
      default:
        return 'Other';
    }
  }

  static IconData icon(String t) {
    switch (t) {
      case lab:
        return Icons.science_outlined;
      case xray:
        return Icons.airline_seat_flat_angled_outlined;
      case scan:
        return Icons.blur_circular_outlined;
      case ecg:
        return Icons.monitor_heart_outlined;
      case discharge:
        return Icons.local_hospital_outlined;
      default:
        return Icons.description_outlined;
    }
  }
}

class ReportStatus {
  ReportStatus._();

  static const String awaiting = 'awaiting_review';
  static const String reviewed = 'reviewed';
  /// Patient's own saved document, not shared with any doctor.
  static const String saved = 'saved';
}

/// A medical report (collection: reports/{id}); its page images live in
/// reports/{id}/pages/{n} so each Firestore document stays small.
class MedicalReport {
  final String id;
  final String patientUid;
  final String doctorUid;
  final String appointmentId;
  final String patientName;
  final String doctorName;
  final String title;
  final String type;
  final String reportDate; // yyyy-MM-dd (date on the report)
  final int pageCount;
  final String uploadedBy; // 'patient' | 'doctor'
  final String uploaderUid;
  final String thumbB64; // small preview JPEG
  final String status;
  final String doctorNote;
  final String sourceId; // the first upload this is a copy of (itself if original)
  final List<LabValue> labValues; // read by the app, checked by the doctor
  final XrayAiResult? xrayAi; // X-ray AI reading (doctor decides if the patient sees it)
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  const MedicalReport({
    required this.id,
    required this.patientUid,
    required this.doctorUid,
    required this.appointmentId,
    required this.patientName,
    required this.doctorName,
    required this.title,
    required this.type,
    required this.reportDate,
    required this.pageCount,
    required this.uploadedBy,
    required this.uploaderUid,
    required this.thumbB64,
    required this.status,
    required this.doctorNote,
    this.sourceId = '',
    this.labValues = const <LabValue>[],
    this.xrayAi,
    this.createdAt,
    this.reviewedAt,
  });

  bool get isReviewed => status == ReportStatus.reviewed;

  /// Only in the patient's documents (no appointment, no doctor).
  bool get isPrivate => appointmentId.isEmpty;

  /// Copies shared to different doctors share the same group.
  String get group => sourceId.isEmpty ? id : sourceId;

  bool get hasLabValues => labValues.isNotEmpty;

  /// Lab or other text reports can be read by the app (not X-rays / scans).
  bool get canReadValues =>
      type == ReportType.lab || type == ReportType.other || type == ReportType.discharge;

  MedicalReport reviewedWith(String note) => _copy(
        status: ReportStatus.reviewed,
        doctorNote: note,
        reviewedAt: DateTime.now(),
      );

  MedicalReport withLab(List<LabValue> values) => _copy(labValues: values);

  MedicalReport withXray(XrayAiResult r) => _copy(xrayAi: r);

  bool get canRunXrayAi => type == ReportType.xray;

  MedicalReport _copy({
    String? status,
    String? doctorNote,
    DateTime? reviewedAt,
    List<LabValue>? labValues,
    XrayAiResult? xrayAi,
  }) =>
      MedicalReport(
        id: id,
        patientUid: patientUid,
        doctorUid: doctorUid,
        appointmentId: appointmentId,
        patientName: patientName,
        doctorName: doctorName,
        title: title,
        type: type,
        reportDate: reportDate,
        pageCount: pageCount,
        uploadedBy: uploadedBy,
        uploaderUid: uploaderUid,
        thumbB64: thumbB64,
        status: status ?? this.status,
        doctorNote: doctorNote ?? this.doctorNote,
        sourceId: sourceId,
        labValues: labValues ?? this.labValues,
        xrayAi: xrayAi ?? this.xrayAi,
        createdAt: createdAt,
        reviewedAt: reviewedAt ?? this.reviewedAt,
      );

  static DateTime? _t(Object? v) => v is Timestamp ? v.toDate() : null;

  factory MedicalReport.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return MedicalReport(
      id: doc.id,
      patientUid: (d['patientUid'] as String?) ?? '',
      doctorUid: (d['doctorUid'] as String?) ?? '',
      appointmentId: (d['appointmentId'] as String?) ?? '',
      patientName: (d['patientName'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      title: (d['title'] as String?) ?? '',
      type: (d['type'] as String?) ?? ReportType.other,
      reportDate: (d['reportDate'] as String?) ?? '',
      pageCount: (d['pageCount'] as num?)?.toInt() ?? 0,
      uploadedBy: (d['uploadedBy'] as String?) ?? 'patient',
      uploaderUid: (d['uploaderUid'] as String?) ?? '',
      thumbB64: (d['thumb'] as String?) ?? '',
      status: (d['status'] as String?) ?? ReportStatus.awaiting,
      doctorNote: (d['doctorNote'] as String?) ?? '',
      sourceId: (d['sourceId'] as String?) ?? '',
      labValues: ((d['labValues'] as List<dynamic>?) ?? <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> m) => LabValue.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      xrayAi: XrayAiResult.fromMap(d['xrayAi']),
      createdAt: _t(d['createdAt']),
      reviewedAt: _t(d['reviewedAt']),
    );
  }
}
