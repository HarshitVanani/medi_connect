import '../explainer/explain_lang.dart';

/// What the AI says about one finding.
class XrayBand {
  XrayBand._();

  static const String likely = 'likely';
  static const String unsure = 'unsure';
  static const String unlikely = 'unlikely';

  static int order(String b) => b == likely ? 0 : (b == unsure ? 1 : 2);

  static const Tr _likely = Tr('Likely', 'संभावित', 'સંભવિત');
  static const Tr _unsure = Tr('AI unsure', 'AI निश्चित नहीं', 'AI ચોક્કસ નથી');
  static const Tr _unlikely = Tr('Unlikely', 'संभावना कम', 'શક્યતા ઓછી');

  static String label(String b, ExplainLang l) =>
      (b == likely ? _likely : (b == unsure ? _unsure : _unlikely)).of(l);
}

/// Names and short explanations of the 9 findings (English / Hindi / Gujarati).
class XrayText {
  XrayText._();

  static const Map<String, Tr> names = <String, Tr>{
    'consolidation': Tr('Pneumonia / consolidation', 'निमोनिया / फेफड़े में जमाव', 'ન્યુમોનિયા / ફેફસાંમાં જમાવ'),
    'effusion': Tr('Fluid around the lung', 'फेफड़े के चारों ओर पानी', 'ફેફસાંની આસપાસ પાણી'),
    'cardiomegaly': Tr('Enlarged heart', 'बढ़ा हुआ दिल', 'મોટું થયેલું હૃદય'),
    'pneumothorax': Tr('Collapsed lung (air leak)', 'फेफड़ा सिकुड़ना (हवा का रिसाव)', 'ફેફસું સંકોચાવું (હવાનું લીકેજ)'),
    'nodule_mass': Tr('Nodule or mass', 'गांठ या मास', 'ગાંઠ અથવા માસ'),
    'atelectasis': Tr('Part of the lung not fully open', 'फेफड़े का हिस्सा पूरा न खुलना', 'ફેફસાંનો ભાગ પૂરો ન ખૂલવો'),
    'edema': Tr('Fluid in the lungs', 'फेफड़ों में पानी', 'ફેફસાંમાં પાણી'),
    'tb': Tr('Signs of tuberculosis (TB)', 'टीबी के संकेत', 'ટીબીના સંકેત'),
    'abnormal': Tr('Anything abnormal', 'कुछ असामान्य', 'કંઈક અસામાન્ય'),
  };

  static String name(String key, ExplainLang l) => names[key]?.of(l) ?? key;

  static const Tr notChest = Tr(
    'This does not look like a chest X-ray, so the AI did not read it.',
    'यह छाती का एक्स-रे नहीं लगता, इसलिए AI ने इसे नहीं पढ़ा।',
    'આ છાતીનો એક્સ-રે લાગતો નથી, તેથી AI એ તેને વાંચ્યો નથી.',
  );
  static const Tr experimentalTb = Tr(
    'The TB check is still experimental: it can react to unusual images. The doctor must confirm.',
    'टीबी जाँच अभी प्रायोगिक है: यह असामान्य तस्वीरों पर भी प्रतिक्रिया दे सकती है। डॉक्टर पुष्टि करेंगे।',
    'ટીબી તપાસ હજી પ્રાયોગિક છે: તે અસામાન્ય ચિત્રો પર પણ પ્રતિક્રિયા આપી શકે. ડૉક્ટર પુષ્ટિ કરશે.',
  );
  static const Tr disclaimer = Tr(
    'AI suggestions reviewed by your doctor. They are not a diagnosis; follow your doctor\'s advice.',
    'AI के सुझाव, जिन्हें आपके डॉक्टर ने देखा है। यह निदान नहीं है; डॉक्टर की सलाह मानें।',
    'AI ના સૂચનો, જે તમારા ડૉક્ટરે જોયા છે. આ નિદાન નથી; ડૉક્ટરની સલાહ માનો.',
  );
  static const Tr noSignsOf = Tr('No clear signs of', 'इनके स्पष्ट संकेत नहीं', 'આના સ્પષ્ટ સંકેત નથી');
}

class XrayFinding {
  final String key;
  final double p;
  final String band;
  final List<double> cam; // 7 × 7 heatmap, row by row

  const XrayFinding({required this.key, required this.p, required this.band, this.cam = const <double>[]});

  bool get experimental => key == 'tb';

  /// Rough place of the strongest evidence, in the patient's terms
  /// (the image's left side is the patient's RIGHT side).
  String get area {
    if (cam.length != 49) return '';
    int best = 0;
    for (int i = 1; i < 49; i++) {
      if (cam[i] > cam[best]) best = i;
    }
    final int y = best ~/ 7, x = best % 7;
    final String side = x < 3 ? 'right' : (x > 3 ? 'left' : 'central');
    final String level = y <= 1 ? 'upper' : (y >= 5 ? 'lower' : 'middle');
    return side == 'central' ? 'the $level central chest' : 'the $side $level lung';
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'key': key,
        'p': double.parse(p.toStringAsFixed(4)),
        'band': band,
        'cam': cam.map((double v) => double.parse(v.toStringAsFixed(3))).toList(),
      };

  factory XrayFinding.fromMap(Map<String, dynamic> m) => XrayFinding(
        key: (m['key'] as String?) ?? '',
        p: (m['p'] as num?)?.toDouble() ?? 0,
        band: (m['band'] as String?) ?? XrayBand.unsure,
        cam: ((m['cam'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<num>()
            .map((num v) => v.toDouble())
            .toList(),
      );
}

/// The AI reading of one X-ray page, saved on the report.
class XrayAiResult {
  /// 'chest' | 'other_xray' | 'not_xray' | 'uncertain'
  final String verdict;
  final double pChest;
  final List<XrayFinding> findings;
  final int page;

  /// The square the doctor cropped, as fractions of the page:
  /// [left, top, width, height]. null = centre square of the whole page.
  final List<double>? crop;
  final bool approved; // doctor chose what the patient sees
  final String model;

  /// Doctor's decision for the patient: 'normal' | 'discuss' | 'attention'.
  final String? outcome;

  /// Finding whose heatmap the doctor chose to show the patient (null = none).
  final String? sharedKey;

  const XrayAiResult({
    required this.verdict,
    required this.pChest,
    required this.findings,
    required this.page,
    this.crop,
    this.approved = false,
    this.model = 'chest_gate v1 + chest_findings v1',
    this.outcome,
    this.sharedKey,
  });

  bool get isChest => verdict == 'chest';

  XrayFinding? get overall {
    for (final XrayFinding f in findings) {
      if (f.key == 'abnormal') return f;
    }
    return null;
  }

  /// Findings without the overall one, most important first.
  List<XrayFinding> get details => findings.where((XrayFinding f) => f.key != 'abnormal').toList()
    ..sort((XrayFinding a, XrayFinding b) {
      final int c = XrayBand.order(a.band).compareTo(XrayBand.order(b.band));
      if (c != 0) return c;
      if (a.experimental != b.experimental) return a.experimental ? 1 : -1; // TB last in its group
      return b.p.compareTo(a.p);
    });

  int count(String band) => details.where((XrayFinding f) => f.band == band).length;

  /// "AI: 1 likely · 2 unsure"
  String get counts {
    if (!isChest) return 'AI: not a chest X-ray';
    final int li = count(XrayBand.likely), un = count(XrayBand.unsure);
    if (li == 0 && un == 0) return 'AI: no clear findings';
    return 'AI: ${[if (li > 0) '$li likely', if (un > 0) '$un unsure'].join(' · ')}';
  }

  /// Plain summary the doctor can add to the note.
  String summary(ExplainLang l) {
    if (!isChest) return XrayText.notChest.of(l);
    String names(String band) =>
        details.where((XrayFinding f) => f.band == band).map((XrayFinding f) => XrayText.name(f.key, l)).join(', ');
    final List<String> parts = <String>[];
    final String li = names(XrayBand.likely), un = names(XrayBand.unsure);
    if (li.isNotEmpty) parts.add('${XrayBand.label(XrayBand.likely, l)}: $li.');
    if (un.isNotEmpty) parts.add('${XrayBand.label(XrayBand.unsure, l)}: $un.');
    final String no = names(XrayBand.unlikely);
    if (no.isNotEmpty) parts.add('${XrayText.noSignsOf.of(l)}: $no.');
    return 'AI X-ray reading. ${parts.join(' ')}';
  }

  /// Doctor's decision: [outcome] null = keep the AI private (patient sees only the note).
  XrayAiResult withOutcome(String? outcome, {String? sharedKey}) => XrayAiResult(
      verdict: verdict, pChest: pChest, findings: findings, page: page, crop: crop,
      approved: outcome != null, model: model, outcome: outcome, sharedKey: outcome == null ? null : sharedKey);

  XrayAiResult withCrop(List<double>? c) => XrayAiResult(
      verdict: verdict, pChest: pChest, findings: findings, page: page, crop: c,
      approved: approved, model: model, outcome: outcome, sharedKey: sharedKey);

  XrayFinding? finding(String? key) {
    for (final XrayFinding f in findings) {
      if (f.key == key) return f;
    }
    return null;
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'verdict': verdict,
        'pChest': double.parse(pChest.toStringAsFixed(4)),
        'findings': findings.map((XrayFinding f) => f.toMap()).toList(),
        'page': page,
        'approved': approved,
        'model': model,
        if (outcome != null) 'outcome': outcome,
        if (sharedKey != null) 'sharedKey': sharedKey,
        if (crop != null) 'crop': crop!.map((double v) => double.parse(v.toStringAsFixed(4))).toList(),
      };

  static XrayAiResult? fromMap(Object? o) {
    if (o is! Map) return null;
    final Map<String, dynamic> m = Map<String, dynamic>.from(o);
    return XrayAiResult(
      verdict: (m['verdict'] as String?) ?? 'uncertain',
      pChest: (m['pChest'] as num?)?.toDouble() ?? 0,
      findings: ((m['findings'] as List<dynamic>?) ?? <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> f) => XrayFinding.fromMap(Map<String, dynamic>.from(f)))
          .toList(),
      page: (m['page'] as num?)?.toInt() ?? 0,
      approved: m['approved'] == true,
      model: (m['model'] as String?) ?? '',
      outcome: m['outcome'] as String?,
      sharedKey: m['sharedKey'] as String?,
      crop: (m['crop'] is List && (m['crop'] as List<dynamic>).length == 4)
          ? (m['crop'] as List<dynamic>).map((dynamic v) => (v as num).toDouble()).toList()
          : null,
    );
  }
}

/// The one thing the patient sees: the doctor's decision, in plain words.
class XrayOutcome {
  XrayOutcome._();

  static const String normal = 'normal';
  static const String discuss = 'discuss';
  static const String attention = 'attention';
  static const List<String> all = <String>[normal, discuss, attention];

  static const Map<String, Tr> titles = <String, Tr>{
    normal: Tr('Your X-ray looks normal', 'आपका एक्स-रे सामान्य दिखता है', 'તમારો એક્સ-રે સામાન્ય દેખાય છે'),
    discuss: Tr('Your doctor wants to discuss this X-ray', 'डॉक्टर इस एक्स-रे के बारे में आपसे बात करना चाहते हैं',
        'ડૉક્ટર આ એક્સ-રે વિશે તમારી સાથે વાત કરવા માંગે છે'),
    attention: Tr('Your X-ray needs attention', 'आपके एक्स-रे पर ध्यान देने की ज़रूरत है', 'તમારા એક્સ-રે પર ધ્યાન આપવાની જરૂર છે'),
  };
  static const Map<String, Tr> subtitles = <String, Tr>{
    normal: Tr('Your doctor found no problem.', 'डॉक्टर को कोई समस्या नहीं मिली।', 'ડૉક્ટરને કોઈ સમસ્યા મળી નથી.'),
    discuss: Tr('Nothing urgent. It will be explained at your next visit.',
        'कोई जल्दी नहीं। अगली मुलाकात में समझाया जाएगा।', 'કોઈ ઉતાવળ નથી. આગલી મુલાકાતમાં સમજાવવામાં આવશે.'),
    attention: Tr('Please contact your doctor soon.', 'कृपया जल्द ही अपने डॉक्टर से संपर्क करें।',
        'કૃપા કરીને જલ્દી ડૉક્ટરનો સંપર્ક કરો.'),
  };
  static const Tr markedArea = Tr('Area your doctor marked', 'डॉक्टर द्वारा चिह्नित हिस्सा', 'ડૉક્ટરે ચિહ્નિત કરેલો ભાગ');
  static const Tr checkedBy = Tr(
    'Checked by your doctor, with help from an AI tool.',
    'आपके डॉक्टर ने AI की मदद से जाँच की।',
    'તમારા ડૉક્ટરે AI ની મદદથી તપાસ કરી.',
  );

  static String title(String o, ExplainLang l) => titles[o]?.of(l) ?? '';
  static String subtitle(String o, ExplainLang l) => subtitles[o]?.of(l) ?? '';

  /// Doctor-facing short labels.
  static String doctorLabel(String o) => o == normal
      ? 'Looks normal'
      : o == discuss
          ? 'Discuss at next visit'
          : 'Needs attention';

  /// What the AI suggests, and why (for the doctor).
  static ({String outcome, String reason}) suggest(XrayAiResult r) {
    final List<XrayFinding> likely =
        r.details.where((XrayFinding f) => f.band == XrayBand.likely).toList();
    final XrayFinding? overall = r.overall;
    if (likely.isNotEmpty) {
      final XrayFinding f = likely.first;
      final String where = f.area.isEmpty ? '' : ' around ${f.area}';
      return (outcome: attention, reason: 'check ${XrayText.name(f.key, ExplainLang.en).toLowerCase()}$where');
    }
    if (overall != null && overall.band == XrayBand.likely) {
      return (outcome: attention, reason: 'the X-ray looks abnormal overall');
    }
    if (overall != null && overall.band == XrayBand.unlikely) {
      return (outcome: normal, reason: 'no clear signs of any of the 9 findings');
    }
    final List<XrayFinding> unsure = r.details
        .where((XrayFinding f) => f.band == XrayBand.unsure && !f.experimental)
        .toList();
    final String top = unsure.isEmpty
        ? ''
        : ' (strongest hint: ${XrayText.name(unsure.first.key, ExplainLang.en).toLowerCase()})';
    return (outcome: discuss, reason: 'the AI is unsure$top');
  }
}
