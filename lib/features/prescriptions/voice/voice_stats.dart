import 'package:cloud_firestore/cloud_firestore.dart';

/// Real-world accuracy of voice-to-prescription: every medicine line that
/// was filled by voice and then added counts once; if the doctor changed a
/// field before adding, that field counts as a miss. Collection: voiceStats/{uid}.
class VoiceStats {
  final int lines;
  final int linesUnchanged;
  final int fields;
  final int fieldsChanged;

  const VoiceStats({this.lines = 0, this.linesUnchanged = 0, this.fields = 0, this.fieldsChanged = 0});

  double get lineAccuracy => lines == 0 ? 0 : linesUnchanged / lines;
  double get fieldAccuracy => fields == 0 ? 0 : (fields - fieldsChanged) / fields;

  static DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance.collection('voiceStats').doc(uid);

  static Stream<VoiceStats> watch(String uid) => _doc(uid).snapshots().map(
        (DocumentSnapshot<Map<String, dynamic>> s) {
          final Map<String, dynamic> d = s.data() ?? <String, dynamic>{};
          int n(String k) => (d[k] as num?)?.toInt() ?? 0;
          return VoiceStats(
            lines: n('lines'),
            linesUnchanged: n('linesUnchanged'),
            fields: n('fields'),
            fieldsChanged: n('fieldsChanged'),
          );
        },
      );

  /// Records one line added after voice filled it. Never blocks the doctor.
  static Future<void> record(String uid, {required int fields, required int changed}) async {
    try {
      await _doc(uid).set(<String, dynamic>{
        'lines': FieldValue.increment(1),
        'linesUnchanged': FieldValue.increment(changed == 0 ? 1 : 0),
        'fields': FieldValue.increment(fields),
        'fieldsChanged': FieldValue.increment(changed),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}
