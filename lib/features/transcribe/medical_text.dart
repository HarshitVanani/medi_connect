import 'dart:math' as math;

import '../../core/data/medicine_catalog.dart';
import 'common_words.dart';

/// One fix the corrector made ("azithro mice in" → "Azithromycin").
class MedicalFix {
  final String heard;
  final String fixed;

  const MedicalFix(this.heard, this.fixed);
}

/// A word that looks like a medical word but was not changed automatically.
class MedicalSuggestion {
  final String heard;
  final String suggestion;

  const MedicalSuggestion(this.heard, this.suggestion);
}

class MedicalTextResult {
  final String text;
  final List<MedicalFix> fixes;
  final List<MedicalSuggestion> suggestions;

  const MedicalTextResult(this.text, this.fixes, this.suggestions);
}

/// Cleans up English speech-to-text from a consultation, offline:
///  • medical words the recogniser split or misspelt are rebuilt
///    ("pan to pra zole" → Pantoprazole, "hyper tension" → hypertension),
///  • spelled-out tests become abbreviations ("c b c" → CBC, "h b a 1 c" → HbA1c),
///  • doses and counts become numbers ("one zero one" → 1-0-1, "five days" → 5 days),
///  • capital letter at the start, full stop at the end.
/// Ordinary words are never changed on their own (5,000 most common English
/// words are protected). Python twin and test sets: test/medical_text_test.dart.
class MedicalText {
  MedicalText._();

  static const String _termsText = 'fever cough cold headache migraine vertigo dizziness nausea vomiting diarrhoea diarrhea constipation acidity heartburn bloating indigestion gastritis gastroenteritis dysentery dehydration fatigue weakness breathlessness wheezing palpitations giddiness insomnia anxiety depression itching rash eczema psoriasis dermatitis urticaria acne fungal ringworm scabies allergy allergic sneezing sinusitis rhinitis tonsillitis pharyngitis laryngitis bronchitis pneumonia asthma tuberculosis influenza dengue malaria typhoid chikungunya jaundice hepatitis cirrhosis pancreatitis appendicitis cholecystitis gallstones hernia haemorrhoids piles fissure fistula hypertension hypotension diabetes prediabetes hypothyroidism hyperthyroidism thyroid anaemia anemia cholesterol triglycerides obesity arthritis osteoarthritis rheumatoid gout spondylitis spondylosis sciatica osteoporosis fracture sprain ligament tendon cartilage meniscus cervical lumbar thoracic conjunctivitis cataract glaucoma myopia otitis tinnitus epistaxis infection inflammation antibiotic antibiotics antiviral antifungal antihistamine analgesic painkiller probiotic multivitamin supplement deficiency haemoglobin hemoglobin platelets platelet leukocytes creatinine urea bilirubin albumin electrolytes sodium potassium calcium magnesium ferritin glucose insulin urinalysis ultrasound sonography endoscopy colonoscopy echocardiography electrocardiogram mammography biopsy angiography spirometry nebulisation nebulization nebulizer inhaler tablet tablets capsule capsules syrup suspension injection ointment cream lotion drops sachet dosage dose milligram milliliter prescription diagnosis prognosis symptoms symptom consultation follow-up physiotherapy dietician paediatrician pediatrician gynaecologist gynecologist cardiologist dermatologist orthopaedic orthopedic neurologist psychiatrist gastroenterologist endocrinologist pulmonologist nephrologist urologist ophthalmologist abdomen abdominal stomach intestine kidney kidneys liver lungs chest throat tonsils sinus spine pregnancy pregnant trimester menstruation periods menopause pcod pcos blood pressure sugar fasting';

  static const Map<String, String> _abbr = <String, String>{
    'bp': 'BP',
    'cbc': 'CBC',
    'ecg': 'ECG',
    'ekg': 'ECG',
    'mri': 'MRI',
    'ct': 'CT',
    'usg': 'USG',
    'tsh': 'TSH',
    'lft': 'LFT',
    'kft': 'KFT',
    'rft': 'RFT',
    'esr': 'ESR',
    'crp': 'CRP',
    'rbs': 'RBS',
    'fbs': 'FBS',
    'ppbs': 'PPBS',
    'hba1c': 'HbA1c',
    'uti': 'UTI',
    'copd': 'COPD',
    'gerd': 'GERD',
    'urti': 'URTI',
    'ibs': 'IBS',
    'pcos': 'PCOS',
    'pcod': 'PCOD',
    'sos': 'SOS',
    'opd': 'OPD',
    'icu': 'ICU',
    'ent': 'ENT',
    'hiv': 'HIV',
    'tb': 'TB',
    'od': 'OD',
    'bd': 'BD',
    'tds': 'TDS',
    'iv': 'IV',
    'im': 'IM',
    'ors': 'ORS',
    'b12': 'B12',
    'd3': 'D3',
    'mg': 'mg',
    'ml': 'ml',
  };

  static const Set<String> _standaloneAbbr = <String>{
    'bp', 'cbc', 'ecg', 'ekg', 'mri', 'tsh', 'lft', 'kft', 'rft', 'esr', 'crp', 'rbs', 'fbs',
    'ppbs', 'hba1c', 'uti', 'copd', 'gerd', 'urti', 'sos', 'opd', 'ors', 'usg', 'pcos', 'pcod',
  };

  static const Set<String> _edge = <String>{
    'a', 'an', 'the', 'is', 'in', 'of', 'to', 'and', 'or', 'it', 'on', 'at', 'for', 'my', 'your', 'so',
    'with', 'this', 'that', 'are', 'was', 'be', 'by', 'as', 'do', 'get', 'take', 'use',
  };

  static const Map<String, int> _units = <String, int>{
    'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8,
    'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
    'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19, 'twenty': 20, 'thirty': 30,
    'forty': 40, 'fifty': 50, 'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
  };

  static const Set<String> _countNext = <String>{
    'day', 'days', 'week', 'weeks', 'month', 'months', 'mg', 'ml', 'times', 'tablet', 'tablets',
    'puffs', 'drops', 'hours', 'years', 'year',
  };

  static final RegExp _num = RegExp(r'^\d+(\.\d+)?$');

  static Map<String, String>? _lexCache;
  static List<MapEntry<String, String>>? _lexItems;

  /// phonetic key → correct spelling: medicine names, brands, medical terms.
  static Map<String, String> get _lex {
    final Map<String, String>? c = _lexCache;
    if (c != null) return c;
    final Set<String> generic = <String>{};
    final Set<String> brands = <String>{};
    for (final MedicineEntry e in kMedicineCatalog) {
      for (final String w in e.name.split(RegExp(r'[\s+()\-,/]+'))) {
        if (w.length >= 5) generic.add(w);
      }
      brands.addAll(e.brands);
    }
    final Map<String, String> lex = <String, String>{};
    for (final String g in generic.toList()..sort()) {
      lex.putIfAbsent(phon(g), () => kCommonEnglish.contains(g.toLowerCase()) ? g.toLowerCase() : g);
    }
    for (final String b in brands.toList()..sort()) {
      final String b2 = b.replaceAll(RegExp(r'[^A-Za-z ]'), ' ').trim();
      if (b2.replaceAll(' ', '').length >= 5 && !kCommonEnglish.contains(b2.toLowerCase()) && !b2.contains(' ')) {
        lex.putIfAbsent(phon(b2), () => b2);
      }
    }
    for (final String t in _termsText.split(' ')) {
      lex.putIfAbsent(phon(t), () => t);
    }
    _lexItems = lex.entries.toList();
    return _lexCache = lex;
  }

  static String phon(String s) {
    String x = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    x = x.replaceAll('ph', 'f').replaceAll('y', 'i').replaceAll('ck', 'k').replaceAll('q', 'k');
    x = x.replaceAll(RegExp(r'c(?=[eiy])'), 's');
    x = x.replaceAll('c', 'k').replaceAll('z', 's').replaceAll('x', 'ks').replaceAll('th', 't').replaceAll('w', 'v');
    x = x.replaceAll('ae', 'e').replaceAll('oe', 'e');
    x = x.replaceAllMapped(RegExp(r'(.)\1+'), (Match m) => m[1]!);
    return x;
  }

  static int _lev(String a, String b) {
    final int m = a.length, n = b.length;
    if (m == 0) return n;
    if (n == 0) return m;
    List<int> prev = List<int>.generate(n + 1, (int i) => i);
    for (int i = 1; i <= m; i++) {
      final List<int> cur = List<int>.filled(n + 1, 0);
      cur[0] = i;
      for (int j = 1; j <= n; j++) {
        cur[j] = math.min(math.min(prev[j] + 1, cur[j - 1] + 1),
            prev[j - 1] + (a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1));
      }
      prev = cur;
    }
    return prev[n];
  }

  /// Closest medical word to the phonetic key [w] and how close (0-1).
  static (String?, double) _best(String w) {
    _lex;
    String? best;
    double bs = 0;
    for (final MapEntry<String, String> e in _lexItems!) {
      if ((e.key.length - w.length).abs() > 3) continue;
      final double s = 1 - _lev(w, e.key) / math.max(w.length, e.key.length);
      if (s > bs) {
        best = e.value;
        bs = s;
      }
    }
    return (best, bs);
  }

  static double _sim(String w) => _lex.containsKey(w) ? 1.0 : _best(w).$2;

  static bool _isEdge(String t) => _edge.contains(t) || t.length == 1;

  /// Corrects one stretch of English speech.
  static MedicalTextResult correct(String text) {
    final Map<String, String> lex = _lex;
    final List<String> toks = text
        .trim()
        .split(RegExp(r'\s+'))
        .map((String t) => t.replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9]+$'), ''))
        .toList();
    final List<String> low = toks.map((String t) => t.toLowerCase()).toList();
    final List<String> out = <String>[];
    final List<MedicalFix> fixes = <MedicalFix>[];
    final List<MedicalSuggestion> suggestions = <MedicalSuggestion>[];
    final int n = low.length;
    int i = 0;
    while (i < n) {
      final String t = low[i];
      if (t.isEmpty) {
        i++;
        continue;
      }
      // 1 · Spelled-out abbreviations: "c b c", "h b a 1 c", "b 12"
      if (t.length == 1 || (_isDigits(t) && t.length <= 2)) {
        int j = i;
        while (j < n && j - i < 6 && (low[j].length == 1 || (_isDigits(low[j]) && low[j].length <= 2))) {
          j++;
        }
        bool matched = false;
        for (int k = j; k > i + 1; k--) {
          final String cand = low.sublist(i, k).join();
          final String? a = _abbr[cand];
          if (a != null) {
            out.add(a);
            fixes.add(MedicalFix(toks.sublist(i, k).join(' '), a));
            i = k;
            matched = true;
            break;
          }
        }
        if (matched) continue;
      }
      // 2 · Abbreviation said as one word
      if (_standaloneAbbr.contains(t)) {
        out.add(_abbr[t]!);
        i++;
        continue;
      }
      // 3 · Medical words split or misspelt: every 1-4 word window is scored,
      //     the best-fitting one wins (exact beats near).
      if (!_num.hasMatch(t)) {
        (double, int, String, bool)? best;
        MedicalSuggestion? sugg;
        for (final int len in const <int>[4, 3, 2, 1]) {
          if (i + len > n) continue;
          final List<String> win = low.sublist(i, i + len);
          if (win.any((String w) => w.isEmpty || _num.hasMatch(w))) continue;
          final String w = phon(win.join());
          if (w.length < 5) continue;
          final bool allCommon = win.every(kCommonEnglish.contains);
          final bool edge0 = _isEdge(win.first);
          final bool edge1 = _isEdge(win.last);
          if (len >= 2 && (edge0 || edge1)) {
            // A small word at the edge belongs to the sentence if the window
            // without it fits (almost) as well.
            final List<List<String>> trims = <List<String>>[
              if (edge0) win.sublist(1),
              if (edge1) win.sublist(0, len - 1),
              if (edge0 && edge1 && len >= 3) win.sublist(1, len - 1),
            ];
            final double sHere = _sim(w);
            double si = 0;
            for (final List<String> inner in trims) {
              final String wi = phon(inner.join());
              if (wi.length >= 5) si = math.max(si, _sim(wi));
            }
            if (si >= 0.8 && si >= sHere - 0.05) continue;
          }
          (double, int, String, bool) cand;
          final String? exact = lex[w];
          if (exact != null) {
            if (len == 1 && t == exact.toLowerCase()) {
              cand = (1.0, 1, exact[0] == exact[0].toUpperCase() ? exact : toks[i], false);
            } else if (len >= 2 && (!allCommon || w.length >= 7)) {
              cand = (1.0, len, exact, true);
            } else if (len == 1 && !allCommon) {
              cand = (1.0, 1, exact, true);
            } else {
              continue;
            }
          } else {
            final (String?, double) b = _best(w);
            if (b.$1 == null) continue;
            double need = 0.80;
            if (allCommon) need = w.length >= 8 ? 0.88 : 1.01;
            if (len == 1 && (kCommonEnglish.contains(t) || t.length < 5)) need = 1.01;
            if (b.$2 < need) {
              if (len == 1 && b.$2 >= 0.72 && !kCommonEnglish.contains(t) && t.length >= 5) {
                sugg = MedicalSuggestion(toks[i], b.$1!);
              }
              continue;
            }
            cand = (b.$2, len, b.$1!, true);
          }
          if (best == null || cand.$1 > best.$1 || (cand.$1 == best.$1 && cand.$2 > best.$2)) best = cand;
        }
        if (best != null) {
          out.add(best.$3);
          if (best.$4) fixes.add(MedicalFix(toks.sublist(i, i + best.$2).join(' '), best.$3));
          i += best.$2;
          continue;
        }
        if (sugg != null) suggestions.add(sugg);
      }
      out.add(toks[i]);
      i++;
    }
    String s = _numbers(out.join(' '));
    s = s.replaceAll(RegExp(r'\bmilli ?grams?\b', caseSensitive: false), 'mg');
    s = s.replaceAll(RegExp(r'\bmilli ?lit(?:er|re)s?\b', caseSensitive: false), 'ml');
    s = s.replaceAll(RegExp(r'\bfollow up\b', caseSensitive: false), 'follow-up');
    s = s.replaceAll(RegExp(r'\bi\b'), 'I');
    s = s.replaceAllMapped(RegExp(r'\b(vitamin) (b|d) ?(12|3)\b', caseSensitive: false),
        (Match m) => '${m[1]} ${m[2]!.toUpperCase()}${m[3]}');
    if (s.isNotEmpty) {
      s = s[0].toUpperCase() + s.substring(1);
      if (RegExp(r'[A-Za-z0-9]$').hasMatch(s)) s = '$s.';
    }
    return MedicalTextResult(s, fixes, suggestions);
  }

  static bool _isDigits(String t) => RegExp(r'^\d+$').hasMatch(t);

  static String _numbers(String s) {
    final List<String> toks = s.split(' ');
    final List<String> out = <String>[];
    int i = 0;
    while (i < toks.length) {
      final String t = toks[i].toLowerCase();
      // Dose pattern "one zero one" / "1 0 1" (needs a zero).
      final List<String> run = <String>[];
      int j = i;
      while (j < toks.length && run.length < 4 && const <String>{'zero', 'one', 'two', '0', '1', '2'}.contains(toks[j].toLowerCase())) {
        final String x = toks[j].toLowerCase();
        run.add(x == 'zero' || x == '0' ? '0' : (x == 'one' || x == '1' ? '1' : '2'));
        j++;
      }
      if (run.length >= 3 && run.contains('0')) {
        out.add(run.join('-'));
        i = j;
        continue;
      }
      // "five hundred", "sixty thousand", "twenty five", "five days"
      final int? u = _units[t];
      if (u != null) {
        int v = u;
        j = i + 1;
        if (j < toks.length && toks[j].toLowerCase() == 'hundred') {
          v *= 100;
          j++;
          final int? add = j < toks.length ? _units[toks[j].toLowerCase()] : null;
          if (add != null && add >= 10) {
            v += add;
            j++;
          }
        } else if (j < toks.length && toks[j].toLowerCase() == 'thousand') {
          v *= 1000;
          j++;
        } else if (v >= 20 && j < toks.length) {
          final int? add = _units[toks[j].toLowerCase()];
          if (add != null && add > 0 && add < 10) {
            v += add;
            j++;
          }
        }
        final String nxt = j < toks.length ? toks[j].toLowerCase().replaceAll(RegExp(r'[.,]'), '') : '';
        if (j > i + 1 || _countNext.contains(nxt)) {
          out.add('$v');
          i = j;
          continue;
        }
      }
      out.add(toks[i]);
      i++;
    }
    return out.join(' ');
  }
}
