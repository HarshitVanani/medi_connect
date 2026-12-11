import '../../explainer/explain_lang.dart';

/// Normal range for one scale of a test (some labs report WBC as 12400,
/// others as 12.4 thousand: both scales are listed).
class LabRange {
  final double? low;
  final double? high;

  const LabRange(this.low, this.high);
}

/// A common lab test the app recognises: its usual adult range, very
/// abnormal (critical) limits and a simple explanation.
class LabTest {
  final String key;
  final String name;
  final RegExp match;
  final String unit;
  final List<LabRange> ranges; // first is the usual scale
  final List<LabRange>? femaleRanges;
  final double? critLow;
  final double? critHigh;
  final Tr meaning;

  LabTest({
    required this.key,
    required this.name,
    required String pattern,
    required this.unit,
    required this.ranges,
    this.femaleRanges,
    this.critLow,
    this.critHigh,
    required this.meaning,
  }) : match = RegExp(pattern, caseSensitive: false);

  /// Picks the range whose scale fits the value (e.g. 12400 vs 12.4).
  LabRange rangeFor(double v, {bool female = false}) {
    final List<LabRange> list = female && femaleRanges != null ? femaleRanges! : ranges;
    for (final LabRange r in list) {
      final double lo = r.low ?? (r.high! / 20);
      final double hi = r.high ?? (r.low! * 20);
      if (v >= lo / 10 && v <= hi * 10) return r;
    }
    return list.first;
  }

  /// Critical limits are only used when the value is on the usual scale.
  bool sameScale(double v) {
    final LabRange r = ranges.first;
    final double lo = r.low ?? (r.high! / 20);
    final double hi = r.high ?? (r.low! * 20);
    return v >= lo / 6 && v <= hi * 6;
  }
}

class LabReference {
  LabReference._();

  static LabTest? byKey(String key) {
    if (key.isEmpty) return null;
    for (final LabTest t in tests) {
      if (t.key == key) return t;
    }
    return null;
  }

  /// Finds the test a report line refers to (most specific first).
  static LabTest? find(String name) {
    final String n = name.toLowerCase();
    for (final LabTest t in tests) {
      if (t.match.hasMatch(n)) return t;
    }
    return null;
  }

  // Adult reference ranges (common Indian lab values). The range printed on
  // the patient's own report always wins over these.
  static final List<LabTest> tests = <LabTest>[
    // ── Checked first (names overlap with others below) ──
    LabTest(
      key: 'hba1c',
      name: 'HbA1c',
      pattern: r'hba1c|glycated|glycosylated|a1c',
      unit: '%',
      ranges: const [LabRange(4.0, 5.6)],
      meaning: const Tr(
        'Your average blood sugar over the last 3 months. 5.7–6.4 is prediabetes; 6.5 or more suggests diabetes.',
        'पिछले 3 महीनों की औसत शुगर। 5.7–6.4 प्री-डायबिटीज़; 6.5 या ज़्यादा डायबिटीज़ का संकेत।',
        'છેલ્લા 3 મહિનાની સરેરાશ શુગર. 5.7–6.4 પ્રી-ડાયાબિટીસ; 6.5 કે વધુ ડાયાબિટીસનો સંકેત.',
      ),
    ),
    LabTest(
      key: 'chol_ratio',
      name: 'Cholesterol / HDL ratio',
      pattern: r'(chol|hdl).*ratio|ratio.*(chol|hdl)|chol.*/.*hdl',
      unit: '',
      ranges: const [LabRange(null, 5)],
      meaning: const Tr(
        'Compares total cholesterol with good cholesterol. Lower is better.',
        'कुल और अच्छे कोलेस्ट्रॉल की तुलना। कम होना बेहतर।',
        'કુલ અને સારા કોલેસ્ટ્રોલની સરખામણી. ઓછું હોવું સારું.',
      ),
    ),

    // ── Blood count ──
    LabTest(
      key: 'mchc',
      name: 'MCHC',
      pattern: r'\bmchc\b',
      unit: 'g/dL',
      ranges: const [LabRange(31.5, 34.5)],
      meaning: const Tr(
        'How concentrated the haemoglobin is inside red cells.',
        'लाल रक्त कोशिकाओं में हीमोग्लोबिन कितना गाढ़ा है।',
        'લાલ રક્તકણોમાં હિમોગ્લોબિન કેટલું ઘટ્ટ છે.',
      ),
    ),
    LabTest(
      key: 'mch',
      name: 'MCH',
      pattern: r'\bmch\b',
      unit: 'pg',
      ranges: const [LabRange(27, 32)],
      meaning: const Tr(
        'Average amount of haemoglobin in each red cell.',
        'हर लाल रक्त कोशिका में औसत हीमोग्लोबिन।',
        'દરેક લાલ રક્તકણમાં સરેરાશ હિમોગ્લોબિન.',
      ),
    ),
    LabTest(
      key: 'mcv',
      name: 'MCV',
      pattern: r'\bmcv\b',
      unit: 'fL',
      ranges: const [LabRange(83, 101)],
      meaning: const Tr(
        'Average size of red blood cells.',
        'लाल रक्त कोशिकाओं का औसत आकार।',
        'લાલ રક્તકણોનું સરેરાશ કદ.',
      ),
    ),
    LabTest(
      key: 'hb',
      name: 'Haemoglobin',
      pattern: r'h(a)?emoglobin|\bhb\b|\bhgb\b',
      unit: 'g/dL',
      ranges: const [LabRange(13, 17)],
      femaleRanges: const [LabRange(12, 15)],
      critLow: 7,
      critHigh: 20,
      meaning: const Tr(
        'Carries oxygen in your blood. Low haemoglobin (anaemia) can cause tiredness.',
        'खून में ऑक्सीजन ले जाता है। कम हीमोग्लोबिन (खून की कमी) से थकान हो सकती है।',
        'લોહીમાં ઑક્સિજન લઈ જાય છે. ઓછું હિમોગ્લોબિન (લોહીની ઊણપ) થાક લાવી શકે છે.',
      ),
    ),
    LabTest(
      key: 'rbc',
      name: 'RBC count',
      pattern: r'\brbc\b|red (blood )?cell',
      unit: 'mill/cumm',
      ranges: const [LabRange(4.5, 5.5)],
      femaleRanges: const [LabRange(3.8, 4.8)],
      meaning: const Tr(
        'Number of red blood cells, which carry oxygen.',
        'लाल रक्त कोशिकाओं की संख्या, जो ऑक्सीजन ले जाती हैं।',
        'લાલ રક્તકણોની સંખ્યા, જે ઑક્સિજન લઈ જાય છે.',
      ),
    ),
    LabTest(
      key: 'pcv',
      name: 'PCV / Haematocrit',
      pattern: r'\bpcv\b|h(a)?ematocrit|\bhct\b|packed cell',
      unit: '%',
      ranges: const [LabRange(40, 50)],
      femaleRanges: const [LabRange(36, 46)],
      meaning: const Tr(
        'Share of your blood made up of red cells.',
        'खून में लाल रक्त कोशिकाओं का हिस्सा।',
        'લોહીમાં લાલ રક્તકણોનો ભાગ.',
      ),
    ),
    LabTest(
      key: 'wbc',
      name: 'Total WBC',
      pattern: r'\bwbc\b|\btlc\b|leu(c|k)ocyte count|total (leu(c|k)ocyte|white)|white (blood )?cell',
      unit: 'cells/cumm',
      ranges: const [LabRange(4000, 10000), LabRange(4, 10)],
      critLow: 2000,
      critHigh: 30000,
      meaning: const Tr(
        'White cells fight infection. High can mean an infection; low lowers your defence.',
        'सफेद कोशिकाएँ संक्रमण से लड़ती हैं। ज़्यादा होना संक्रमण का संकेत हो सकता है।',
        'સફેદ કણો ચેપ સામે લડે છે. વધારે હોવું ચેપનો સંકેત હોઈ શકે.',
      ),
    ),
    LabTest(
      key: 'neut',
      name: 'Neutrophils',
      pattern: r'neutrophil|polymorph',
      unit: '%',
      ranges: const [LabRange(40, 75)],
      meaning: const Tr(
        'White cells that fight bacterial infections.',
        'सफेद कोशिकाएँ जो बैक्टीरिया के संक्रमण से लड़ती हैं।',
        'સફેદ કણો જે બેક્ટેરિયાના ચેપ સામે લડે છે.',
      ),
    ),
    LabTest(
      key: 'lymph',
      name: 'Lymphocytes',
      pattern: r'lymphocyte',
      unit: '%',
      ranges: const [LabRange(20, 40)],
      meaning: const Tr(
        'White cells that fight viral infections.',
        'सफेद कोशिकाएँ जो वायरल संक्रमण से लड़ती हैं।',
        'સફેદ કણો જે વાયરલ ચેપ સામે લડે છે.',
      ),
    ),
    LabTest(
      key: 'eos',
      name: 'Eosinophils',
      pattern: r'eosinophil',
      unit: '%',
      ranges: const [LabRange(1, 6)],
      meaning: const Tr(
        'White cells linked to allergies and worms.',
        'एलर्जी और कीड़ों से जुड़ी सफेद कोशिकाएँ।',
        'એલર્જી અને કૃમિ સાથે જોડાયેલા સફેદ કણો.',
      ),
    ),
    LabTest(
      key: 'mono',
      name: 'Monocytes',
      pattern: r'monocyte',
      unit: '%',
      ranges: const [LabRange(2, 10)],
      meaning: const Tr(
        'White cells that clean up germs and dead cells.',
        'सफेद कोशिकाएँ जो कीटाणु और मृत कोशिकाएँ साफ करती हैं।',
        'સફેદ કણો જે જંતુઓ અને મૃત કોષો સાફ કરે છે.',
      ),
    ),
    LabTest(
      key: 'baso',
      name: 'Basophils',
      pattern: r'basophil',
      unit: '%',
      ranges: const [LabRange(0, 2)],
      meaning: const Tr(
        'A small group of white cells involved in allergy.',
        'एलर्जी से जुड़ी सफेद कोशिकाओं का छोटा समूह।',
        'એલર્જી સાથે જોડાયેલા સફેદ કણોનો નાનો સમૂહ.',
      ),
    ),
    LabTest(
      key: 'plt',
      name: 'Platelets',
      pattern: r'platelet|\bplt\b',
      unit: '/cumm',
      ranges: const [LabRange(150000, 410000), LabRange(150, 410), LabRange(1.5, 4.1)],
      critLow: 50000,
      critHigh: 1000000,
      meaning: const Tr(
        'Help your blood clot. Very low platelets can cause bleeding (common in dengue).',
        'खून का थक्का बनाने में मदद करते हैं। बहुत कम होने पर खून बह सकता है (डेंगू में आम)।',
        'લોહી ગંઠાવામાં મદદ કરે છે. બહુ ઓછા હોય તો લોહી વહી શકે (ડેન્ગ્યુમાં સામાન્ય).',
      ),
    ),
    LabTest(
      key: 'esr',
      name: 'ESR',
      pattern: r'\besr\b|sedimentation',
      unit: 'mm/hr',
      ranges: const [LabRange(0, 15)],
      femaleRanges: const [LabRange(0, 20)],
      meaning: const Tr(
        'A general sign of inflammation in the body.',
        'शरीर में सूजन (इन्फ्लेमेशन) का सामान्य संकेत।',
        'શરીરમાં સોજા (ઇન્ફ્લેમેશન)નો સામાન્ય સંકેત.',
      ),
    ),

    // ── Sugar ──
    LabTest(
      key: 'eag',
      name: 'Estimated average glucose',
      pattern: r'average glucose|\beag\b',
      unit: 'mg/dL',
      ranges: const [LabRange(null, 117)],
      meaning: const Tr(
        'Average blood sugar worked out from HbA1c.',
        'HbA1c से निकाली गई औसत ब्लड शुगर।',
        'HbA1c પરથી ગણેલી સરેરાશ બ્લડ શુગર.',
      ),
    ),
    LabTest(
      key: 'glu_pp',
      name: 'Glucose (after meal)',
      pattern: r'post ?prandial|\bppbs\b|\bpp\b|after (meal|food)',
      unit: 'mg/dL',
      ranges: const [LabRange(null, 140)],
      critLow: 54,
      critHigh: 400,
      meaning: const Tr(
        'Blood sugar about 2 hours after eating.',
        'खाने के लगभग 2 घंटे बाद की ब्लड शुगर।',
        'જમ્યાના લગભગ 2 કલાક પછીની બ્લડ શુગર.',
      ),
    ),
    LabTest(
      key: 'glu_f',
      name: 'Glucose (fasting)',
      pattern: r'fasting|\bfbs\b|\bfbg\b',
      unit: 'mg/dL',
      ranges: const [LabRange(70, 100)],
      critLow: 54,
      critHigh: 400,
      meaning: const Tr(
        'Blood sugar after not eating for 8–10 hours. 100–125 is prediabetes; 126 or more suggests diabetes.',
        '8–10 घंटे भूखे रहने के बाद की शुगर। 100–125 प्री-डायबिटीज़; 126 या ज़्यादा डायबिटीज़ का संकेत।',
        '8–10 કલાક ભૂખ્યા રહ્યા પછીની શુગર. 100–125 પ્રી-ડાયાબિટીસ; 126 કે વધુ ડાયાબિટીસનો સંકેત.',
      ),
    ),
    LabTest(
      key: 'glu_r',
      name: 'Glucose (random)',
      pattern: r'random|\brbs\b|glucose',
      unit: 'mg/dL',
      ranges: const [LabRange(70, 140)],
      critLow: 54,
      critHigh: 400,
      meaning: const Tr(
        'Blood sugar at any time of day.',
        'दिन में किसी भी समय की ब्लड शुगर।',
        'દિવસના કોઈપણ સમયની બ્લડ શુગર.',
      ),
    ),

    // ── Lipids ──
    LabTest(
      key: 'vldl',
      name: 'VLDL',
      pattern: r'\bvldl\b',
      unit: 'mg/dL',
      ranges: const [LabRange(null, 30)],
      meaning: const Tr(
        'A type of fat carrier, made mostly of triglycerides.',
        'वसा ले जाने वाला एक प्रकार, ज़्यादातर ट्राइग्लिसराइड।',
        'ચરબી લઈ જનાર એક પ્રકાર, મોટેભાગે ટ્રાઇગ્લિસરાઇડ.',
      ),
    ),
    LabTest(
      key: 'ldl',
      name: 'LDL cholesterol',
      pattern: r'\bldl\b',
      unit: 'mg/dL',
      ranges: const [LabRange(null, 100)],
      meaning: const Tr(
        '"Bad" cholesterol. High LDL can block blood vessels over time.',
        '"खराब" कोलेस्ट्रॉल। ज़्यादा होने पर समय के साथ नसें बंद हो सकती हैं।',
        '"ખરાબ" કોલેસ્ટ્રોલ. વધારે હોય તો સમય જતાં નસો બંધ થઈ શકે.',
      ),
    ),
    LabTest(
      key: 'hdl',
      name: 'HDL cholesterol',
      pattern: r'\bhdl\b',
      unit: 'mg/dL',
      ranges: const [LabRange(40, null)],
      femaleRanges: const [LabRange(50, null)],
      meaning: const Tr(
        '"Good" cholesterol. Higher is better; exercise raises it.',
        '"अच्छा" कोलेस्ट्रॉल। ज़्यादा होना बेहतर है; व्यायाम से बढ़ता है।',
        '"સારું" કોલેસ્ટ્રોલ. વધારે હોવું સારું; કસરતથી વધે છે.',
      ),
    ),
    LabTest(
      key: 'tg',
      name: 'Triglycerides',
      pattern: r'triglyceride',
      unit: 'mg/dL',
      ranges: const [LabRange(null, 150)],
      meaning: const Tr(
        'Fat in the blood. Rises with sugar, oily food and alcohol.',
        'खून में वसा। मीठा, तला खाना और शराब से बढ़ती है।',
        'લોહીમાં ચરબી. ગળ્યું, તળેલું ખાવાથી અને દારૂથી વધે છે.',
      ),
    ),
    LabTest(
      key: 'chol',
      name: 'Total cholesterol',
      pattern: r'cholesterol',
      unit: 'mg/dL',
      ranges: const [LabRange(null, 200)],
      meaning: const Tr(
        'All the cholesterol in your blood. High levels raise heart risk.',
        'खून में कुल कोलेस्ट्रॉल। ज़्यादा होने पर दिल का खतरा बढ़ता है।',
        'લોહીમાં કુલ કોલેસ્ટ્રોલ. વધારે હોય તો હૃદયનું જોખમ વધે.',
      ),
    ),

    // ── Liver ──
    LabTest(
      key: 'bili_d',
      name: 'Bilirubin (direct)',
      pattern: r'bilirubin.*(direct|conjugated)|(direct|conjugated).*bilirubin',
      unit: 'mg/dL',
      ranges: const [LabRange(0, 0.3)],
      meaning: const Tr(
        'Part of bilirubin processed by the liver.',
        'बिलीरुबिन का वह हिस्सा जो लिवर ने प्रोसेस किया।',
        'બિલીરુબિનનો એ ભાગ જે લિવરે પ્રોસેસ કર્યો.',
      ),
    ),
    LabTest(
      key: 'bili_i',
      name: 'Bilirubin (indirect)',
      pattern: r'bilirubin.*indirect|indirect.*bilirubin',
      unit: 'mg/dL',
      ranges: const [LabRange(0.2, 0.9)],
      meaning: const Tr(
        'Bilirubin not yet processed by the liver.',
        'बिलीरुबिन जो अभी लिवर ने प्रोसेस नहीं किया।',
        'બિલીરુબિન જે હજી લિવરે પ્રોસેસ નથી કર્યું.',
      ),
    ),
    LabTest(
      key: 'bili_t',
      name: 'Bilirubin (total)',
      pattern: r'bilirubin',
      unit: 'mg/dL',
      ranges: const [LabRange(0.3, 1.2)],
      critHigh: 15,
      meaning: const Tr(
        'Yellow pigment from old red cells. High levels cause jaundice.',
        'पुरानी लाल कोशिकाओं से बना पीला पदार्थ। ज़्यादा होने पर पीलिया होता है।',
        'જૂના લાલ કણોમાંથી બનતો પીળો પદાર્થ. વધારે હોય તો કમળો થાય.',
      ),
    ),
    LabTest(
      key: 'ast',
      name: 'SGOT (AST)',
      pattern: r'sgot|\bast\b|aspartate',
      unit: 'U/L',
      ranges: const [LabRange(null, 40)],
      meaning: const Tr(
        'A liver (and muscle) enzyme. High can mean liver stress.',
        'लिवर (और मांसपेशियों) का एंज़ाइम। ज़्यादा होना लिवर पर दबाव दिखा सकता है।',
        'લિવર (અને સ્નાયુ)નું એન્ઝાઇમ. વધારે હોવું લિવર પર ભાર બતાવી શકે.',
      ),
    ),
    LabTest(
      key: 'alt',
      name: 'SGPT (ALT)',
      pattern: r'sgpt|\balt\b|alanine',
      unit: 'U/L',
      ranges: const [LabRange(null, 41)],
      femaleRanges: const [LabRange(null, 33)],
      meaning: const Tr(
        'A liver enzyme. High can mean fatty liver, alcohol or infection.',
        'लिवर का एंज़ाइम। ज़्यादा होना फैटी लिवर, शराब या संक्रमण दिखा सकता है।',
        'લિવરનું એન્ઝાઇમ. વધારે હોવું ફેટી લિવર, દારૂ કે ચેપ બતાવી શકે.',
      ),
    ),
    LabTest(
      key: 'alp',
      name: 'Alkaline phosphatase',
      pattern: r'alkaline phosphatase|\balp\b',
      unit: 'U/L',
      ranges: const [LabRange(40, 129)],
      meaning: const Tr(
        'An enzyme from the liver and bones.',
        'लिवर और हड्डियों से आने वाला एंज़ाइम।',
        'લિવર અને હાડકાંમાંથી આવતું એન્ઝાઇમ.',
      ),
    ),
    LabTest(
      key: 'alb',
      name: 'Albumin',
      pattern: r'albumin',
      unit: 'g/dL',
      ranges: const [LabRange(3.5, 5.2)],
      meaning: const Tr(
        'Main protein made by the liver; shows nutrition and liver health.',
        'लिवर से बनने वाला मुख्य प्रोटीन; पोषण और लिवर की सेहत दिखाता है।',
        'લિવર બનાવતું મુખ્ય પ્રોટીન; પોષણ અને લિવરનું સ્વાસ્થ્ય બતાવે.',
      ),
    ),
    LabTest(
      key: 'protein',
      name: 'Total protein',
      pattern: r'total protein|protein',
      unit: 'g/dL',
      ranges: const [LabRange(6.4, 8.3)],
      meaning: const Tr(
        'All protein in the blood.',
        'खून में कुल प्रोटीन।',
        'લોહીમાં કુલ પ્રોટીન.',
      ),
    ),

    // ── Kidney & salts ──
    LabTest(
      key: 'bun',
      name: 'Blood urea nitrogen',
      pattern: r'\bbun\b|urea nitrogen',
      unit: 'mg/dL',
      ranges: const [LabRange(7, 20)],
      meaning: const Tr(
        'Waste the kidneys remove; shows kidney function.',
        'किडनी जो कचरा निकालती है; किडनी का काम दिखाता है।',
        'કિડની જે કચરો કાઢે છે; કિડનીનું કામ બતાવે.',
      ),
    ),
    LabTest(
      key: 'urea',
      name: 'Urea',
      pattern: r'urea',
      unit: 'mg/dL',
      ranges: const [LabRange(17, 43)],
      meaning: const Tr(
        'Waste the kidneys remove; high can mean dehydration or kidney trouble.',
        'किडनी जो कचरा निकालती है; ज़्यादा होना पानी की कमी या किडनी की दिक्कत हो सकता है।',
        'કિડની જે કચરો કાઢે છે; વધારે હોવું પાણીની ઊણપ કે કિડનીની તકલીફ હોઈ શકે.',
      ),
    ),
    LabTest(
      key: 'creat',
      name: 'Creatinine',
      pattern: r'creatinine',
      unit: 'mg/dL',
      ranges: const [LabRange(0.7, 1.3)],
      femaleRanges: const [LabRange(0.6, 1.1)],
      critHigh: 5,
      meaning: const Tr(
        'Best simple test of how well the kidneys filter blood.',
        'किडनी खून को कितना अच्छा साफ करती है, इसका सबसे आसान टेस्ट।',
        'કિડની લોહી કેટલું સારું ગાળે છે તેનો સૌથી સરળ ટેસ્ટ.',
      ),
    ),
    LabTest(
      key: 'uric',
      name: 'Uric acid',
      pattern: r'uric',
      unit: 'mg/dL',
      ranges: const [LabRange(3.5, 7.2)],
      femaleRanges: const [LabRange(2.6, 6.0)],
      meaning: const Tr(
        'High uric acid can cause gout (painful joints) and kidney stones.',
        'ज़्यादा यूरिक एसिड से गाउट (जोड़ों में दर्द) और पथरी हो सकती है।',
        'વધારે યુરિક એસિડથી ગાઉટ (સાંધાનો દુખાવો) અને પથરી થઈ શકે.',
      ),
    ),
    LabTest(
      key: 'na',
      name: 'Sodium',
      pattern: r'sodium|\bna\b',
      unit: 'mmol/L',
      ranges: const [LabRange(136, 145)],
      critLow: 125,
      critHigh: 155,
      meaning: const Tr(
        'Salt balance in the body; affects fluids and nerves.',
        'शरीर में नमक का संतुलन; पानी और नसों पर असर डालता है।',
        'શરીરમાં મીઠાનું સંતુલન; પાણી અને નસો પર અસર કરે.',
      ),
    ),
    LabTest(
      key: 'k',
      name: 'Potassium',
      pattern: r'potassium|\bk\b',
      unit: 'mmol/L',
      ranges: const [LabRange(3.5, 5.1)],
      critLow: 2.8,
      critHigh: 6.2,
      meaning: const Tr(
        'Needed for heart and muscles; too high or too low affects the heartbeat.',
        'दिल और मांसपेशियों के लिए ज़रूरी; बहुत ज़्यादा या कम होने से धड़कन पर असर।',
        'હૃદય અને સ્નાયુ માટે જરૂરી; બહુ વધારે કે ઓછું હોય તો ધબકારા પર અસર.',
      ),
    ),
    LabTest(
      key: 'cl',
      name: 'Chloride',
      pattern: r'chloride|\bcl\b',
      unit: 'mmol/L',
      ranges: const [LabRange(98, 107)],
      meaning: const Tr(
        'A salt that keeps body fluids balanced.',
        'एक नमक जो शरीर के तरल को संतुलित रखता है।',
        'એક મીઠું જે શરીરના પ્રવાહીને સંતુલિત રાખે.',
      ),
    ),
    LabTest(
      key: 'ca',
      name: 'Calcium',
      pattern: r'calcium',
      unit: 'mg/dL',
      ranges: const [LabRange(8.6, 10.3)],
      meaning: const Tr(
        'Needed for bones, muscles and nerves.',
        'हड्डियों, मांसपेशियों और नसों के लिए ज़रूरी।',
        'હાડકાં, સ્નાયુ અને નસો માટે જરૂરી.',
      ),
    ),

    // ── Thyroid ──
    LabTest(
      key: 'tsh',
      name: 'TSH',
      pattern: r'\btsh\b|thyroid stimulating',
      unit: 'µIU/mL',
      ranges: const [LabRange(0.27, 4.2)],
      meaning: const Tr(
        'Signal from the brain to the thyroid. High TSH usually means an underactive thyroid.',
        'दिमाग से थायरॉइड को संकेत। ज़्यादा TSH का मतलब अक्सर कम काम करता थायरॉइड।',
        'મગજથી થાઇરોઇડને સંકેત. વધારે TSH એટલે મોટે ભાગે ઓછું કામ કરતું થાઇરોઇડ.',
      ),
    ),
    LabTest(
      key: 'ft4',
      name: 'Free T4',
      pattern: r'free ?t4|\bft4\b',
      unit: 'ng/dL',
      ranges: const [LabRange(0.93, 1.7)],
      meaning: const Tr(
        'Active thyroid hormone.',
        'सक्रिय थायरॉइड हार्मोन।',
        'સક્રિય થાઇરોઇડ હોર્મોન.',
      ),
    ),
    LabTest(
      key: 'ft3',
      name: 'Free T3',
      pattern: r'free ?t3|\bft3\b',
      unit: 'pg/mL',
      ranges: const [LabRange(2.0, 4.4)],
      meaning: const Tr(
        'Active thyroid hormone.',
        'सक्रिय थायरॉइड हार्मोन।',
        'સક્રિય થાઇરોઇડ હોર્મોન.',
      ),
    ),
    LabTest(
      key: 't4',
      name: 'T4',
      pattern: r'\bt4\b|thyroxine',
      unit: 'µg/dL',
      ranges: const [LabRange(5.1, 14.1)],
      meaning: const Tr(
        'Main thyroid hormone; controls metabolism.',
        'मुख्य थायरॉइड हार्मोन; शरीर की ऊर्जा नियंत्रित करता है।',
        'મુખ્ય થાઇરોઇડ હોર્મોન; શરીરની ઊર્જા નિયંત્રિત કરે.',
      ),
    ),
    LabTest(
      key: 't3',
      name: 'T3',
      pattern: r'\bt3\b|triiodothyronine',
      unit: 'ng/mL',
      ranges: const [LabRange(0.8, 2.0)],
      meaning: const Tr(
        'Thyroid hormone; controls metabolism.',
        'थायरॉइड हार्मोन; शरीर की ऊर्जा नियंत्रित करता है।',
        'થાઇરોઇડ હોર્મોન; શરીરની ઊર્જા નિયંત્રિત કરે.',
      ),
    ),

    // ── Vitamins ──
    LabTest(
      key: 'vitd',
      name: 'Vitamin D',
      pattern: r'vitamin ?d|25.?(oh|hydroxy)',
      unit: 'ng/mL',
      ranges: const [LabRange(30, 100)],
      meaning: const Tr(
        'Keeps bones strong. Low vitamin D is very common in India.',
        'हड्डियों को मज़बूत रखता है। भारत में विटामिन D की कमी बहुत आम है।',
        'હાડકાં મજબૂત રાખે. ભારતમાં વિટામિન Dની ઊણપ બહુ સામાન્ય છે.',
      ),
    ),
    LabTest(
      key: 'b12',
      name: 'Vitamin B12',
      pattern: r'b ?12|cobalamin',
      unit: 'pg/mL',
      ranges: const [LabRange(211, 911)],
      meaning: const Tr(
        'Needed for nerves and blood. Low B12 is common in vegetarians.',
        'नसों और खून के लिए ज़रूरी। शाकाहारियों में B12 की कमी आम है।',
        'નસો અને લોહી માટે જરૂરી. શાકાહારીઓમાં B12ની ઊણપ સામાન્ય છે.',
      ),
    ),
  ];
}
