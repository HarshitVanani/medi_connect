import 'package:cloud_firestore/cloud_firestore.dart';

import 'transcript_model.dart';

class TranscriptRepository {
  TranscriptRepository._();
  static final TranscriptRepository instance = TranscriptRepository._();

  final CollectionReference<Map<String, dynamic>> _col =
      FirebaseFirestore.instance.collection('transcripts');

  /// Save or overwrite the transcript for one appointment.
  Future<void> save(Transcript t) =>
      _col.doc(t.appointmentId).set(t.toMap());

  /// Watch all transcripts for a patient, newest first.
  /// No orderBy: where + orderBy on different fields needs a composite index,
  /// and without it the stream fails silently (transcripts never appeared in
  /// the Care Plan). Sorted in Dart instead.
  Stream<List<Transcript>> watchForPatient(String uid) => _col
      .where('patientUid', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map((d) => Transcript.fromDoc(d)).toList()
        ..sort((a, b) => (b.savedAt ?? DateTime(0))
            .compareTo(a.savedAt ?? DateTime(0))));

  /// Get one transcript (may return null).
  Future<Transcript?> get(String appointmentId) async {
    final doc = await _col.doc(appointmentId).get();
    if (!doc.exists) return null;
    return Transcript.fromDoc(doc);
  }
}
