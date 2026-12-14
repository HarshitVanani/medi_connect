// Accuracy test for voice-to-prescription (VoiceRxParser).
//
// Run:   flutter test test/voice_rx_parser_test.dart
//
// Each line is what a speech recogniser typed for an Indian doctor's spoken
// prescription line, with the answer the app should fill in. Three sets:
//   • development (190): used while building the parser
//   • held-out 1 (60) and held-out 2 (50): written later, NOT used to tune it,
//     with different wording, recogniser spelling mistakes, and medicines that
//     are not in the catalog (the parser must not guess a wrong medicine).
// The test prints the accuracy per field and fails below 95% of fully
// correct lines on any set. Real-voice accuracy is measured in the app:
// Write prescription → "Dictation check".
import 'package:flutter_test/flutter_test.dart';
import 'package:medi_connect/features/prescriptions/voice/voice_rx_parser.dart';

class _C {
  final String heard;
  final String? name;
  final String? form;
  final String strength;
  final String? frequency;
  final int? days;
  final String? timing;

  const _C(this.heard, this.name, this.form, String? strength, this.frequency, this.days, this.timing)
      : strength = strength ?? '';
}

const List<String> _fields = <String>['name', 'form', 'strength', 'frequency', 'days', 'timing'];

double _score(String label, List<_C> cases) {
  final Map<String, int> ok = <String, int>{for (final String f in _fields) f: 0};
  int full = 0;
  final List<String> misses = <String>[];
  for (final _C c in cases) {
    final VoiceRxResult r = VoiceRxParser.parse(c.heard);
    final Map<String, Object?> got = <String, Object?>{
      'name': r.medicine?.name,
      'form': r.medicine?.form,
      'strength': r.strength,
      'frequency': r.frequency,
      'days': r.days,
      'timing': r.timing,
    };
    final Map<String, Object?> want = <String, Object?>{
      'name': c.name,
      'form': c.form,
      'strength': c.strength,
      'frequency': c.frequency,
      'days': c.days,
      'timing': c.timing,
    };
    bool all = true;
    for (final String f in _fields) {
      if (got[f] == want[f]) {
        ok[f] = ok[f]! + 1;
      } else {
        all = false;
        misses.add('  "${c.heard}"  $f: expected ${want[f]}, got ${got[f]}');
      }
    }
    if (all) full++;
  }
  final int n = cases.length;
  final StringBuffer b = StringBuffer('\n$label ($n lines)\n');
  for (final String f in _fields) {
    b.writeln('  ${f.padRight(10)} ${(ok[f]! * 100 / n).toStringAsFixed(1)}%');
  }
  final int fieldsOk = ok.values.fold(0, (int a, int x) => a + x);
  b.writeln('  ALL FIELDS RIGHT  ${(full * 100 / n).toStringAsFixed(1)}%  ($full/$n)');
  b.writeln('  fields right      ${(fieldsOk * 100 / (n * _fields.length)).toStringAsFixed(1)}%');
  if (misses.isNotEmpty) b.writeln(misses.join('\n'));
  // ignore: avoid_print
  print(b);
  return full / n;
}

void main() {
  test('development set: at least 95% of lines fully right', () {
    expect(_score('Development set', _dev), greaterThanOrEqualTo(0.95));
  });
  test('held-out set 1: at least 95% of lines fully right', () {
    expect(_score('Held-out set 1', _held1), greaterThanOrEqualTo(0.95));
  });
  test('held-out set 2: at least 95% of lines fully right', () {
    expect(_score('Held-out set 2', _held2), greaterThanOrEqualTo(0.95));
  });
  test('never invents a medicine from ordinary sentences', () {
    for (final String s in const <String>[
      'patient has fever since two days',
      'drink plenty of water and rest',
      'review after one week with reports',
      'panic attacks at night',
      'come back tomorrow morning',
    ]) {
      expect(VoiceRxParser.parse(s).medicine, isNull, reason: s);
    }
  });
}

const List<_C> _dev = <_C>[
  _C('paracetamol 650 mg 1 0 1 for 5 days after food', 'Paracetamol', 'Tablet', '650 mg', '1-0-1', 5, 'After food'),
  _C('paracetamol six fifty twice a day for three days after food', 'Paracetamol', 'Tablet', '650 mg', '1-0-1', 3, 'After food'),
  _C('tablet paracetamol 500 three times a day for 5 days', 'Paracetamol', 'Tablet', '500 mg', '1-1-1', 5, null),
  _C('dolo 650 SOS for fever', 'Paracetamol', 'Tablet', '650 mg', 'SOS', null, null),
  _C('crocin 500 mg one one one after meals 3 days', 'Paracetamol', 'Tablet', '500 mg', '1-1-1', 3, 'After food'),
  _C('paracetamol syrup 250 mg per 5 ml three times a day for 3 days', 'Paracetamol', 'Syrup', '250 mg/5 ml', '1-1-1', 3, null),
  _C('calpol drops when needed for fever', 'Paracetamol', 'Drops', '', 'SOS', null, null),
  _C('para cetamol 650 101 five days after food', 'Paracetamol', 'Tablet', '650 mg', '1-0-1', 5, 'After food'),
  _C('ibuprofen 400 mg twice daily after food for 3 days', 'Ibuprofen', 'Tablet', '400 mg', '1-0-1', 3, 'After food'),
  _C('brufen 400 BD after food 5 days', 'Ibuprofen', 'Tablet', '400 mg', '1-0-1', 5, 'After food'),
  _C('combiflam SOS for pain', 'Ibuprofen + Paracetamol', 'Tablet', '', 'SOS', null, null),
  _C('diclofenac 50 mg 1-0-1 after food for 5 days', 'Diclofenac', 'Tablet', '50 mg', '1-0-1', 5, 'After food'),
  _C('voveran gel apply three times a day for 7 days', 'Diclofenac', 'Gel', '', '1-1-1', 7, null),
  _C('aceclofenac 100 mg twice a day after food 5 days', 'Aceclofenac', 'Tablet', '100 mg', '1-0-1', 5, 'After food'),
  _C('zerodol p one zero one for five days after food', 'Aceclofenac + Paracetamol', 'Tablet', '', '1-0-1', 5, 'After food'),
  _C('aceclofenac paracetamol twice daily for 3 days after meals', 'Aceclofenac + Paracetamol', 'Tablet', '', '1-0-1', 3, 'After food'),
  _C('etoricoxib 90 mg once a day after food for 7 days', 'Etoricoxib', 'Tablet', '90 mg', '1-0-0', 7, 'After food'),
  _C('arcoxia 60 once daily 10 days after food', 'Etoricoxib', 'Tablet', '60 mg', '1-0-0', 10, 'After food'),
  _C('thiocolchicoside 4 mg twice a day for 5 days', 'Thiocolchicoside', 'Capsule', '4 mg', '1-0-1', 5, null),
  _C('tizanidine 2 mg at night for 7 days', 'Tizanidine', 'Tablet', '2 mg', '0-0-1', 7, null),
  _C('naproxen 500 mg twice a day after food for 5 days', 'Naproxen', 'Tablet', '500 mg', '1-0-1', 5, 'After food'),
  _C('nimesulide 100 mg 1-0-1 3 days after food', 'Nimesulide', 'Tablet', '100 mg', '1-0-1', 3, 'After food'),
  _C('azithromycin 500 mg once a day for 3 days', 'Azithromycin', 'Tablet', '500 mg', '1-0-0', 3, null),
  _C('azithro mycin 500 1 0 0 for 3 days before food', 'Azithromycin', 'Tablet', '500 mg', '1-0-0', 3, 'Before food'),
  _C('azithral 500 OD for 5 days', 'Azithromycin', 'Tablet', '500 mg', '1-0-0', 5, null),
  _C('azithromycin syrup 200 mg per 5 ml once daily for 3 days', 'Azithromycin', 'Syrup', '200 mg/5 ml', '1-0-0', 3, null),
  _C('amoxicillin 500 mg three times a day for 5 days', 'Amoxicillin', 'Capsule', '500 mg', '1-1-1', 5, null),
  _C('amoxycillin 500 one one one five days after food', 'Amoxicillin', 'Capsule', '500 mg', '1-1-1', 5, 'After food'),
  _C('augmentin 625 twice a day for 5 days after food', 'Amoxicillin + Clavulanic acid', 'Tablet', '625 mg', '1-0-1', 5, 'After food'),
  _C('amoxicillin clavulanic acid 625 mg 1 0 1 for 7 days after food', 'Amoxicillin + Clavulanic acid', 'Tablet', '625 mg', '1-0-1', 7, 'After food'),
  _C('clavam 625 BD 5 days', 'Amoxicillin + Clavulanic acid', 'Tablet', '625 mg', '1-0-1', 5, null),
  _C('cefixime 200 mg twice a day for 7 days after food', 'Cefixime', 'Tablet', '200 mg', '1-0-1', 7, 'After food'),
  _C('taxim o 200 1-0-1 five days', 'Cefixime', 'Tablet', '200 mg', '1-0-1', 5, null),
  _C('cefpodoxime 200 twice a day for 5 days', 'Cefpodoxime', 'Tablet', '200 mg', '1-0-1', 5, null),
  _C('cefuroxime 500 mg twice daily for 7 days after food', 'Cefuroxime', 'Tablet', '500 mg', '1-0-1', 7, 'After food'),
  _C('ciprofloxacin 500 mg 1 0 1 for 5 days', 'Ciprofloxacin', 'Tablet', '500 mg', '1-0-1', 5, null),
  _C('ciplox 500 twice a day 3 days after food', 'Ciprofloxacin', 'Tablet', '500 mg', '1-0-1', 3, 'After food'),
  _C('levofloxacin 500 once a day for 5 days', 'Levofloxacin', 'Tablet', '500 mg', '1-0-0', 5, null),
  _C('ofloxacin 200 mg twice a day for 5 days', 'Ofloxacin', 'Tablet', '200 mg', '1-0-1', 5, null),
  _C('doxycycline 100 mg twice a day for 7 days after food', 'Doxycycline', 'Capsule', '100 mg', '1-0-1', 7, 'After food'),
  _C('metronidazole 400 mg three times a day for 5 days after food', 'Metronidazole', 'Tablet', '400 mg', '1-1-1', 5, 'After food'),
  _C('flagyl 400 TDS 5 days', 'Metronidazole', 'Tablet', '400 mg', '1-1-1', 5, null),
  _C('nitrofurantoin 100 mg twice a day for 5 days', 'Nitrofurantoin', 'Capsule', '100 mg', '1-0-1', 5, null),
  _C('fluconazole 150 mg once a week', 'Fluconazole', 'Tablet', '150 mg', '1-0-0', null, null),
  _C('terbinafine 250 once daily for 14 days', 'Terbinafine', 'Tablet', '250 mg', '1-0-0', 14, null),
  _C('albendazole 400 mg single dose at night', 'Albendazole', 'Tablet', '400 mg', '0-0-1', 1, null),
  _C('ivermectin 12 mg once a day for 1 day', 'Ivermectin', 'Tablet', '12 mg', '1-0-0', 1, null),
  _C('clarithromycin 500 mg twice a day for seven days', 'Clarithromycin', 'Tablet', '500 mg', '1-0-1', 7, null),
  _C('cephalexin 500 three times daily for 5 days', 'Cephalexin', 'Capsule', '500 mg', '1-1-1', 5, null),
  _C('pantoprazole 40 mg once a day before breakfast for 14 days', 'Pantoprazole', 'Tablet', '40 mg', '1-0-0', 14, 'Before food'),
  _C('pan 40 one zero zero empty stomach 10 days', 'Pantoprazole', 'Tablet', '40 mg', '1-0-0', 10, 'Before food'),
  _C('panto prazole 40 OD before food for 1 month', 'Pantoprazole', 'Tablet', '40 mg', '1-0-0', 30, 'Before food'),
  _C('pan d once a day before breakfast for 15 days', 'Pantoprazole + Domperidone', 'Capsule', '', '1-0-0', 15, 'Before food'),
  _C('pantoprazole domperidone 1 0 0 before food for 10 days', 'Pantoprazole + Domperidone', 'Capsule', '', '1-0-0', 10, 'Before food'),
  _C('omeprazole 20 mg twice a day before food for 14 days', 'Omeprazole', 'Capsule', '20 mg', '1-0-1', 14, 'Before food'),
  _C('rabeprazole 20 once daily empty stomach 2 weeks', 'Rabeprazole', 'Tablet', '20 mg', '1-0-0', 14, 'Before food'),
  _C('esomeprazole 40 mg once a day before food for 4 weeks', 'Esomeprazole', 'Tablet', '40 mg', '1-0-0', 28, 'Before food'),
  _C('famotidine 20 mg twice a day for 7 days', 'Famotidine', 'Tablet', '20 mg', '1-0-1', 7, null),
  _C('domperidone 10 mg three times a day before food for 3 days', 'Domperidone', 'Tablet', '10 mg', '1-1-1', 3, 'Before food'),
  _C('ondansetron 4 mg SOS for vomiting', 'Ondansetron', 'Tablet', '4 mg', 'SOS', null, null),
  _C('emeset 4 mg when required', 'Ondansetron', 'Tablet', '4 mg', 'SOS', null, null),
  _C('ondansetron syrup 2 mg per 5 ml SOS', 'Ondansetron', 'Syrup', '2 mg/5 ml', 'SOS', null, null),
  _C('sucralfate syrup three times a day before food for 10 days', 'Sucralfate', 'Syrup', '', '1-1-1', 10, 'Before food'),
  _C('digene syrup after food three times a day', 'Antacid (Aluminium + Magnesium hydroxide)', 'Syrup', '', '1-1-1', null, 'After food'),
  _C('loperamide 2 mg SOS for loose motions', 'Loperamide', 'Capsule', '2 mg', 'SOS', null, null),
  _C('racecadotril 100 mg three times a day for 3 days', 'Racecadotril', 'Capsule', '100 mg', '1-1-1', 3, null),
  _C('ORS sachet after every loose motion', 'Oral rehydration salts (ORS)', 'Sachet', '', 'SOS', null, null),
  _C('electral powder three times a day for 3 days', 'Oral rehydration salts (ORS)', 'Sachet', '', '1-1-1', 3, null),
  _C('lactulose syrup at bedtime for 7 days', 'Lactulose', 'Syrup', '', '0-0-1', 7, 'Bedtime'),
  _C('dulcolax 5 mg at night SOS', 'Bisacodyl', 'Tablet', '5 mg', 'SOS', null, null),
  _C('dicyclomine 20 mg SOS for stomach pain', 'Dicyclomine', 'Tablet', '20 mg', 'SOS', null, null),
  _C('cyclopam three times a day for 3 days', 'Dicyclomine', 'Tablet', '', '1-1-1', 3, null),
  _C('drotaverine 80 mg twice a day for 3 days', 'Drotaverine', 'Tablet', '80 mg', '1-0-1', 3, null),
  _C('isabgol at bedtime with water for 15 days', 'Isabgol (Psyllium husk)', 'Sachet', '', '0-0-1', 15, 'Bedtime'),
  _C('probiotic capsule twice a day for 5 days', 'Probiotic (Lactobacillus)', 'Capsule', '', '1-0-1', 5, null),
  _C('cetirizine 10 mg at night for 5 days', 'Cetirizine', 'Tablet', '10 mg', '0-0-1', 5, null),
  _C('cetirizine 10 0 0 1 for 5 days', 'Cetirizine', 'Tablet', '10 mg', '0-0-1', 5, null),
  _C('cetrizine 10 mg once at bedtime 7 days', 'Cetirizine', 'Tablet', '10 mg', '0-0-1', 7, 'Bedtime'),
  _C('levocetirizine 5 mg at night for 10 days', 'Levocetirizine', 'Tablet', '5 mg', '0-0-1', 10, null),
  _C('levocetrizine 5 0 0 1 5 days', 'Levocetirizine', 'Tablet', '5 mg', '0-0-1', 5, null),
  _C('fexofenadine 120 once a day for 7 days', 'Fexofenadine', 'Tablet', '120 mg', '1-0-0', 7, null),
  _C('allegra 180 once daily for 10 days', 'Fexofenadine', 'Tablet', '180 mg', '1-0-0', 10, null),
  _C('montelukast 10 mg at night for 14 days', 'Montelukast', 'Tablet', '10 mg', '0-0-1', 14, null),
  _C('montair lc at bedtime for 10 days', 'Montelukast + Levocetirizine', 'Tablet', '', '0-0-1', 10, 'Bedtime'),
  _C('montelukast levocetirizine once at night 15 days', 'Montelukast + Levocetirizine', 'Tablet', '', '0-0-1', 15, null),
  _C('salbutamol inhaler 2 puffs SOS', 'Salbutamol', 'Inhaler', '', 'SOS', null, null),
  _C('asthalin inhaler when needed for breathlessness', 'Salbutamol', 'Inhaler', '', 'SOS', null, null),
  _C('budecort inhaler twice a day for 1 month', 'Budesonide', 'Inhaler', '', '1-0-1', 30, null),
  _C('ambroxol syrup three times a day for 5 days', 'Ambroxol', 'Syrup', '', '1-1-1', 5, null),
  _C('ascoril ls syrup 3 times a day for 5 days after food', 'Ambroxol + Levosalbutamol + Guaifenesin', 'Syrup', '', '1-1-1', 5, 'After food'),
  _C('dextromethorphan syrup at bedtime for 5 days', 'Dextromethorphan', 'Syrup', '', '0-0-1', 5, 'Bedtime'),
  _C('prednisolone 10 mg once a day after breakfast for 5 days', 'Prednisolone', 'Tablet', '10 mg', '1-0-0', 5, 'After food'),
  _C('wysolone 20 1 0 0 after food 5 days', 'Prednisolone', 'Tablet', '20 mg', '1-0-0', 5, 'After food'),
  _C('methylprednisolone 8 mg twice a day for 3 days', 'Methylprednisolone', 'Tablet', '8 mg', '1-0-1', 3, null),
  _C('deflazacort 6 mg once daily for 5 days', 'Deflazacort', 'Tablet', '6 mg', '1-0-0', 5, null),
  _C('otrivin nasal drops twice a day for 5 days', 'Xylometazoline', 'Drops', '', '1-0-1', 5, null),
  _C('xylometazoline 0.1% drops three times a day for 3 days', 'Xylometazoline', 'Drops', '0.1%', '1-1-1', 3, null),
  _C('chlorpheniramine 4 mg at night for 3 days', 'Chlorpheniramine', 'Tablet', '4 mg', '0-0-1', 3, null),
  _C('vitamin d3 60000 once a week for 8 weeks', 'Vitamin D3 (Cholecalciferol)', 'Capsule', '60000 IU', '1-0-0', 56, null),
  _C('vitamin d 60000 IU weekly for 2 months', 'Vitamin D3 (Cholecalciferol)', 'Capsule', '60000 IU', '1-0-0', 60, null),
  _C('uprise d3 sixty thousand once a week for 6 weeks', 'Vitamin D3 (Cholecalciferol)', 'Capsule', '60000 IU', '1-0-0', 42, null),
  _C('methylcobalamin 1500 mcg once a day for 1 month', 'Vitamin B12 (Methylcobalamin)', 'Tablet', '1500 mcg', '1-0-0', 30, null),
  _C('vitamin b12 1500 once daily after food 30 days', 'Vitamin B12 (Methylcobalamin)', 'Tablet', '1500 mcg', '1-0-0', 30, 'After food'),
  _C('multivitamin once a day after lunch for 1 month', 'Multivitamin', 'Tablet', '', '0-1-0', 30, 'After food'),
  _C('becosules capsule once daily for 30 days', 'Multivitamin', 'Tablet', '', '1-0-0', 30, null),
  _C('shelcal 500 once a day after dinner for 1 month', 'Calcium + Vitamin D3', 'Tablet', '500 mg + 250 IU', '0-0-1', 30, 'After food'),
  _C('calcium vitamin d3 twice daily after food for 3 months', 'Calcium + Vitamin D3', 'Tablet', '', '1-0-1', 90, 'After food'),
  _C('orofer xt once a day after food for 3 months', 'Ferrous ascorbate + Folic acid', 'Tablet', '', '1-0-0', 90, 'After food'),
  _C('folic acid 5 mg once a day for 1 month', 'Folic acid', 'Tablet', '5 mg', '1-0-0', 30, null),
  _C('vitamin c 500 once daily for 15 days', 'Vitamin C', 'Tablet', '500 mg', '1-0-0', 15, null),
  _C('zinc 20 mg once a day for 14 days', 'Zinc', 'Tablet', '20 mg', '1-0-0', 14, null),
  _C('omega 3 capsule once daily after food for 1 month', 'Omega-3 fatty acids', 'Capsule', '', '1-0-0', 30, 'After food'),
  _C('metformin 500 mg twice a day after food continue', 'Metformin', 'Tablet', '500 mg', '1-0-1', 0, 'After food'),
  _C('metformin 1000 1-0-1 after meals ongoing', 'Metformin', 'Tablet', '1000 mg', '1-0-1', 0, 'After food'),
  _C('glycomet 500 twice daily with food for 1 month', 'Metformin', 'Tablet', '500 mg', '1-0-1', 30, 'With food'),
  _C('glimepiride 1 mg once a day before breakfast for 30 days', 'Glimepiride', 'Tablet', '1 mg', '1-0-0', 30, 'Before food'),
  _C('amaryl 2 mg before breakfast once daily continue', 'Glimepiride', 'Tablet', '2 mg', '1-0-0', 0, 'Before food'),
  _C('glycomet gp 1 once a day before breakfast for 1 month', 'Metformin + Glimepiride', 'Tablet', '500 mg + 1 mg', '1-0-0', 30, 'Before food'),
  _C('gliclazide 80 mg twice a day before food continue', 'Gliclazide', 'Tablet', '80 mg', '1-0-1', 0, 'Before food'),
  _C('sitagliptin 100 mg once daily for 1 month', 'Sitagliptin', 'Tablet', '100 mg', '1-0-0', 30, null),
  _C('vildagliptin 50 twice a day after food 30 days', 'Vildagliptin', 'Tablet', '50 mg', '1-0-1', 30, 'After food'),
  _C('teneligliptin 20 mg once a day continue', 'Teneligliptin', 'Tablet', '20 mg', '1-0-0', 0, null),
  _C('dapagliflozin 10 mg once daily in the morning for 1 month', 'Dapagliflozin', 'Tablet', '10 mg', '1-0-0', 30, null),
  _C('empagliflozin 25 once a day for 30 days', 'Empagliflozin', 'Tablet', '25 mg', '1-0-0', 30, null),
  _C('pioglitazone 15 mg once daily for 1 month', 'Pioglitazone', 'Tablet', '15 mg', '1-0-0', 30, null),
  _C('amlodipine 5 mg once a day in the morning continue', 'Amlodipine', 'Tablet', '5 mg', '1-0-0', 0, null),
  _C('amlodipine 2.5 mg once daily for 30 days', 'Amlodipine', 'Tablet', '2.5 mg', '1-0-0', 30, null),
  _C('amlo dipine two point five once a day for 1 month', 'Amlodipine', 'Tablet', '2.5 mg', '1-0-0', 30, null),
  _C('telmisartan 40 mg once a day continue', 'Telmisartan', 'Tablet', '40 mg', '1-0-0', 0, null),
  _C('telma 40 1 0 0 for 30 days', 'Telmisartan', 'Tablet', '40 mg', '1-0-0', 30, null),
  _C('telma am once daily morning ongoing', 'Telmisartan + Amlodipine', 'Tablet', '', '1-0-0', 0, null),
  _C('losartan 50 mg once a day for 30 days', 'Losartan', 'Tablet', '50 mg', '1-0-0', 30, null),
  _C('olmesartan 20 mg once daily continue', 'Olmesartan', 'Tablet', '20 mg', '1-0-0', 0, null),
  _C('atenolol 50 mg once a day for one month', 'Atenolol', 'Tablet', '50 mg', '1-0-0', 30, null),
  _C('metoprolol 25 mg twice a day for 30 days', 'Metoprolol', 'Tablet', '25 mg', '1-0-1', 30, null),
  _C('atorvastatin 10 mg at night for 3 months', 'Atorvastatin', 'Tablet', '10 mg', '0-0-1', 90, null),
  _C('atorva 20 at bedtime continue', 'Atorvastatin', 'Tablet', '20 mg', '0-0-1', 0, 'Bedtime'),
  _C('rosuvastatin 10 mg once at night for 1 month', 'Rosuvastatin', 'Tablet', '10 mg', '0-0-1', 30, null),
  _C('clopidogrel 75 mg once a day after lunch continue', 'Clopidogrel', 'Tablet', '75 mg', '0-1-0', 0, 'After food'),
  _C('aspirin 75 mg once a day after lunch continue', 'Aspirin', 'Tablet', '75 mg', '0-1-0', 0, 'After food'),
  _C('ecosprin 150 once daily after food for 30 days', 'Aspirin', 'Tablet', '150 mg', '1-0-0', 30, 'After food'),
  _C('furosemide 40 mg once in the morning for 5 days', 'Furosemide', 'Tablet', '40 mg', '1-0-0', 5, null),
  _C('lasix 20 1 0 0 for 3 days', 'Furosemide', 'Tablet', '20 mg', '1-0-0', 3, null),
  _C('thyronorm 50 mcg once daily empty stomach continue', 'Levothyroxine', 'Tablet', '50 mcg', '1-0-0', 0, 'Before food'),
  _C('levothyroxine 25 mcg once a day before breakfast for 2 months', 'Levothyroxine', 'Tablet', '25 mcg', '1-0-0', 60, 'Before food'),
  _C('pregabalin 75 mg at night for 14 days', 'Pregabalin', 'Capsule', '75 mg', '0-0-1', 14, null),
  _C('gabapentin 300 at bedtime for 1 month', 'Gabapentin', 'Capsule', '300 mg', '0-0-1', 30, 'Bedtime'),
  _C('amitriptyline 10 mg at bedtime for 1 month', 'Amitriptyline', 'Tablet', '10 mg', '0-0-1', 30, 'Bedtime'),
  _C('escitalopram 10 mg once a day after breakfast for 1 month', 'Escitalopram', 'Tablet', '10 mg', '1-0-0', 30, 'After food'),
  _C('flunarizine 10 mg at night for 15 days', 'Flunarizine', 'Tablet', '10 mg', '0-0-1', 15, null),
  _C('vertin 16 twice a day for 7 days', 'Betahistine', 'Tablet', '16 mg', '1-0-1', 7, null),
  _C('betahistine 8 mg three times a day for 5 days', 'Betahistine', 'Tablet', '8 mg', '1-1-1', 5, null),
  _C('allopurinol 100 mg once daily after food continue', 'Allopurinol', 'Tablet', '100 mg', '1-0-0', 0, 'After food'),
  _C('colchicine 0.5 mg twice a day for 5 days', 'Colchicine', 'Tablet', '0.5 mg', '1-0-1', 5, null),
  _C('tamsulosin 0.4 mg at bedtime for 1 month', 'Tamsulosin', 'Capsule', '0.4 mg', '0-0-1', 30, 'Bedtime'),
  _C('sumatriptan 50 mg SOS for migraine', 'Sumatriptan', 'Tablet', '50 mg', 'SOS', null, null),
  _C('clotrimazole cream apply twice a day for 2 weeks', 'Clotrimazole', 'Cream', '', '1-0-1', 14, null),
  _C('candid cream twice daily for 14 days', 'Clotrimazole', 'Cream', '', '1-0-1', 14, null),
  _C('mupirocin ointment three times a day for 7 days', 'Mupirocin', 'Ointment', '', '1-1-1', 7, null),
  _C('t bact ointment apply 3 times a day for 5 days', 'Mupirocin', 'Ointment', '', '1-1-1', 5, null),
  _C('betnovate cream at night for 7 days', 'Betamethasone', 'Cream', '', '0-0-1', 7, null),
  _C('ketoconazole cream twice a day for 3 weeks', 'Ketoconazole', 'Cream', '', '1-0-1', 21, null),
  _C('permethrin cream at night single application', 'Permethrin', 'Cream', '', '0-0-1', 1, null),
  _C('calamine lotion SOS for itching', 'Calamine', 'Lotion', '', 'SOS', null, null),
  _C('betadine ointment twice a day for 7 days', 'Povidone iodine', 'Ointment', '', '1-0-1', 7, null),
  _C('moxifloxacin eye drops four times a day for 7 days', 'Moxifloxacin (eye)', 'Drops', '', '1-1-1-1', 7, null),
  _C('ciplox eye drops 1 drop four times daily for 5 days', 'Ciprofloxacin (eye)', 'Drops', '', '1-1-1-1', 5, null),
  _C('refresh tears eye drops three times a day for 1 month', 'Carboxymethylcellulose (eye)', 'Drops', '', '1-1-1', 30, null),
  _C('chlorhexidine mouthwash twice a day for 7 days', 'Chlorhexidine', 'Mouthwash', '', '1-0-1', 7, null),
  _C('hexidine mouth wash gargle twice daily for 5 days', 'Chlorhexidine', 'Mouthwash', '', '1-0-1', 5, null),
  _C('tab azithromycin five hundred milligram once a day for three days', 'Azithromycin', 'Tablet', '500 mg', '1-0-0', 3, null),
  _C('capsule amoxicillin five hundred one one one for five days', 'Amoxicillin', 'Capsule', '500 mg', '1-1-1', 5, null),
  _C('pantoprazole forty milligrams once daily before breakfast fourteen days', 'Pantoprazole', 'Tablet', '40 mg', '1-0-0', 14, 'Before food'),
  _C('cefixime two hundred BD seven days after food', 'Cefixime', 'Tablet', '200 mg', '1-0-1', 7, 'After food'),
  _C('metformin five hundred morning and night after food continue', 'Metformin', 'Tablet', '500 mg', '1-0-1', 0, 'After food'),
  _C('telmisartan forty in the morning ongoing', 'Telmisartan', 'Tablet', '40 mg', '1-0-0', 0, null),
  _C('levocetirizine five milligram at night for ten days', 'Levocetirizine', 'Tablet', '5 mg', '0-0-1', 10, null),
  _C('paracetamol 650 mg morning afternoon night for 3 days', 'Paracetamol', 'Tablet', '650 mg', '1-1-1', 3, null),
  _C('paracetamol 500 mg morning and evening for 3 days', 'Paracetamol', 'Tablet', '500 mg', '1-0-1', 3, null),
  _C('ondansetron 4 mg before food twice a day for 2 days', 'Ondansetron', 'Tablet', '4 mg', '1-0-1', 2, 'Before food'),
  _C('domstal 10 1 1 1 before meals for 5 days', 'Domperidone', 'Tablet', '10 mg', '1-1-1', 5, 'Before food'),
  _C('montelukast 10 mg 0-0-1 for a week', 'Montelukast', 'Tablet', '10 mg', '0-0-1', 7, null),
  _C('azithromycin 500 milligram 1 0 0 for 3 days', 'Azithromycin', 'Tablet', '500 mg', '1-0-0', 3, null),
  _C('amoxicillin 500 1-1-1 for a week after food', 'Amoxicillin', 'Capsule', '500 mg', '1-1-1', 7, 'After food'),
  _C('rosuvastatin 20 0 0 1 ongoing', 'Rosuvastatin', 'Tablet', '20 mg', '0-0-1', 0, null),
  _C('glimepiride 2 1 0 0 before breakfast continue', 'Glimepiride', 'Tablet', '2 mg', '1-0-0', 0, 'Before food'),
  _C('paracetamol 650 if fever more than 100', 'Paracetamol', 'Tablet', '650 mg', 'SOS', null, null),
  _C('pan 40 before breakfast for 2 weeks', 'Pantoprazole', 'Tablet', '40 mg', '1-0-0', 14, 'Before food'),
  _C('cetirizine 10 mg once at night for 5 days after food', 'Cetirizine', 'Tablet', '10 mg', '0-0-1', 5, 'After food'),
  _C('ibuprofen 400 twice a day after food for 3 days', 'Ibuprofen', 'Tablet', '400 mg', '1-0-1', 3, 'After food'),
];

const List<_C> _held1 = <_C>[
  _C('Tab. Paracetamol 650mg, 1-0-1 x 5 days.', 'Paracetamol', 'Tablet', '650 mg', '1-0-1', 5, null),
  _C('give paracetamol 500 two times daily for 3 days', 'Paracetamol', 'Tablet', '500 mg', '1-0-1', 3, null),
  _C('start azithromycine 500 once in a day for three days', 'Azithromycin', 'Tablet', '500 mg', '1-0-0', 3, null),
  _C('pantoprazol 40 once daily half an hour before breakfast for 2 weeks', 'Pantoprazole', 'Tablet', '40 mg', '1-0-0', 14, 'Before food'),
  _C('metformine 500 mg twice daily after meals', 'Metformin', 'Tablet', '500 mg', '1-0-1', null, 'After food'),
  _C('amoxicilin 500 every 8 hours for 5 days', 'Amoxicillin', 'Capsule', '500 mg', '1-1-1', 5, null),
  _C('cefixim 200 every 12 hours for 7 days', 'Cefixime', 'Tablet', '200 mg', '1-0-1', 7, null),
  _C('levocitrizine 5 mg OD at night for 5 days', 'Levocetirizine', 'Tablet', '5 mg', '0-0-1', 5, null),
  _C('monteleukast 10 at bed time for 2 weeks', 'Montelukast', 'Tablet', '10 mg', '0-0-1', 14, 'Bedtime'),
  _C('Dolo 650 one tablet thrice daily after having food for 3 days', 'Paracetamol', 'Tablet', '650 mg', '1-1-1', 3, 'After food'),
  _C('ondansetron 4mg before having food 2 times a day for 2 days', 'Ondansetron', 'Tablet', '4 mg', '1-0-1', 2, 'Before food'),
  _C('patient should take cetirizine 10 mg at night for five days', 'Cetirizine', 'Tablet', '10 mg', '0-0-1', 5, null),
  _C('Augmentin 625 1-0-1 x 7 days after food', 'Amoxicillin + Clavulanic acid', 'Tablet', '625 mg', '1-0-1', 7, 'After food'),
  _C('Pan D 1-0-0 before breakfast x 10 days', 'Pantoprazole + Domperidone', 'Capsule', '', '1-0-0', 10, 'Before food'),
  _C('ibuprofen four hundred BD after food three days', 'Ibuprofen', 'Tablet', '400 mg', '1-0-1', 3, 'After food'),
  _C('telmisartan 40 mg OD morning continue', 'Telmisartan', 'Tablet', '40 mg', '1-0-0', 0, null),
  _C('atorvastatin 20 mg HS continue', 'Atorvastatin', 'Tablet', '20 mg', '0-0-1', 0, 'Bedtime'),
  _C('amlodipine 5 OD continue', 'Amlodipine', 'Tablet', '5 mg', '1-0-0', 0, null),
  _C('metronidazole 400 TDS for 5 days after food', 'Metronidazole', 'Tablet', '400 mg', '1-1-1', 5, 'After food'),
  _C('ciprofloxacin 500 BD for 5 days', 'Ciprofloxacin', 'Tablet', '500 mg', '1-0-1', 5, null),
  _C('doxy 100 mg twice a day for 7 days', 'Doxycycline', 'Capsule', '100 mg', '1-0-1', 7, null),
  _C('vitamin D3 60k once a week for 8 weeks', 'Vitamin D3 (Cholecalciferol)', 'Capsule', '60000 IU', '1-0-0', 56, null),
  _C('methylcobalamin 1500 once a day for 30 days', 'Vitamin B12 (Methylcobalamin)', 'Tablet', '1500 mcg', '1-0-0', 30, null),
  _C('calcium vitamin d3 tablet once daily after lunch for 1 month', 'Calcium + Vitamin D3', 'Tablet', '', '0-1-0', 30, 'After food'),
  _C('ferrous ascorbate folic acid once a day after food 3 months', 'Ferrous ascorbate + Folic acid', 'Tablet', '', '1-0-0', 90, 'After food'),
  _C('prednisolone 5 mg 1-0-0 after breakfast 5 days', 'Prednisolone', 'Tablet', '5 mg', '1-0-0', 5, 'After food'),
  _C('salbutamol 2 mg three times a day for 5 days', 'Salbutamol', 'Tablet', '2 mg', '1-1-1', 5, null),
  _C('ambroxol syrup 30 mg per 5 ml TDS 5 days', 'Ambroxol', 'Syrup', '30 mg/5 ml', '1-1-1', 5, null),
  _C('cetirizine syrup 5 ml at night for 5 days', 'Cetirizine', 'Syrup', '', '0-0-1', 5, null),
  _C('paracetamol syrup 5 ml SOS for fever', 'Paracetamol', 'Syrup', '', 'SOS', null, null),
  _C('domperidone 10 mg 1-1-1 before food 3 days', 'Domperidone', 'Tablet', '10 mg', '1-1-1', 3, 'Before food'),
  _C('esomeprazole 40 before breakfast once daily for one month', 'Esomeprazole', 'Tablet', '40 mg', '1-0-0', 30, 'Before food'),
  _C('rabeprazole 20 mg 1 0 0 empty stomach 14 days', 'Rabeprazole', 'Tablet', '20 mg', '1-0-0', 14, 'Before food'),
  _C('glimepiride 1mg OD before breakfast continue', 'Glimepiride', 'Tablet', '1 mg', '1-0-0', 0, 'Before food'),
  _C('sitagliptin 50 mg once a day after breakfast continue', 'Sitagliptin', 'Tablet', '50 mg', '1-0-0', 0, 'After food'),
  _C('losartan 25 1-0-0 continue', 'Losartan', 'Tablet', '25 mg', '1-0-0', 0, null),
  _C('metoprolol 50 BD continue', 'Metoprolol', 'Tablet', '50 mg', '1-0-1', 0, null),
  _C('clopidogrel 75 OD after lunch continue', 'Clopidogrel', 'Tablet', '75 mg', '0-1-0', 0, 'After food'),
  _C('levothyroxine 50 mcg empty stomach in the morning continue', 'Levothyroxine', 'Tablet', '50 mcg', '1-0-0', 0, 'Before food'),
  _C('pregabalin 75 at bedtime for one month', 'Pregabalin', 'Capsule', '75 mg', '0-0-1', 30, 'Bedtime'),
  _C('fluconazole 150 single dose', 'Fluconazole', 'Tablet', '150 mg', '1-0-0', 1, null),
  _C('albendazole 400 stat', 'Albendazole', 'Tablet', '400 mg', '1-0-0', 1, null),
  _C('clotrimazole cream 1% apply twice daily for 3 weeks', 'Clotrimazole', 'Cream', '1%', '1-0-1', 21, null),
  _C('mupirocin 2% ointment TDS for 5 days', 'Mupirocin', 'Ointment', '2%', '1-1-1', 5, null),
  _C('moxifloxacin eye drop 1 drop QID for 5 days', 'Moxifloxacin (eye)', 'Drops', '', '1-1-1-1', 5, null),
  _C('carboxymethylcellulose eye drops TDS 1 month', 'Carboxymethylcellulose (eye)', 'Drops', '', '1-1-1', 30, null),
  _C('chlorhexidine mouth wash BD 7 days', 'Chlorhexidine', 'Mouthwash', '', '1-0-1', 7, null),
  _C('ORS one sachet in 1 litre water after each loose stool', 'Oral rehydration salts (ORS)', 'Sachet', '', 'SOS', null, null),
  _C('zinc 20 mg OD for 14 days', 'Zinc', 'Tablet', '20 mg', '1-0-0', 14, null),
  _C('montair lc 1 tablet at night for 10 days', 'Montelukast + Levocetirizine', 'Tablet', '', '0-0-1', 10, null),
  _C('thiocolchicoside 4 mg BD x 5 days', 'Thiocolchicoside', 'Capsule', '4 mg', '1-0-1', 5, null),
  _C('aceclofenac 100 BD after food 5 days', 'Aceclofenac', 'Tablet', '100 mg', '1-0-1', 5, 'After food'),
  _C('etoricoxib 60 mg OD after food 10 days', 'Etoricoxib', 'Tablet', '60 mg', '1-0-0', 10, 'After food'),
  _C('diclofenac gel local application three times a day', 'Diclofenac', 'Gel', '', '1-1-1', null, null),
  _C('betahistine 16 mg BD for 10 days', 'Betahistine', 'Tablet', '16 mg', '1-0-1', 10, null),
  _C('famotidine 40 at night for 14 days', 'Famotidine', 'Tablet', '40 mg', '0-0-1', 14, null),
  _C('loperamide 2mg after each loose motion maximum 4 a day', 'Loperamide', 'Capsule', '2 mg', 'SOS', null, null),
  _C('ofloxacin 200 BD 5 days', 'Ofloxacin', 'Tablet', '200 mg', '1-0-1', 5, null),
  _C('nitrofurantoin 100 mg twice a day after food 7 days', 'Nitrofurantoin', 'Capsule', '100 mg', '1-0-1', 7, 'After food'),
  _C('escitalopram 5 mg once daily at night for 1 month', 'Escitalopram', 'Tablet', '5 mg', '0-0-1', 30, null),
];

const List<_C> _held2 = <_C>[
  _C('tablet dolo six fifty one zero one after food five days', 'Paracetamol', 'Tablet', '650 mg', '1-0-1', 5, 'After food'),
  _C('Azithral 250 once a day for 5 days', 'Azithromycin', 'Tablet', '250 mg', '1-0-0', 5, null),
  _C('Amoxyclav 625 twice daily 5 days', 'Amoxicillin + Clavulanic acid', 'Tablet', '625 mg', '1-0-1', 5, null),
  _C('Zifi 200 BD after food x 7 days', 'Cefixime', 'Tablet', '200 mg', '1-0-1', 7, 'After food'),
  _C('pantocid 40 once daily before food 15 days', 'Pantoprazole', 'Tablet', '40 mg', '1-0-0', 15, 'Before food'),
  _C('omez 20 twice daily before meals 2 weeks', 'Omeprazole', 'Capsule', '20 mg', '1-0-1', 14, 'Before food'),
  _C('xyzal 5 at bed time 7 days', 'Levocetirizine', 'Tablet', '5 mg', '0-0-1', 7, 'Bedtime'),
  _C('Okacet 10 mg 0-0-1 x 5 days', 'Cetirizine', 'Tablet', '10 mg', '0-0-1', 5, null),
  _C('glycomet 850 one zero one after food continue', 'Metformin', 'Tablet', '850 mg', '1-0-1', 0, 'After food'),
  _C('januvia 100 once a day continue', 'Sitagliptin', 'Tablet', '100 mg', '1-0-0', 0, null),
  _C('forxiga 10 mg OD in the morning continue', 'Dapagliflozin', 'Tablet', '10 mg', '1-0-0', 0, null),
  _C('amlokind 5 once daily continue', 'Amlodipine', 'Tablet', '5 mg', '1-0-0', 0, null),
  _C('rosuvas 10 at night continue', 'Rosuvastatin', 'Tablet', '10 mg', '0-0-1', 0, null),
  _C('ecosprin 75 after lunch once daily continue', 'Aspirin', 'Tablet', '75 mg', '0-1-0', 0, 'After food'),
  _C('eltroxin 100 mcg empty stomach daily continue', 'Levothyroxine', 'Tablet', '100 mcg', '1-0-0', 0, 'Before food'),
  _C('nexito 10 mg once daily for 2 months', 'Escitalopram', 'Tablet', '10 mg', '1-0-0', 60, null),
  _C('sibelium 5 mg HS for one month', 'Flunarizine', 'Tablet', '5 mg', '0-0-1', 30, 'Bedtime'),
  _C('zyloric 100 after food OD continue', 'Allopurinol', 'Tablet', '100 mg', '1-0-0', 0, 'After food'),
  _C('urimax 0.4 at bedtime continue', 'Tamsulosin', 'Capsule', '0.4 mg', '0-0-1', 0, 'Bedtime'),
  _C('emeset 8 mg SOS for vomiting', 'Ondansetron', 'Tablet', '8 mg', 'SOS', null, null),
  _C('redotil 100 three times a day 3 days', 'Racecadotril', 'Capsule', '100 mg', '1-1-1', 3, null),
  _C('duphalac syrup 15 ml at bedtime for 10 days', 'Lactulose', 'Syrup', '', '0-0-1', 10, 'Bedtime'),
  _C('meftal spas when needed for stomach pain', null, null, '', 'SOS', null, null),
  _C('hydroxychloroquine 200 mg twice a day for 1 month', null, null, '200 mg', '1-0-1', 30, null),
  _C('tab rifaximin 550 mg twice daily for 14 days', null, null, '550 mg', '1-0-1', 14, null),
  _C('cap itraconazole 100 mg twice daily after food for 2 weeks', 'Itraconazole', 'Capsule', '100 mg', '1-0-1', 14, 'After food'),
  _C('ivecop 12 single dose', 'Ivermectin', 'Tablet', '12 mg', '1-0-0', 1, null),
  _C('zentel 400 at night single dose', 'Albendazole', 'Tablet', '400 mg', '0-0-1', 1, null),
  _C('septran DS twice a day for 5 days', 'Co-trimoxazole', 'Tablet', '', '1-0-1', 5, null),
  _C('co trimoxazole 960 BD for 3 days', 'Co-trimoxazole', 'Tablet', '960 mg', '1-0-1', 3, null),
  _C('levoflox 750 once a day for 7 days', 'Levofloxacin', 'Tablet', '750 mg', '1-0-0', 7, null),
  _C('claribid 500 BD for 7 days after food', 'Clarithromycin', 'Tablet', '500 mg', '1-0-1', 7, 'After food'),
  _C('sporidex 500 every 8 hours for 5 days', 'Cephalexin', 'Capsule', '500 mg', '1-1-1', 5, null),
  _C('medrol 16 mg once a day after breakfast for 5 days', 'Methylprednisolone', 'Tablet', '16 mg', '1-0-0', 5, 'After food'),
  _C('defcort 6 OD for 5 days', 'Deflazacort', 'Tablet', '6 mg', '1-0-0', 5, null),
  _C('bisolvon syrup 10 ml TDS for 5 days', 'Bromhexine', 'Syrup', '', '1-1-1', 5, null),
  _C('asthalin 4 mg BD 5 days', 'Salbutamol', 'Tablet', '4 mg', '1-0-1', 5, null),
  _C('doxofylline 400 once daily at night for 10 days', 'Doxofylline', 'Tablet', '400 mg', '0-0-1', 10, null),
  _C('limcee 500 OD for 1 month', 'Vitamin C', 'Tablet', '500 mg', '1-0-0', 30, null),
  _C('folvite 5 mg OD for 3 months', 'Folic acid', 'Tablet', '5 mg', '1-0-0', 90, null),
  _C('zincovit once a day after food 30 days', 'Multivitamin', 'Tablet', '', '1-0-0', 30, 'After food'),
  _C('maxepa once daily for 1 month', 'Omega-3 fatty acids', 'Capsule', '', '1-0-0', 30, null),
  _C('lamisil 250 once a day for 4 weeks', 'Terbinafine', 'Tablet', '250 mg', '1-0-0', 28, null),
  _C('nizral cream BD for 2 weeks', 'Ketoconazole', 'Cream', '', '1-0-1', 14, null),
  _C('scabper cream apply at night once', 'Permethrin', 'Cream', '', '0-0-1', null, null),
  _C('caladryl lotion three times a day for 5 days', 'Calamine', 'Lotion', '', '1-1-1', 5, null),
  _C('vigamox eye drops 1 drop 4 times a day for 7 days', 'Moxifloxacin (eye)', 'Drops', '', '1-1-1-1', 7, null),
  _C('nasoclear nasal drops three times a day for 5 days', 'Saline nasal', 'Drops', '', '1-1-1', 5, null),
  _C('telma 80 OD continue', 'Telmisartan', 'Tablet', '80 mg', '1-0-0', 0, null),
  _C('concor 5 once daily continue', 'Bisoprolol', 'Tablet', '5 mg', '1-0-0', 0, null),
];
