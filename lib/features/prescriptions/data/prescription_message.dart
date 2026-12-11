import '../../../core/utils/date_utils.dart';
import '../../../core/utils/name_utils.dart';
import 'prescription.dart';

/// The prescription written out as a WhatsApp text message.
/// Sent automatically when the doctor finishes the consultation.
String prescriptionWhatsAppText(Prescription p) {
  final StringBuffer b = StringBuffer()
    ..writeln('Hello ${p.patientName},')
    ..writeln()
    ..writeln('Your consultation with ${withDr(p.doctorName)}'
        '${p.doctorSpeciality.isNotEmpty ? ' (${p.doctorSpeciality})' : ''} '
        'on ${prettyDate(p.date)} is complete.');

  if (p.diagnosis.trim().isNotEmpty) {
    b
      ..writeln()
      ..writeln('*Diagnosis:* ${p.diagnosis.trim()}');
  }

  b
    ..writeln()
    ..writeln('*Prescription*${p.rxCode.isNotEmpty ? ' (${p.rxCode})' : ''}');
  for (int i = 0; i < p.items.length; i++) {
    final PrescriptionItem it = p.items[i];
    b.writeln('${i + 1}. ${it.displayName} — ${it.directions}');
    if (it.notes.trim().isNotEmpty) b.writeln('   ${it.notes.trim()}');
  }
  b.writeln('(1-0-1 = morning - afternoon - night)');

  if (p.advice.trim().isNotEmpty) {
    b
      ..writeln()
      ..writeln('*Advice:* ${p.advice.trim()}');
  }
  if (p.followUpDate.isNotEmpty) {
    b
      ..writeln()
      ..writeln('*Re-checkup:* ${prettyDate(p.followUpDate)}, ${prettyTime(p.followUpTime)}');
  }

  b
    ..writeln()
    ..writeln('Please take your medicines exactly as prescribed. '
        'Contact the clinic if you feel worse.')
    ..writeln(p.validUntil.isNotEmpty
        ? 'Valid until ${prettyDate(p.validUntil)}. The PDF has a QR code your pharmacist can scan to check it.'
        : '')
    ..writeln('Your prescription is also saved in the MediConnect app → Care Plan.')
    ..writeln()
    ..write('— Sent via MediConnect');
  return b.toString();
}
