import 'package:cloud_firestore/cloud_firestore.dart';

import 'prescription.dart';

/// A doctor's saved set of medicines + advice ("Viral fever", "Acidity"…),
/// added to a prescription with one tap. Collection: rxTemplates/{id}.
class RxTemplate {
  final String id;
  final String doctorUid;
  final String name;
  final List<PrescriptionItem> items;
  final String advice;
  final int uses;

  const RxTemplate({
    required this.id,
    required this.doctorUid,
    required this.name,
    required this.items,
    required this.advice,
    this.uses = 0,
  });

  factory RxTemplate.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    final Object? raw = d['items'];
    return RxTemplate(
      id: doc.id,
      doctorUid: (d['doctorUid'] as String?) ?? '',
      name: (d['name'] as String?) ?? '',
      advice: (d['advice'] as String?) ?? '',
      uses: (d['uses'] as num?)?.toInt() ?? 0,
      items: raw is List
          ? raw.map((Object? e) => PrescriptionItem.fromMap(Map<String, dynamic>.from(e! as Map))).toList()
          : <PrescriptionItem>[],
    );
  }
}

class RxTemplateRepository {
  RxTemplateRepository._();
  static final RxTemplateRepository instance = RxTemplateRepository._();

  final CollectionReference<Map<String, dynamic>> _col =
      FirebaseFirestore.instance.collection('rxTemplates');

  /// This doctor's templates, most used first.
  Stream<List<RxTemplate>> watchMine(String doctorUid) {
    return _col.where('doctorUid', isEqualTo: doctorUid).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> s) {
        final List<RxTemplate> list = s.docs.map(RxTemplate.fromDoc).toList();
        list.sort((RxTemplate a, RxTemplate b) {
          final int byUse = b.uses.compareTo(a.uses);
          return byUse != 0 ? byUse : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        return list;
      },
    );
  }

  Future<void> save({
    required String doctorUid,
    required String name,
    required List<PrescriptionItem> items,
    required String advice,
  }) {
    return _col.add(<String, dynamic>{
      'doctorUid': doctorUid,
      'name': name,
      'items': items.map((PrescriptionItem i) => i.toMap()).toList(),
      'advice': advice,
      'uses': 0,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markUsed(String id) =>
      _col.doc(id).update(<String, dynamic>{'uses': FieldValue.increment(1)});

  Future<void> delete(String id) => _col.doc(id).delete();
}
