import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/data/medicine_rules.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/name_utils.dart';
import '../../doctors/data/doctor.dart';
import '../../doctors/data/doctor_repository.dart';
import '../../video/video_call.dart';
import '../data/prescription.dart';
import '../data/rx_issue.dart';
import 'whatsapp_file_sender.dart';

/// Builds the printable A4 prescription receipt.
///
/// Layout: red letterhead (doctor, degrees, clinic, phone) → patient / date /
/// appointment strip → diagnosis → Rx table → advice + follow-up →
/// signature line → footer.
class PrescriptionPdf {
  PrescriptionPdf._();

  static final PdfColor _red = PdfColor.fromInt(0xFFD4403A);
  static final PdfColor _ink = PdfColor.fromInt(0xFF2A1F1D);
  static final PdfColor _muted = PdfColor.fromInt(0xFF7A6A66);
  static final PdfColor _cream = PdfColor.fromInt(0xFFFFF7F0);
  static final PdfColor _line = PdfColor.fromInt(0xFFF2E1D6);

  /// Safe file name, e.g. MediConnect_Prescription_2026-12-07_ABC123.pdf
  static String fileName(Prescription p) {
    final String id = p.appointmentId.length > 6
        ? p.appointmentId.substring(0, 6).toUpperCase()
        : p.appointmentId.toUpperCase();
    return 'MediConnect_Prescription_${p.date}_$id.pdf';
  }

  /// Poppins for English + Noto fallbacks so Hindi / Gujarati text (e.g.
  /// dictated diagnosis) shows. Fonts are downloaded once and cached by the
  /// printing package. If there is no internet, the built-in font is used.
  static Future<pw.ThemeData> _theme() async {
    try {
      final pw.Font regular = await PdfGoogleFonts.poppinsRegular();
      final pw.Font medium = await PdfGoogleFonts.poppinsMedium();
      final pw.Font bold = await PdfGoogleFonts.poppinsSemiBold();
      final List<pw.Font> fallback = <pw.Font>[];
      try {
        fallback.add(await PdfGoogleFonts.notoSansDevanagariRegular());
        fallback.add(await PdfGoogleFonts.notoSansGujaratiRegular());
      } catch (e) {
        debugPrint('MEDICONNECT PDF: Indian-language fonts not loaded: $e');
      }
      return pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        italic: medium,
        fontFallback: fallback,
      );
    } catch (e) {
      debugPrint('MEDICONNECT PDF: using built-in font: $e');
      return pw.ThemeData.base();
    }
  }

  static Future<Doctor?> _doctor(String uid) async {
    try {
      return await DoctorRepository.instance
          .watchOne(uid)
          .first
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('MEDICONNECT PDF: doctor profile not loaded: $e');
      return null;
    }
  }

  static pw.MemoryImage? _signatureImage(String b64) {
    if (b64.isEmpty) return null;
    try {
      return pw.MemoryImage(base64Decode(b64));
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> build(Prescription p) async {
    final pw.ThemeData theme = await _theme();
    final Doctor? d = await _doctor(p.doctorUid);
    final pw.Document doc = pw.Document(
      title: 'Prescription - ${p.patientName}',
      author: withDr(p.doctorName),
      creator: 'MediConnect',
      theme: theme,
    );

    final String regNo = p.doctorRegNo.isNotEmpty ? p.doctorRegNo : (d?.regNo ?? '');
    String sigB64 = p.doctorSignature;
    if (sigB64.isEmpty) sigB64 = d?.signaturePng ?? ''; // profiles saved before the move
    if (sigB64.isEmpty) sigB64 = await DoctorRepository.instance.signature(p.doctorUid); // doctor only
    final pw.MemoryImage? signature = _signatureImage(sigB64);
    final String patientInfo = <String>[
      p.patientName,
      if (p.patientAge != null) '${p.patientAge} y',
      if (p.patientSex.isNotEmpty) p.patientSex,
      if (p.patientWeightKg != null)
        '${p.patientWeightKg!.toStringAsFixed(p.patientWeightKg! % 1 == 0 ? 0 : 1)} kg',
    ].join(' · ');
    final String apptShort = p.appointmentId.length > 6
        ? p.appointmentId.substring(0, 6).toUpperCase()
        : p.appointmentId.toUpperCase();

    pw.Widget label(String s) => pw.Text(
          s,
          style: pw.TextStyle(fontSize: 8.5, color: _muted),
        );
    pw.Widget value(String s) => pw.Text(
          s.isEmpty ? '-' : s,
          style: pw.TextStyle(
            fontSize: 10.5,
            color: _ink,
            fontWeight: pw.FontWeight.bold,
          ),
        );
    pw.Widget heading(String s) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
          child: pw.Text(
            s,
            style: pw.TextStyle(
              fontSize: 11,
              color: _red,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        );
    pw.Widget cell(String s, {bool head = false, pw.TextAlign? align}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Text(
            s,
            textAlign: align,
            style: pw.TextStyle(
              fontSize: head ? 8.5 : 10,
              color: head ? _muted : _ink,
              fontWeight: head ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        );

    final List<String> clinicBits = <String>[
      if (d != null && d.clinicAddress.isNotEmpty) d.clinicAddress,
      if (d != null && d.city.isNotEmpty && !d.clinicAddress.contains(d.city))
        d.city,
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 36),
        footer: (pw.Context ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _line, width: 1)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated by MediConnect · Take medicines only as prescribed. '
                'Contact your doctor if you feel worse.',
                style: pw.TextStyle(fontSize: 7.5, color: _muted),
              ),
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 7.5, color: _muted),
              ),
            ],
          ),
        ),
        build: (pw.Context ctx) => <pw.Widget>[
          // ── Letterhead ────────────────────────────────────────────────
          pw.Container(
            padding: const pw.EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: pw.BoxDecoration(
              color: _red,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        withDr(p.doctorName),
                        style: pw.TextStyle(
                          fontSize: 18,
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        <String>[
                          if (d != null && d.degrees.isNotEmpty) d.degrees,
                          if (p.doctorSpeciality.isNotEmpty) p.doctorSpeciality,
                          if (d != null && d.experienceYears > 0)
                            '${d.experienceYears} yrs experience',
                        ].join(' · '),
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.white,
                        ),
                      ),
                      if (regNo.isNotEmpty)
                        pw.Text(
                          'Reg. No. $regNo',
                          style: pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      if (clinicBits.isNotEmpty) ...[
                        pw.SizedBox(height: 6),
                        pw.Text(
                          clinicBits.join(', '),
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.white,
                          ),
                        ),
                      ],
                      if (d != null && d.phone.isNotEmpty)
                        pw.Text(
                          'Reception: ${d.phone}',
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.white,
                          ),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'MediConnect',
                      style: pw.TextStyle(
                        fontSize: 12,
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Prescription',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // ── Patient strip ────────────────────────────────────────────
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _cream,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _line),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [label('Patient'), value(patientInfo)],
                  ),
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [label('Date'), value(prettyDate(p.date))],
                  ),
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      label('Rx No.'),
                      value(p.rxCode.isNotEmpty ? p.rxCode : apptShort),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Diagnosis ────────────────────────────────────────────────
          heading('Diagnosis / clinical notes'),
          pw.Text(
            p.diagnosis.isEmpty ? '-' : p.diagnosis,
            style: pw.TextStyle(fontSize: 10.5, color: _ink, lineSpacing: 2),
          ),

          // ── Rx table ─────────────────────────────────────────────────
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
            child: pw.Text(
              'Rx',
              style: pw.TextStyle(
                fontSize: 20,
                color: _red,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          if (p.items.isEmpty)
            pw.Text('No medications prescribed.',
                style: pw.TextStyle(fontSize: 10, color: _muted))
          else
            pw.Table(
              columnWidths: const <int, pw.TableColumnWidth>{
                0: pw.FixedColumnWidth(22),
                1: pw.FlexColumnWidth(3.2),
                2: pw.FlexColumnWidth(1.3),
                3: pw.FlexColumnWidth(1.3),
                4: pw.FlexColumnWidth(1.7),
              },
              border: pw.TableBorder(
                horizontalInside: pw.BorderSide(color: _line, width: 0.8),
                bottom: pw.BorderSide(color: _line, width: 0.8),
                top: pw.BorderSide(color: _ink, width: 1),
              ),
              children: <pw.TableRow>[
                pw.TableRow(
                  children: <pw.Widget>[
                    cell('#', head: true),
                    cell('Medicine', head: true),
                    cell('Dose', head: true),
                    cell('Duration', head: true),
                    cell('When', head: true),
                  ],
                ),
                ...p.items.asMap().entries.map(
                  (MapEntry<int, PrescriptionItem> e) => pw.TableRow(
                    verticalAlignment: pw.TableCellVerticalAlignment.top,
                    children: <pw.Widget>[
                      cell('${e.key + 1}'),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6, vertical: 7),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Expanded(
                                  child: pw.Text(
                                    e.value.displayName,
                                    style: pw.TextStyle(
                                      fontSize: 10.5,
                                      color: _ink,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ),
                                if (rxTag(e.value.name, e.value.form).isNotEmpty)
                                  pw.Container(
                                    margin: const pw.EdgeInsets.only(left: 4),
                                    padding: const pw.EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 1),
                                    decoration: pw.BoxDecoration(
                                      border: pw.Border.all(color: _red, width: 0.7),
                                      borderRadius: pw.BorderRadius.circular(3),
                                    ),
                                    child: pw.Text(
                                      rxTag(e.value.name, e.value.form),
                                      style: pw.TextStyle(
                                        fontSize: 7,
                                        color: _red,
                                        fontWeight: pw.FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (e.value.notes.isNotEmpty)
                              pw.Text(
                                e.value.notes,
                                style:
                                    pw.TextStyle(fontSize: 9, color: _muted),
                              ),
                          ],
                        ),
                      ),
                      cell(e.value.frequency.isEmpty ? '-' : e.value.frequency),
                      cell(e.value.durationLabel),
                      cell(e.value.timing.isEmpty ? '-' : e.value.timing),
                    ],
                  ),
                ),
              ],
            ),
          pw.SizedBox(height: 5),
          pw.Text(
            'Dose 1-0-1 = morning - afternoon - night.   Rx = prescription-only medicine.   '
            'H1 = Schedule H1 (pharmacy keeps a record of the sale).',
            style: pw.TextStyle(fontSize: 8, color: _muted),
          ),

          // ── Advice / follow-up ───────────────────────────────────────
          if (p.advice.isNotEmpty) ...[
            heading('Advice'),
            pw.Text(
              p.advice,
              style: pw.TextStyle(fontSize: 10.5, color: _ink, lineSpacing: 2),
            ),
          ],
          if (p.followUpDate.isNotEmpty) ...[
            heading('Follow-up'),
            pw.Text(
              'Follow-up visit on ${prettyDate(p.followUpDate)} at ${prettyTime(p.followUpTime)}.',
              style: pw.TextStyle(fontSize: 10.5, color: _ink),
            ),
          ],

          // ── Verification QR + validity + signature ─────────────────────
          pw.SizedBox(height: 22),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              if (p.rxCode.isNotEmpty)
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _line),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Row(
                    children: [
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: RxIssue.verifyUrl(p.rxCode),
                        width: 74,
                        height: 74,
                        color: _ink,
                      ),
                      pw.SizedBox(width: 8),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('Pharmacist: scan to verify',
                              style: pw.TextStyle(
                                  fontSize: 8.5, color: _ink, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 2),
                          pw.Text(p.rxCode,
                              style: pw.TextStyle(
                                  fontSize: 11, color: _red, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 2),
                          pw.Text(
                              p.validUntil.isNotEmpty
                                  ? 'Valid until ${prettyDate(p.validUntil)}'
                                  : '',
                              style: pw.TextStyle(fontSize: 8.5, color: _ink)),
                          pw.SizedBox(height: 2),
                          pw.Text('mediconnect-4d773.web.app/verify',
                              style: pw.TextStyle(fontSize: 7, color: _muted)),
                        ],
                      ),
                    ],
                  ),
                ),
              pw.Spacer(),
              pw.Container(
                width: 170,
                child: pw.Column(
                  children: [
                    if (signature != null)
                      pw.Container(
                        height: 46,
                        alignment: pw.Alignment.bottomCenter,
                        child: pw.Image(signature, fit: pw.BoxFit.contain),
                      )
                    else
                      pw.SizedBox(height: 30),
                    pw.Container(
                      width: 170,
                      padding: const pw.EdgeInsets.only(top: 6),
                      decoration: pw.BoxDecoration(
                        border: pw.Border(top: pw.BorderSide(color: _ink, width: 0.8)),
                      ),
                      child: pw.Column(
                        children: [
                          pw.Text(
                            withDr(p.doctorName),
                            style: pw.TextStyle(
                              fontSize: 10,
                              color: _ink,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          if (regNo.isNotEmpty)
                            pw.Text('Reg. No. $regNo',
                                style: pw.TextStyle(fontSize: 8, color: _ink)),
                          pw.Text(
                            'Digitally issued via MediConnect',
                            style: pw.TextStyle(fontSize: 8, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// The automated message that goes with the PDF on WhatsApp.
  static String patientMessage(Prescription p) {
    final int n = p.items.length;
    final StringBuffer b = StringBuffer()
      ..writeln('Hello ${p.patientName},')
      ..writeln()
      ..writeln('Here is your prescription from ${withDr(p.doctorName)}'
          '${p.doctorSpeciality.isNotEmpty ? ' (${p.doctorSpeciality})' : ''} '
          'for your visit on ${prettyDate(p.date)}.')
      ..writeln()
      ..writeln('💊 Medicines: $n')
      ..writeln('📋 Dose 1-0-1 = morning - afternoon - night');
    if (p.followUpDate.isNotEmpty) {
      b.writeln('📅 Follow-up: ${prettyDate(p.followUpDate)}, ${prettyTime(p.followUpTime)}');
    }
    b
      ..writeln()
      ..writeln('Please take your medicines exactly as prescribed. '
          'Contact the clinic if you feel worse.')
      ..writeln()
      ..write('— Sent via MediConnect');
    return b.toString();
  }

  /// Patient's WhatsApp number = the contact number on the appointment.
  static Future<String> _patientPhone(String appointmentId) async {
    final DocumentSnapshot<Map<String, dynamic>> snap = await FirebaseFirestore
        .instance
        .collection('appointments')
        .doc(appointmentId)
        .get();
    return (snap.data()?['contact'] as String?) ?? '';
  }

  /// Doctor: builds the PDF and opens the PATIENT's WhatsApp chat with the
  /// PDF attached; the doctor taps Send. (WhatsApp drops text that comes with
  /// a shared document; the prescription message is sent separately when the
  /// consultation is finished.)
  static Future<SendResult> sendToPatient(Prescription p, {String? phone}) async {
    final String raw = phone ?? await _patientPhone(p.appointmentId);
    final String digits = VideoCall.waNumber(raw);
    final String message = patientMessage(p);
    if (digits.length < 11) {
      return SendResult(
        note: 'This appointment has no valid phone number.',
        phone: '',
        message: message,
        openedWhatsApp: false,
      );
    }
    final Uint8List bytes = await build(p);
    final bool ok = await WhatsAppFileSender.send(
      bytes: bytes,
      fileName: fileName(p),
      phoneDigits: digits,
      message: message,
    );
    if (ok) {
      return SendResult(
        note: 'Tap Send in WhatsApp, then come back here to send the message.',
        phone: digits,
        message: message,
        openedWhatsApp: true,
      );
    }
    // Fallback: normal share sheet (WhatsApp not installed / Android part missing).
    await Printing.sharePdf(bytes: bytes, filename: fileName(p));
    return SendResult(
      note: 'Could not open WhatsApp directly — choose WhatsApp and the patient from the list.',
      phone: digits,
      message: message,
      openedWhatsApp: false,
    );
  }

  /// Opens the phone's share sheet (WhatsApp, Drive, Files, email…).
  static Future<void> share(Prescription p) async {
    final Uint8List bytes = await build(p);
    await Printing.sharePdf(bytes: bytes, filename: fileName(p));
  }

  /// Opens Android's print / Save-as-PDF preview.
  static Future<void> printOrSave(Prescription p) async {
    final Uint8List bytes = await build(p);
    await Printing.layoutPdf(
      name: fileName(p),
      onLayout: (PdfPageFormat _) async => bytes,
    );
  }
}

/// What happened when the doctor sent a prescription.
class SendResult {
  final String note; // short text for a snackbar
  final String phone; // patient's WhatsApp number (digits) or ''
  final String message; // the automated message
  final bool openedWhatsApp;

  const SendResult({
    required this.note,
    required this.phone,
    required this.message,
    required this.openedWhatsApp,
  });
}
