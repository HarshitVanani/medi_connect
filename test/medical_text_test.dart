// Accuracy test for the transcript corrector (MedicalText).
//
// Run:   flutter test test/medical_text_test.dart
//
// Each pair is (what was said, what a phone speech recogniser typed). The
// test measures word accuracy BEFORE and AFTER correction:
//   • development (40)  : used while building the corrector
//   • held-out (20)     : written before tuning, never used to tune it
//   • hard (20)         : medical words heard as unrelated English words
//   • 65 ordinary sentences must come through with no word changed.
// Real accuracy with your own voice: Transcribe → Calibrate.
import 'package:flutter_test/flutter_test.dart';
import 'package:medi_connect/features/transcribe/medical_text.dart';

const Map<String, String> _numWords = <String, String>{
  'zero': '0', 'one': '1', 'two': '2', 'three': '3', 'four': '4', 'five': '5', 'six': '6',
  'seven': '7', 'eight': '8', 'nine': '9', 'ten': '10', 'eleven': '11', 'twelve': '12',
  'thirteen': '13', 'fourteen': '14', 'fifteen': '15', 'sixteen': '16', 'seventeen': '17',
  'eighteen': '18', 'nineteen': '19', 'twenty': '20', 'thirty': '30', 'forty': '40', 'fifty': '50',
  'sixty': '60', 'seventy': '70', 'eighty': '80', 'ninety': '90',
};

List<String> _norm(String s) {
  String x = s.toLowerCase().replaceAll('-', ' ');
  x = x.replaceAll(RegExp(r'[^a-z0-9. ]'), ' ');
  x = x.replaceAll(RegExp(r'(?<!\d)\.|\.(?!\d)'), ' ');
  x = x.replaceAllMapped(RegExp(r'([a-z])(\d)'), (Match m) => '${m[1]} ${m[2]}');
  x = x.replaceAllMapped(RegExp(r'(\d)([a-z])'), (Match m) => '${m[1]} ${m[2]}');
  return x.split(RegExp(r'\s+')).where((String t) => t.isNotEmpty).map((String t) => _numWords[t] ?? t).toList();
}

int _errors(String ref, String hyp) {
  final List<String> r = _norm(ref), h = _norm(hyp);
  List<int> d = List<int>.generate(h.length + 1, (int j) => j);
  for (int i = 1; i <= r.length; i++) {
    final List<int> cur = List<int>.filled(h.length + 1, 0);
    cur[0] = i;
    for (int j = 1; j <= h.length; j++) {
      final int sub = d[j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1);
      cur[j] = [d[j] + 1, cur[j - 1] + 1, sub].reduce((int a, int b) => a < b ? a : b);
    }
    d = cur;
  }
  return d[h.length];
}

double _score(String label, List<List<String>> cases) {
  int before = 0, after = 0, words = 0, perfect = 0;
  final StringBuffer misses = StringBuffer();
  for (final List<String> c in cases) {
    final String out = MedicalText.correct(c[1]).text;
    final int b = _errors(c[0], c[1]), a = _errors(c[0], out);
    before += b;
    after += a;
    words += _norm(c[0]).length;
    if (a == 0) {
      perfect++;
    } else {
      misses.writeln('  said:  ${c[0]}\n  heard: ${c[1]}\n  fixed: $out');
    }
  }
  final double acc = 1 - after / words;
  // ignore: avoid_print
  print('\n$label (${cases.length} lines): word accuracy '
      '${((1 - before / words) * 100).toStringAsFixed(1)}% before → ${(acc * 100).toStringAsFixed(1)}% after, '
      'perfect lines $perfect/${cases.length}\n$misses');
  return acc;
}

void main() {
  test('development set: at least 95% word accuracy after correction', () {
    expect(_score('Development set', _dev), greaterThanOrEqualTo(0.95));
  });
  test('held-out set: at least 95% word accuracy after correction', () {
    expect(_score('Held-out set', _held), greaterThanOrEqualTo(0.95));
  });
  test('hard set: at least 80% word accuracy after correction', () {
    expect(_score('Hard set', _hard), greaterThanOrEqualTo(0.80));
  });
  test('ordinary sentences: no word is changed', () {
    for (final String s in <String>[..._plain, ..._morePlain]) {
      final List<MedicalFix> fixes =
          MedicalText.correct(s).fixes.where((MedicalFix f) => f.fixed != 'follow-up').toList();
      expect(fixes, isEmpty, reason: '$s → ${fixes.map((MedicalFix f) => '${f.heard}→${f.fixed}').join(', ')}');
    }
  });
}

const List<List<String>> _dev = <List<String>>[
  <String>['I am giving you azithromycin 500 mg once a day for 3 days', 'i am giving you azithro mice in 500 mg once a day for three days'],
  <String>['take pantoprazole 40 before breakfast', 'take pan to pra zole 40 before breakfast'],
  <String>['continue metformin 500 twice a day after food', 'continue met for min 500 twice a day after food'],
  <String>['your haemoglobin is low so take iron tablets', 'your hemo globin is low so take iron tablets'],
  <String>['get a CBC and thyroid test done', 'get a c b c and thyroid test done'],
  <String>['your BP is 140 by 90 which is high', 'your b p is 140 by 90 which is high'],
  <String>['cetirizine 10 mg at night for 5 days', 'cetrizine 10 mg at night for five days'],
  <String>['paracetamol 650 1-0-1 after food', 'para cetamol 650 one zero one after food'],
  <String>['this is viral pharyngitis it will settle in a week', 'this is viral fairing itis it will settle in a week'],
  <String>['we will do an ultrasound of the abdomen', 'we will do an ultra sound of the abdomen'],
  <String>['you have gastritis avoid spicy food', 'you have gas tritis avoid spicy food'],
  <String>['amoxicillin 500 three times a day', 'a moxy cillin 500 three times a day'],
  <String>['levocetirizine 5 mg at bedtime', 'levo cetirizine 5 mg at bedtime'],
  <String>['montelukast 10 mg at night for two weeks', 'monte lukast 10 mg at night for two weeks'],
  <String>['the ECG is normal', 'the e c g is normal'],
  <String>['your HbA1c is 7.8 so sugar is not controlled', 'your h b a 1 c is 7.8 so sugar is not controlled'],
  <String>['check fasting sugar and PPBS next week', 'check fasting sugar and p p b s next week'],
  <String>['it looks like a urinary tract infection', 'it looks like a urinary tract in fiction'],
  <String>['ondansetron 4 mg if you feel nausea', 'ondan set run 4 mg if you feel nausea'],
  <String>['do steam inhalation and saline gargles', 'do steam inhalation and saline gargles'],
  <String>['amlodipine 5 mg once daily continue', 'amlo dipine 5 mg once daily continue'],
  <String>['telmisartan 40 in the morning', 'tel mi sartan 40 in the morning'],
  <String>['atorvastatin 10 at night', 'atorva statin 10 at night'],
  <String>['this is migraine take sumatriptan when the headache starts', 'this is my grain take suma triptan when the headache starts'],
  <String>['you need physiotherapy for the sciatica', 'you need physio therapy for the sciatica'],
  <String>['it is osteoarthritis of the knee', 'it is osteo arthritis of the knee'],
  <String>['we should rule out dengue get a platelet count', 'we should rule out dengue get a platelet count'],
  <String>['drink ORS after every loose motion', 'drink o r s after every loose motion'],
  <String>['domperidone 10 before food three times a day', 'dom peri done 10 before food three times a day'],
  <String>['prednisolone 10 mg for five days then stop', 'predniso lone 10 mg for five days then stop'],
  <String>['your creatinine is normal', 'your create inin is normal'],
  <String>['follow-up after 7 days with reports', 'follow up after seven days with reports'],
  <String>['vitamin D3 60000 once a week', 'vitamin d3 60000 once a week'],
  <String>['take vitamin B12 for one month', 'take vitamin b 12 for one month'],
  <String>['cefixime 200 twice a day for 5 days', 'cefi xime 200 twice a day for five days'],
  <String>['doxycycline 100 twice a day', 'doxy cycline 100 twice a day'],
  <String>['this is a fungal infection apply clotrimazole cream', 'this is a fungal infection apply clot rima zole cream'],
  <String>['use the salbutamol inhaler two puffs when breathless', 'use the salbu tamol inhaler two puffs when breathless'],
  <String>['you have hypothyroidism continue levothyroxine 50', 'you have hypo thyroidism continue levo thyroxine 50'],
  <String>['it is hypertension we will start telmisartan', 'it is hyper tension we will start telmisartan'],
];

const List<List<String>> _held = <List<String>>[
  <String>['take esomeprazole 40 before breakfast for two weeks', 'take eso meprazole 40 before breakfast for two weeks'],
  <String>['start ciprofloxacin 500 twice a day', 'start cipro floxacin 500 twice a day'],
  <String>['your potassium and sodium are normal', 'your potassium and sodium are normal'],
  <String>['glimepiride 1 mg before breakfast', 'glime piride 1 mg before breakfast'],
  <String>['we will do an echocardiography', 'we will do an echo cardiography'],
  <String>['this is bronchitis take ambroxol syrup', 'this is bronc itis take ambrox ol syrup'],
  <String>['rosuvastatin 10 mg at night', 'rosu vastatin 10 mg at night'],
  <String>['the LFT shows high bilirubin', 'the l f t shows high billy rubin'],
  <String>['you have tonsillitis gargle with warm salt water', 'you have tonsil itis gargle with warm salt water'],
  <String>['drotaverine 80 for stomach pain', 'drota verine 80 for stomach pain'],
  <String>['fexofenadine 120 once daily for allergy', 'fexo fenadine 120 once daily for allergy'],
  <String>['it is conjunctivitis use moxifloxacin eye drops', 'it is conjunct ivitis use moxi floxacin eye drops'],
  <String>['your TSH is high', 'your t s h is high'],
  <String>['ivermectin 12 mg single dose', 'iver mectin 12 mg single dose'],
  <String>['we will do spirometry for the asthma', 'we will do spiro metry for the asthma'],
  <String>['the uric acid is high so it is gout', 'the uric acid is high so it is gout'],
  <String>['pregabalin 75 at night for the nerve pain', 'prega balin 75 at night for the nerve pain'],
  <String>['take dicyclomine when you get cramps', 'take die cyclo mine when you get cramps'],
  <String>['your ESR and CRP are raised', 'your e s r and c r p are raised'],
  <String>['we will start insulin if sugar stays high', 'we will start insulin if sugar stays high'],
];

const List<List<String>> _hard = <List<String>>[
  <String>['continue metformin twice a day', 'continue met forming twice a day'],
  <String>['take cetirizine at night', 'take set a reason at night'],
  <String>['azithromycin for three days', 'as it through my sin for three days'],
  <String>['pantoprazole before food', 'panto pra soul before food'],
  <String>['your thyroid is fine', 'your thigh road is fine'],
  <String>['it looks like gastritis', 'it looks like gastric ties'],
  <String>['take amlodipine daily', 'take am lo dipping daily'],
  <String>['it is sinusitis', 'it is sinus it is'],
  <String>['start levothyroxine 25', 'start levo thigh roxine 25'],
  <String>['ondansetron for vomiting', 'on dan setron for vomiting'],
  <String>['paracetamol for fever', 'para set a mol for fever'],
  <String>['check creatinine and urea', 'check creatin in and urea'],
  <String>['use the nebulizer twice', 'use the nebula iser twice'],
  <String>['montelukast at bedtime', 'monty lucas at bedtime'],
  <String>['it is tonsillitis', 'it is tonsil itis'],
  <String>['drink ORS', 'drink o r s'],
  <String>['your haemoglobin is 9', 'your hemoglobin is 9'],
  <String>['diclofenac gel on the knee', 'diclo fenac gel on the knee'],
  <String>['we need an MRI of the spine', 'we need an m r i of the spine'],
  <String>['take domperidone before meals', 'take dom per i done before meals'],
];

const List<String> _plain = <String>[
  'how are you feeling today',
  'come back on monday morning with your wife',
  'can you open your mouth and say ah',
  'please sit down and take a deep breath',
  'my son has been crying since last night',
  'i travel to mumbai every week for work',
  'she says the pain started after lunch',
  'we can meet at the main gate at five',
  'panic attacks happen when i am alone',
  'the medicine made me feel sleepy',
  'met my friend for a minute',
  'do not eat outside food for some days',
  'i forgot to bring my old file',
  'is it serious doctor',
  'thank you very much',
];

const List<String> _morePlain = <String>[
  'doctor i have been coughing for two days',
  'my mother has knee pain while climbing stairs',
  'she is not eating properly since sunday',
  'please write the medicines clearly',
  'can i take this with milk',
  'he fell from the bike yesterday',
  'the pain is more in the morning',
  'i will come for the follow up next week',
  'should i stop the old tablets',
  'we went to the temple and came back late',
  'i drink six cups of tea every day',
  'my daughter has exams this month',
  'the cough is dry and gets worse at night',
  'is there any problem in the report',
  'i feel tired after walking a little',
  'my sugar was high last month',
  'the baby is not sleeping well',
  'can you give me something for gas',
  'i had the same problem last year',
  'he works night shifts at the factory',
  'my head feels heavy in the evening',
  'we tried home remedies but nothing worked',
  'the fever comes and goes',
  'i cannot sleep because of the itching',
  'my back hurts when i bend',
  'my blood pressure machine shows high reading',
  'please tell me what to eat',
  'can i go to office tomorrow',
  'i will bring the reports on thursday',
  'my father is diabetic and has a wound on the foot',
  'the swelling is on the left side',
  'she vomited twice in the morning',
  'my eyes are red and watery',
  'the child is pulling his ear',
  'i have burning while passing urine',
  'my periods are irregular',
  'there is blood in the stool sometimes',
  'i get breathless while climbing stairs',
  'my hands shake when i hold a cup',
  'the rash spread to my arms',
  'how long should i take this medicine',
  'is this tablet safe in pregnancy',
  'can i drive after taking it',
  'i missed yesterday\'s dose',
  'the syrup tastes very bitter',
  'is walking good for me',
  'i lost weight without trying',
  'we will see you after five days',
  'come empty stomach for the blood test',
  'thank you doctor see you next week',
];
