import 'dart:math' as math;

import '../../core/data/medicine_catalog.dart';
import 'medical_text.dart';

/// Hindi and Gujarati version of [MedicalText].
///
/// Phones type English medicine names in Devanagari or Gujarati script
/// ("पैरासिटामोल", "પેરાસિટામોલ"). This transliterates each word, compares its
/// consonant skeleton with the medicine list and writes the English name
/// (Paracetamol). Tests said as English letters become abbreviations
/// (बीपी → BP, સીબીસી → CBC), doses become numbers (एक शून्य एक → 1-0-1,
/// पांच दिन → 5 दिन). Other words are left exactly as said.
/// Python twin and tests: test/medical_text_indic_test.dart.
class MedicalTextIndic {
  MedicalTextIndic._();

  static const Map<String, String> _cons = {
    'क': 'k',
    'ख': 'kh',
    'ग': 'g',
    'घ': 'gh',
    'ङ': 'n',
    'च': 'ch',
    'छ': 'chh',
    'ज': 'j',
    'झ': 'jh',
    'ञ': 'n',
    'ट': 't',
    'ठ': 'th',
    'ड': 'd',
    'ढ': 'dh',
    'ण': 'n',
    'त': 't',
    'थ': 'th',
    'द': 'd',
    'ध': 'dh',
    'न': 'n',
    'प': 'p',
    'फ': 'ph',
    'ब': 'b',
    'भ': 'bh',
    'म': 'm',
    'य': 'y',
    'र': 'r',
    'ल': 'l',
    'ळ': 'l',
    'व': 'v',
    'श': 'sh',
    'ष': 'sh',
    'स': 's',
    'ह': 'h',
    'क़': 'k',
    'ख़': 'kh',
    'ग़': 'g',
    'ज़': 'z',
    'ड़': 'r',
    'ढ़': 'rh',
    'फ़': 'f',
    'य़': 'y',
  };
  static const Map<String, String> _vow = {
    'अ': 'a',
    'आ': 'aa',
    'इ': 'i',
    'ई': 'ii',
    'उ': 'u',
    'ऊ': 'uu',
    'ऋ': 'ri',
    'ए': 'e',
    'ऐ': 'ai',
    'ओ': 'o',
    'औ': 'au',
    'ऑ': 'o',
    'ऍ': 'e',
  };
  static const Map<String, String> _matra = {
    'ा': 'aa',
    'ि': 'i',
    'ी': 'ii',
    'ु': 'u',
    'ू': 'uu',
    'ृ': 'ri',
    'े': 'e',
    'ै': 'ai',
    'ो': 'o',
    'ौ': 'au',
    'ॉ': 'o',
    'ॅ': 'e',
  };
  static const Map<String, String> _nuktaBase = {
    'क': 'क़',
    'ख': 'ख़',
    'ग': 'ग़',
    'ज': 'ज़',
    'ड': 'ड़',
    'ढ': 'ढ़',
    'फ': 'फ़',
    'य': 'य़',
  };
  static const Map<String, String> _letters = {
    'ए': 'a',
    'बी': 'b',
    'सी': 'c',
    'डी': 'd',
    'ई': 'e',
    'एफ': 'f',
    'जी': 'g',
    'एच': 'h',
    'आई': 'i',
    'जे': 'j',
    'के': 'k',
    'एल': 'l',
    'एम': 'm',
    'एन': 'n',
    'ओ': 'o',
    'पी': 'p',
    'क्यू': 'q',
    'आर': 'r',
    'एस': 's',
    'टी': 't',
    'यू': 'u',
    'यु': 'u',
    'वी': 'v',
    'डब्ल्यू': 'w',
    'डबल्यु': 'w',
    'एक्स': 'x',
    'वाई': 'y',
    'वाय': 'y',
    'जेड': 'z',
    'झेड': 'z',
    'ज़ेड': 'z',
  };
  static const Map<String, int> _num = {
    'शून्य': 0,
    'जीरो': 0,
    'ज़ीरो': 0,
    'झीरो': 0,
    'एक': 1,
    'दो': 2,
    'बे': 2,
    'तीन': 3,
    'त्रण': 3,
    'चार': 4,
    'पांच': 5,
    'पाँच': 5,
    'छह': 6,
    'छः': 6,
    'छ': 6,
    'सात': 7,
    'आठ': 8,
    'नौ': 9,
    'नव': 9,
    'दस': 10,
    'ग्यारह': 11,
    'अगियार': 11,
    'बारह': 12,
    'तेरह': 13,
    'चौदह': 14,
    'पंद्रह': 15,
    'पंदर': 15,
    'बीस': 20,
    'वीस': 20,
    'इक्कीस': 21,
    'पच्चीस': 25,
    'तीस': 30,
    'त्रीस': 30,
    'चालीस': 40,
    'पचास': 50,
    'साठ': 60,
    'सत्तर': 70,
    'सित्तेर': 70,
    'पचहत्तर': 75,
    'अस्सी': 80,
    'एंसी': 80,
    'नब्बे': 90,
    'नेवुं': 90,
  };
  static const Set<String> _hundred = <String>{'सो', 'सौ'};
  static const Set<String> _thousand = <String>{'हज़ार', 'हजार'};
  static const Set<String> _countNext = <String>{'अठवाडिया', 'अठवाडियुं', 'एमजी', 'गोलियां', 'गोली', 'गोळी', 'दिन', 'दिनों', 'दिवस', 'महिना', 'महिने', 'महीना', 'महीने', 'महीनों', 'मिलिग्राम', 'मिलीग्राम', 'सप्ताह', 'हफ़्ते', 'हफ्ता', 'हफ्ते'};
  static const Map<String, String> _unit = {
    'एमजी': 'mg',
    'मिलीग्राम': 'mg',
    'मिलिग्राम': 'mg',
    'एमएल': 'ml',
    'मिलीलीटर': 'ml',
  };
  static const Map<String, String> _abbr = <String, String>{
    'bp': 'BP', 'cbc': 'CBC', 'ecg': 'ECG', 'ekg': 'ECG', 'mri': 'MRI', 'ct': 'CT', 'usg': 'USG',
    'tsh': 'TSH', 'lft': 'LFT', 'kft': 'KFT', 'rft': 'RFT', 'esr': 'ESR', 'crp': 'CRP', 'rbs': 'RBS',
    'fbs': 'FBS', 'ppbs': 'PPBS', 'uti': 'UTI', 'copd': 'COPD', 'gerd': 'GERD', 'sos': 'SOS', 'opd': 'OPD',
    'icu': 'ICU', 'ent': 'ENT', 'hiv': 'HIV', 'tb': 'TB', 'ors': 'ORS',
  };
  static const String _virama = '्';
  static const String _nukta = '़';

  static final RegExp _indic = RegExp(r'[\u0900-\u097F]');
  static final RegExp _numRe = RegExp(r'^[\d.]+$');

  /// Gujarati letters → Devanagari (same layout, 0x180 apart); Indian digits → 0-9.
  static String toDeva(String s) {
    final StringBuffer b = StringBuffer();
    for (final int o in s.runes) {
      if (o >= 0x0A80 && o <= 0x0AFF) {
        b.writeCharCode(o - 0x180);
      } else if (o >= 0x0966 && o <= 0x096F) {
        b.writeCharCode(0x30 + o - 0x0966);
      } else if (o >= 0x0AE6 && o <= 0x0AEF) {
        b.writeCharCode(0x30 + o - 0x0AE6);
      } else {
        b.writeCharCode(o);
      }
    }
    String t = b.toString();
    _nuktaBase.forEach((String a, String c) => t = t.replaceAll('$a$_nukta', c));
    return t;
  }

  static String translit(String w) {
    final List<String> ch = w.characters();
    final StringBuffer out = StringBuffer();
    int i = 0;
    while (i < ch.length) {
      final String c = ch[i];
      final String nxt = i + 1 < ch.length ? ch[i + 1] : '';
      final String? k = _cons[c];
      if (k != null) {
        out.write(k);
        final String? m = _matra[nxt];
        if (m != null) {
          out.write(m);
          i += 2;
          continue;
        }
        if (nxt == _virama) {
          i += 2;
          continue;
        }
        out.write('a');
        i++;
        continue;
      }
      final String? v = _vow[c];
      if (v != null) {
        out.write(v);
      } else if (c == 'ं' || c == 'ँ') {
        out.write('n');
      } else if (c == 'ः') {
        out.write('h');
      } else {
        out.write(c);
      }
      i++;
    }
    String s = out.toString();
    if (s.endsWith('a') && s.length > 2 && !s.endsWith('aa')) s = s.substring(0, s.length - 1);
    return s;
  }

  static String skel(String latin, {bool english = false}) {
    String s = latin.toLowerCase();
    if (english) {
      s = s.replaceAll(RegExp(r'c(?=[eiy])'), 's');
      s = s.replaceAll('ph', 'f').replaceAll('c', 'k').replaceAll('q', 'k').replaceAll('x', 'ks').replaceAll('z', 'j');
    }
    s = s
        .replaceAll('chh', 'c')
        .replaceAll('ch', 'c')
        .replaceAll('sh', 's')
        .replaceAll('kh', 'k')
        .replaceAll('gh', 'g')
        .replaceAll('jh', 'j')
        .replaceAll('th', 't')
        .replaceAll('dh', 'd')
        .replaceAll('ph', 'f')
        .replaceAll('bh', 'b')
        .replaceAll('rh', 'r')
        .replaceAll('z', 'j')
        .replaceAll('w', 'v')
        .replaceAll('q', 'k');
    s = s.replaceAll(RegExp(r'[^a-z]'), '').replaceAll(RegExp(r'[aeiouy]'), '');
    return s.replaceAllMapped(RegExp(r'(.)\1+'), (Match m) => m[1]!);
  }

  static String loose(String latin, {bool english = false}) {
    String s = latin.toLowerCase();
    if (english) s = s.replaceAll(RegExp(r'c(?=[eiy])'), 's').replaceAll('c', 'k');
    s = s.replaceAll('aa', 'a').replaceAll('ii', 'i').replaceAll('uu', 'u');
    return s.replaceAll(RegExp(r'[^a-z]'), '');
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

  static List<(String, String, String)>? _lexCache;

  /// (skeleton, loose spelling, English name) for every medicine name and brand.
  static List<(String, String, String)> get _lex {
    final List<(String, String, String)>? c = _lexCache;
    if (c != null) return c;
    final Set<String> generic = <String>{};
    final Set<String> brands = <String>{};
    for (final MedicineEntry e in kMedicineCatalog) {
      for (final String w in e.name.split(RegExp(r'[\s+()\-,/]+'))) {
        if (w.length >= 5) generic.add(w);
      }
      brands.addAll(e.brands);
    }
    final List<String> names = <String>[...generic.toList()..sort()];
    for (final String b in brands.toList()..sort()) {
      final String b2 = b.replaceAll(RegExp(r'[^A-Za-z ]'), ' ').trim();
      if (!b2.contains(' ') && b2.length >= 4) names.add(b2);
    }
    return _lexCache = <(String, String, String)>[
      for (final String nm in names) (skel(nm, english: true), loose(nm, english: true), nm),
    ];
  }

  static String? _match(String latin, int pieces) {
    final String sk = skel(latin), lo = loose(latin);
    String? best;
    double bs = 0;
    for (final (String, String, String) e in _lex) {
      if (lo == e.$2 && (pieces == 1 || sk.length >= 5)) return e.$3;
      if (sk.length >= 4 && e.$1.length >= 4) {
        double s;
        if (sk == e.$1 && (pieces == 1 || sk.length >= 5)) {
          s = 0.99 - 0.001 * _lev(lo, e.$2);
        } else if (pieces == 1 && sk.length >= 5 && e.$1.length >= 5 && _lev(sk, e.$1) <= 1) {
          s = 0.9 - 0.001 * _lev(lo, e.$2);
        } else {
          continue;
        }
        if (s > bs) {
          best = e.$3;
          bs = s;
        }
      }
    }
    return best;
  }

  static List<String>? _letterKeys;

  /// 'सीबीसी' → 'cbc' when the whole word is English letter names.
  static String? _asLetters(String word) {
    final List<String> keys = _letterKeys ??= (_letters.keys.toList()..sort((String a, String b) => b.length - a.length));
    final StringBuffer out = StringBuffer();
    int i = 0;
    while (i < word.length) {
      String? hit;
      for (final String k in keys) {
        if (word.startsWith(k, i)) {
          hit = k;
          break;
        }
      }
      if (hit == null) return null;
      out.write(_letters[hit]);
      i += hit.length;
    }
    return out.toString();
  }

  static MedicalTextResult correct(String text) {
    final List<String> toks = text.trim().split(RegExp(r'\s+')).where((String t) => t.isNotEmpty).toList();
    final List<String> deva = toks.map(toDeva).toList();
    final List<String> out = <String>[];
    final List<MedicalFix> fixes = <MedicalFix>[];
    final int n = toks.length;
    int i = 0;
    while (i < n) {
      final String d = deva[i];
      if (_numRe.hasMatch(d)) {
        out.add(d);
        i++;
        continue;
      }
      final String? u = _unit[d];
      if (u != null) {
        out.add(u);
        i++;
        continue;
      }
      if (d.length >= 2) {
        final String? l = _asLetters(d);
        final String? a = l == null ? null : _abbr[l];
        if (a != null && l!.length >= 2) {
          out.add(a);
          fixes.add(MedicalFix(toks[i], a));
          i++;
          continue;
        }
      }
      bool done = false;
      if (_indic.hasMatch(d)) {
        for (final int len in const <int>[3, 2, 1]) {
          if (i + len > n) continue;
          final List<String> win = deva.sublist(i, i + len);
          if (win.any((String x) => !_indic.hasMatch(x))) continue;
          final String? nm = _match(win.map(translit).join(), len);
          if (nm != null) {
            out.add(nm);
            fixes.add(MedicalFix(toks.sublist(i, i + len).join(' '), nm));
            i += len;
            done = true;
            break;
          }
        }
      }
      if (done) continue;
      out.add(toks[i]);
      i++;
    }
    return MedicalTextResult(_numbers(out.join(' ')), fixes, const <MedicalSuggestion>[]);
  }

  static String _numbers(String s) {
    final List<String> toks = s.split(' ');
    final List<String> out = <String>[];
    int i = 0;
    while (i < toks.length) {
      final String d = toDeva(toks[i]);
      final List<String> run = <String>[];
      int j = i;
      while (j < toks.length && run.length < 4) {
        final int? v = _num[toDeva(toks[j])];
        if (v == null || v > 2) break;
        run.add('$v');
        j++;
      }
      if (run.length >= 3 && run.contains('0')) {
        out.add(run.join('-'));
        i = j;
        continue;
      }
      final int? v0 = _num[d];
      if (v0 != null) {
        int v = v0;
        j = i + 1;
        if (j < toks.length && _hundred.contains(toDeva(toks[j]))) {
          v *= 100;
          j++;
          final int? add = j < toks.length ? _num[toDeva(toks[j])] : null;
          if (add != null && add >= 10) {
            v += add;
            j++;
          }
        } else if (j < toks.length && _thousand.contains(toDeva(toks[j]))) {
          v *= 1000;
          j++;
        }
        final String nxt = j < toks.length ? toDeva(toks[j]) : '';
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

extension on String {
  /// Unicode code points as strings (Devanagari letters are single code points).
  List<String> characters() => runes.map(String.fromCharCode).toList();
}
