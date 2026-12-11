/// Languages the patient can read explanations in.
enum ExplainLang { en, hi, gu }

extension ExplainLangX on ExplainLang {
  /// Label shown on the language chip, in its own script.
  String get label {
    switch (this) {
      case ExplainLang.en:
        return 'English';
      case ExplainLang.hi:
        return 'हिंदी';
      case ExplainLang.gu:
        return 'ગુજરાતી';
    }
  }
}

/// One sentence in all three languages.
class Tr {
  final String en;
  final String hi;
  final String gu;

  const Tr(this.en, this.hi, this.gu);

  String of(ExplainLang l) {
    switch (l) {
      case ExplainLang.en:
        return en;
      case ExplainLang.hi:
        return hi;
      case ExplainLang.gu:
        return gu;
    }
  }
}

/// Fixed screen text.
class ExplainText {
  ExplainText._();

  static const Tr title = Tr('Your medicines,\nexplained', 'आपकी दवाइयाँ,\nआसान भाषा में', 'તમારી દવાઓ,\nસરળ ભાષામાં');
  static const Tr disclaimer = Tr(
    "This page explains your doctor's prescription in simple words. Always follow your doctor's instructions; if anything is unclear, call the clinic.",
    'यह पेज आपके डॉक्टर के पर्चे को आसान शब्दों में समझाता है। हमेशा अपने डॉक्टर की सलाह मानें; कुछ समझ न आए तो क्लिनिक को फोन करें।',
    'આ પેજ તમારા ડૉક્ટરના પ્રિસ્ક્રિપ્શનને સરળ શબ્દોમાં સમજાવે છે. હંમેશાં ડૉક્ટરની સૂચના પાળો; કંઈ સમજાય નહીં તો ક્લિનિકને ફોન કરો.',
  );
  static const Tr schedule = Tr('Daily schedule', 'रोज़ का समय', 'રોજનું સમયપત્રક');
  static const Tr whatFor = Tr('What it is for', 'यह किस लिए है', 'આ શેના માટે છે');
  static const Tr howTo = Tr('How to take it', 'कैसे लेनी है', 'કેવી રીતે લેવી');
  static const Tr goodToKnow = Tr('Good to know', 'ध्यान दें', 'ધ્યાનમાં રાખો');
  static const Tr doctorsNote = Tr("Doctor's note", 'डॉक्टर का नोट', 'ડૉક્ટરની નોંધ');
  static const Tr unknown = Tr(
    'Ask your doctor or pharmacist what this medicine is for.',
    'यह दवा किस लिए है, अपने डॉक्टर या फार्मासिस्ट से पूछें।',
    'આ દવા શેના માટે છે તે તમારા ડૉક્ટર કે ફાર્માસિસ્ટને પૂછો.',
  );
  static const Tr diagnosis = Tr('Diagnosis', 'बीमारी (निदान)', 'નિદાન');
  static const Tr advice = Tr("Doctor's advice", 'डॉक्टर की सलाह', 'ડૉક્ટરની સલાહ');
  static const Tr inDoctorsWords = Tr("in your doctor's words", 'डॉक्टर के शब्दों में', 'ડૉક્ટરના શબ્દોમાં');
  static const Tr followUp = Tr('Next visit', 'अगली विज़िट', 'આગલી મુલાકાત');
  static const Tr nothing = Tr('—', '—', '—');

  // Schedule slots
  static const Tr morning = Tr('Morning', 'सुबह', 'સવાર');
  static const Tr afternoon = Tr('Afternoon', 'दोपहर', 'બપોર');
  static const Tr evening = Tr('Evening', 'शाम', 'સાંજ');
  static const Tr night = Tr('Night', 'रात', 'રાત');
  static const Tr whenNeeded = Tr('Only when needed', 'केवल ज़रूरत पड़ने पर', 'ફક્ત જરૂર પડે ત્યારે');
}
