// Hindi / Gujarati transcript correction test (MedicalTextIndic).
// Run:   flutter test test/medical_text_indic_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:medi_connect/features/transcribe/medical_text.dart';
import 'package:medi_connect/features/transcribe/medical_text_indic.dart';

const List<List<String>> _cases = <List<String>>[
  <String>['पैरासिटामोल 650 एक शून्य एक खाने के बाद पांच दिन', 'Paracetamol 650 1-0-1 खाने के बाद 5 दिन'],
  <String>['एजिथ्रोमाइसिन 500 रोज एक बार तीन दिन', 'Azithromycin 500 रोज एक बार 3 दिन'],
  <String>['पैंटोप्राजोल 40 नाश्ते से पहले', 'Pantoprazole 40 नाश्ते से पहले'],
  <String>['मेटफॉर्मिन 500 दिन में दो बार', 'Metformin 500 दिन में दो बार'],
  <String>['सेट्रिजीन 10 एमजी रात को', 'Cetirizine 10 mg रात को'],
  <String>['आपका बीपी थोड़ा ज्यादा है', 'आपका BP थोड़ा ज्यादा है'],
  <String>['सीबीसी और थायराइड टेस्ट करवा लीजिए', 'CBC और थायराइड टेस्ट करवा लीजिए'],
  <String>['एमलोडिपिन 5 रोज सुबह', 'Amlodipine 5 रोज सुबह'],
  <String>['मोंटेलुकास्ट 10 रात को सोने से पहले', 'Montelukast 10 रात को सोने से पहले'],
  <String>['अमोक्सिसिलिन 500 दिन में तीन बार पांच दिन', 'Amoxicillin 500 दिन में तीन बार 5 दिन'],
  <String>['डोलो 650 बुखार हो तो लेना', 'Dolo 650 बुखार हो तो लेना'],
  <String>['ओंडेनसेट्रॉन उल्टी हो तो', 'Ondansetron उल्टी हो तो'],
  <String>['ईसीजी नॉर्मल है', 'ECG नॉर्मल है'],
  <String>['टेल्मिसार्टन 40 एक जीरो जीरो', 'Telmisartan 40 1-0-0'],
  <String>['लेवोसेट्रिजीन 5 एमजी दस दिन', 'Levocetirizine 5 mg 10 दिन'],
  <String>['सेफिक्सिम 200 दिन में दो बार सात दिन', 'Cefixime 200 दिन में दो बार 7 दिन'],
  <String>['डॉम्पेरिडोन खाने से पहले', 'Domperidone खाने से पहले'],
  <String>['एटोरवास्टेटिन 10 रात को', 'Atorvastatin 10 रात को'],
  <String>['आयरन की गोली एक महीने तक', 'आयरन की गोली 1 महीने तक'],
  <String>['एमआरआई करवाना पड़ेगा', 'MRI करवाना पड़ेगा'],
  <String>['પેરાસિટામોલ 650 એક શૂન્ય એક જમ્યા પછી પાંચ દિવસ', 'Paracetamol 650 1-0-1 જમ્યા પછી 5 દિવસ'],
  <String>['એઝિથ્રોમાયસિન 500 રોજ એક વાર ત્રણ દિવસ', 'Azithromycin 500 રોજ એક વાર 3 દિવસ'],
  <String>['પેન્ટોપ્રાઝોલ 40 નાસ્તા પહેલાં', 'Pantoprazole 40 નાસ્તા પહેલાં'],
  <String>['મેટફોર્મિન 500 દિવસમાં બે વાર', 'Metformin 500 દિવસમાં બે વાર'],
  <String>['સેટ્રિઝીન 10 એમજી રાત્રે', 'Cetirizine 10 mg રાત્રે'],
  <String>['તમારું બીપી વધારે છે', 'તમારું BP વધારે છે'],
  <String>['સીબીસી રિપોર્ટ કરાવો', 'CBC રિપોર્ટ કરાવો'],
  <String>['એમ્લોડિપિન 5 સવારે', 'Amlodipine 5 સવારે'],
  <String>['મોન્ટેલુકાસ્ટ 10 રાત્રે સૂતા પહેલાં', 'Montelukast 10 રાત્રે સૂતા પહેલાં'],
  <String>['અમોક્સિસિલિન 500 દિવસમાં ત્રણ વાર સાત દિવસ', 'Amoxicillin 500 દિવસમાં ત્રણ વાર 7 દિવસ'],
  <String>['ઈસીજી નોર્મલ છે', 'ECG નોર્મલ છે'],
  <String>['ટેલ્મિસાર્ટન 40 એક ઝીરો ઝીરો', 'Telmisartan 40 1-0-0'],
];

const List<List<String>> _variants = <List<String>>[
  <String>['पेरासिटामोल', 'Paracetamol'],
  <String>['अजिथ्रोमाइसिन', 'Azithromycin'],
  <String>['पेंटोप्राज़ोल', 'Pantoprazole'],
  <String>['मेटफार्मिन', 'Metformin'],
  <String>['सिट्रीजिन', 'Cetirizine'],
  <String>['एम्लोडिपीन', 'Amlodipine'],
  <String>['मॉन्टेलुकास्ट', 'Montelukast'],
  <String>['एज़िथ्रोमायसिन', 'Azithromycin'],
  <String>['પેરાસીટામોલ', 'Paracetamol'],
  <String>['મેટફૉર્મિન', 'Metformin'],
  <String>['एजिथ्रो माइसिन', 'Azithromycin'],
  <String>['पैन्टोप्राजोल', 'Pantoprazole'],
  <String>['सेफिक्जिम', 'Cefixime'],
  <String>['ओंडानसेट्रोन', 'Ondansetron'],
  <String>['डाइक्लोफिनेक', 'Diclofenac'],
  <String>['आइबुप्रोफेन', 'Ibuprofen'],
  <String>['लिवोसिट्रिज़ीन', 'Levocetirizine'],
  <String>['टेलमिसर्टन', 'Telmisartan'],
  <String>['ग्लिमेपिराइड', 'Glimepiride'],
  <String>['रोसुवास्टेटिन', 'Rosuvastatin'],
];

const List<String> _plain = <String>[
  'आपको कब से बुखार है',
  'दवाई समय पर लेना और पानी ज्यादा पीना',
  'कल सुबह खाली पेट आना',
  'मेरे पेट में बहुत दर्द हो रहा है',
  'बच्चे को रात में खांसी आती है',
  'दो दिन बाद रिपोर्ट लेकर आना',
  'प्रॉब्लम कब शुरू हुई',
  'सिस्टम में आपका नाम नहीं है',
  'તમને ક્યારથી તાવ છે',
  'દવા સમયસર લેજો અને પાણી વધારે પીજો',
  'કાલે સવારે ખાલી પેટ આવજો',
  'મારા પેટમાં બહુ દુખે છે',
  'બે દિવસ પછી રિપોર્ટ લઈને આવજો',
  'प्रॉब्लम कब शुरू हुई',
  'मैं मार्केट से सब्जी लाया',
  'कंप्यूटर पर काम करता हूं',
  'मेरी मम्मी को शुगर है',
  'हॉस्पिटल में भर्ती करना पड़ेगा',
  'इंजेक्शन लगाना पड़ेगा',
  'कल सुबह खाली पेट आना',
  'बच्चे को रात में खांसी आती है',
  'पापा को घुटनों में दर्द रहता है',
  'ટ્રાફિકમાં મોડું થયું',
  'કમ્પ્યુટર પર કામ કરું છું',
  'પપ્પાને ઘૂંટણમાં દુખાવો છે',
];

void main() {
  test('Hindi and Gujarati consultation lines are corrected exactly', () {
    int ok = 0;
    for (final List<String> c in _cases) {
      final String got = MedicalTextIndic.correct(c[0]).text;
      if (got == c[1]) {
        ok++;
      } else {
        // ignore: avoid_print
        print('  want: ${c[1]}\n  got:  $got');
      }
    }
    // ignore: avoid_print
    print('Hindi + Gujarati lines exactly right: $ok/${_cases.length}');
    expect(ok / _cases.length, greaterThanOrEqualTo(0.95));
  });
  test('spelling variants of medicine names are recognised', () {
    int ok = 0;
    for (final List<String> c in _variants) {
      if (MedicalTextIndic.correct(c[0]).text == c[1]) ok++;
    }
    // ignore: avoid_print
    print('Spelling variants recognised: $ok/${_variants.length}');
    expect(ok / _variants.length, greaterThanOrEqualTo(0.9));
  });
  test('ordinary Hindi and Gujarati sentences get no medicine fixes', () {
    for (final String s in _plain) {
      final List<MedicalFix> f = MedicalTextIndic.correct(s).fixes;
      expect(f, isEmpty, reason: '$s → ${f.map((MedicalFix x) => x.fixed).join(', ')}');
    }
  });
}
