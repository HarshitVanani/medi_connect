import 'dart:math' as math;

import '../../../core/data/medicine_catalog.dart';

/// What the doctor said, understood as one prescription line.
/// Fields the doctor did not say are null (or '' for strength).
class VoiceRxResult {
  final String heard;
  final MedicineEntry? medicine;
  final double nameConfidence; // 1.0 = exact name/brand, lower = near match
  final String strength;
  final String? frequency; // 1-0-1 … or SOS
  final int? days; // 0 = ongoing
  final String? timing; // After food / Before food / With food / Bedtime / Any time
  final String notes;

  const VoiceRxResult({
    required this.heard,
    required this.medicine,
    required this.nameConfidence,
    required this.strength,
    required this.frequency,
    required this.days,
    required this.timing,
    required this.notes,
  });

  /// The medicine name was matched exactly (not a near match).
  bool get nameSure => medicine != null && nameConfidence >= 0.999;
}

/// Turns a spoken prescription line into structured fields, offline.
///
/// "Azithro mycin five hundred, one zero zero, for three days, before food"
///   → Azithromycin Tablet · 500 mg · 1-0-0 · 3 days · Before food
///
/// How: number words → digits, then the medicine is matched against the
/// catalog's names and brands (sound-alike spelling, joined words), then
/// strength, frequency, duration and timing are read from the rest.
/// Python twin and test sets: test/voice_rx_parser_test.dart.
class VoiceRxParser {
  VoiceRxParser._();

  static const Map<String, int> _units = <String, int>{
    'zero': 0, 'oh': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6,
    'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12, 'thirteen': 13,
    'fourteen': 14, 'fifteen': 15, 'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
  };
  static const Map<String, int> _tens = <String, int>{
    'twenty': 20, 'thirty': 30, 'forty': 40, 'fourty': 40, 'fifty': 50, 'sixty': 60,
    'seventy': 70, 'eighty': 80, 'ninety': 90,
  };
  static const Map<String, String> _formWords = <String, String>{
    'tablet': 'Tablet', 'tablets': 'Tablet', 'tab': 'Tablet', 'capsule': 'Capsule',
    'capsules': 'Capsule', 'cap': 'Capsule', 'syrup': 'Syrup', 'suspension': 'Syrup',
    'drops': 'Drops', 'drop': 'Drops', 'cream': 'Cream', 'ointment': 'Ointment', 'gel': 'Gel',
    'inhaler': 'Inhaler', 'puffs': 'Inhaler', 'sachet': 'Sachet', 'powder': 'Sachet',
    'lotion': 'Lotion', 'solution': 'Solution', 'mouthwash': 'Mouthwash',
  };
  static const Set<String> _filler = <String>{
    'tablet', 'tablets', 'tab', 'capsule', 'capsules', 'cap', 'syrup', 'suspension', 'drops',
    'drop', 'cream', 'ointment', 'gel', 'inhaler', 'sachet', 'powder', 'lotion', 'solution',
    'mouthwash', 'give', 'take', 'apply', 'the', 'of', 'and', 'a', 'an', 'mg', 'mcg', 'ml', 'g',
    'iu', 'for', 'eye', 'nasal', 'mouth', 'wash', 'gargle', 'per', 'puff', 'puffs', 'with', 'water',
  };
  static const Map<String, String> _unitWords = <String, String>{
    'milligram': 'mg', 'milligrams': 'mg', 'mgs': 'mg', 'micrograms': 'mcg', 'microgram': 'mcg',
    'mcgs': 'mcg', 'millilitre': 'ml', 'milliliter': 'ml', 'grams': 'g', 'gram': 'g', 'gm': 'g',
    'units': 'iu', 'unit': 'iu', 'percent': '%', 'meals': 'meal', 'foods': 'food',
  };

  static final RegExp _isNum = RegExp(r'^\d+(\.\d+)?$');
  static final RegExp _isInt = RegExp(r'^\d+$');

  // ------------------------------------------------------------ public API

  static VoiceRxResult parse(String text, {Map<String, int> usage = const <String, int>{}}) {
    final List<String> toks = normalize(text);
    final List<bool> used = List<bool>.filled(toks.length, false);
    final String joined = ' ${toks.join(' ')} ';

    // 1 · Medicine
    MedicineEntry? entry;
    double confidence = 0;
    final _Match? m = _findMedicine(toks, usage);
    if (m != null) {
      for (int k = m.start; k < m.end; k++) {
        // A number inside a brand name ("Pan 40") is still the strength.
        if (!_isNum.hasMatch(toks[k])) used[k] = true;
      }
      String generic = kMedicineCatalog[m.index].name;
      confidence = m.sim;
      String? spokenForm;
      for (final String t in toks) {
        final String? f = _formWords[t];
        if (f != null) {
          spokenForm = f;
          if (t == 'drops' || t == 'drop' || f != 'Tablet') break;
        }
      }
      if (joined.contains(' eye ') && !generic.contains('(eye)')) {
        final String base = generic.split(' (').first;
        final Iterable<MedicineEntry> eyes = kMedicineCatalog
            .where((MedicineEntry e) => e.name.startsWith(base) && e.name.contains('(eye)'));
        if (eyes.isNotEmpty) generic = eyes.first.name;
      }
      final List<MedicineEntry> same =
          kMedicineCatalog.where((MedicineEntry e) => e.name == generic).toList();
      final MedicineEntry aliasEntry =
          kMedicineCatalog[m.index].name == generic ? kMedicineCatalog[m.index] : same.first;
      final List<double> nums = <double>[
        for (int k = 0; k < toks.length; k++)
          if (_isNum.hasMatch(toks[k]) && !used[k]) double.parse(toks[k]),
      ];
      MedicineEntry? pick;
      if (spokenForm != null) {
        for (final MedicineEntry e in same) {
          if (e.form == spokenForm) {
            pick = e;
            break;
          }
        }
      }
      if (pick == null && nums.isNotEmpty) {
        outer:
        for (final MedicineEntry e in same) {
          for (final String s in e.strengths) {
            final List<double> c = _components(s);
            for (final double n in nums) {
              if (c.contains(n)) {
                pick = e;
                break outer;
              }
            }
          }
        }
      }
      entry = pick ?? aliasEntry;
    }

    // 2 · Strength
    String strength = '';
    String notes = '';
    bool strengthDone = false;
    for (int k = 0; k < toks.length; k++) {
      if (used[k] || !_isNum.hasMatch(toks[k])) continue;
      final String unit = k + 1 < toks.length ? toks[k + 1] : '';
      if (unit == 'ml' && !(k > 0 && const <String>{'per', 'by', 'in'}.contains(toks[k - 1]))) {
        // "5 ml" on its own is how much to take, not the strength.
        notes = '${_fmt(toks[k])} ml each time';
        used[k] = true;
        used[k + 1] = true;
        continue;
      }
      if (const <String>{'mg', 'mcg', 'g', 'iu', '%'}.contains(unit)) {
        String s;
        if (k + 4 < toks.length &&
            const <String>{'per', 'by', 'in'}.contains(toks[k + 2]) &&
            _isNum.hasMatch(toks[k + 3]) &&
            toks[k + 4] == 'ml') {
          s = '${_fmt(toks[k])} $unit/${_fmt(toks[k + 3])} ml';
          for (int q = k; q < k + 5; q++) {
            used[q] = true;
          }
        } else {
          s = unit == '%' ? '${_fmt(toks[k])}%' : '${_fmt(toks[k])} ${unit == 'iu' ? 'IU' : unit}';
          used[k] = true;
          used[k + 1] = true;
        }
        strength = _snap(s, entry, double.parse(toks[k]));
        strengthDone = true;
        break;
      }
    }
    if (!strengthDone && entry != null) {
      for (int k = 0; k < toks.length; k++) {
        if (used[k] || !_isNum.hasMatch(toks[k])) continue;
        // A run of 0/1/2 digits is the frequency, not a strength…
        if (_is012(toks[k]) &&
            k + 2 < toks.length &&
            _is012(toks[k + 1]) &&
            _is012(toks[k + 2])) {
          // …unless it is "2 1 0 0" and 2 is one of this medicine's strengths.
          if (!(k + 3 < toks.length && _is012(toks[k + 3]) && _matches(entry, double.parse(toks[k])))) {
            break;
          }
        }
        final String nxt = k + 1 < toks.length ? toks[k + 1] : '';
        if (const <String>{
          'day', 'days', 'week', 'weeks', 'month', 'months', 'times', 'time', 'puffs', 'puff',
          'drop', 'drops', 'tablets', 'tablet',
        }.contains(nxt)) {
          continue;
        }
        if (const <String>{'100', '101', '111', '110', '011', '001', '010', '1111'}.contains(toks[k]) &&
            !_matches(entry, double.parse(toks[k]))) {
          continue;
        }
        if (_matches(entry, double.parse(toks[k]))) {
          strength = _snap(null, entry, double.parse(toks[k]));
          used[k] = true;
          break;
        }
      }
    }

    // 3 · Frequency, 4 · duration, 5 · timing
    final _Freq f = _frequency(toks, used, joined);
    final int? d = _duration(toks, used, joined);
    int? days = d ?? f.days;
    if (f.value == 'SOS' && d == null) days = null;
    if (joined.contains(' once a week ') || joined.contains(' weekly ')) {
      notes = notes.isEmpty ? 'Once a week' : '$notes · once a week';
    }

    return VoiceRxResult(
      heard: text,
      medicine: entry,
      nameConfidence: confidence,
      strength: strength,
      frequency: f.value,
      days: days,
      timing: _timing(joined),
      notes: notes,
    );
  }

  /// Picks the best of the recogniser's alternatives: the one whose
  /// medicine name matched best, then the one that filled most fields.
  static VoiceRxResult parseBest(List<String> alternatives, {Map<String, int> usage = const <String, int>{}}) {
    VoiceRxResult? best;
    double bestScore = -1;
    for (final String a in alternatives) {
      if (a.trim().isEmpty) continue;
      final VoiceRxResult r = parse(a, usage: usage);
      final double score = (r.medicine != null ? 10 * r.nameConfidence : 0) +
          (r.strength.isNotEmpty ? 1 : 0) +
          (r.frequency != null ? 1 : 0) +
          (r.days != null ? 1 : 0) +
          (r.timing != null ? 0.5 : 0);
      if (score > bestScore) {
        best = r;
        bestScore = score;
      }
    }
    return best ?? parse(alternatives.isEmpty ? '' : alternatives.first, usage: usage);
  }

  // ------------------------------------------------------------ text → tokens

  static List<String> normalize(String text) {
    String s = text.toLowerCase();
    s = s.replaceAll('%', ' percent ');
    s = s.replaceAllMapped(RegExp(r'(\d),(\d{3})'), (Match m) => '${m[1]}${m[2]}');
    s = s.replaceAllMapped(RegExp(r'(\d+)\s?k\b'), (Match m) => '${int.parse(m[1]!) * 1000}');
    s = s.replaceAll(RegExp(r'\bbed time\b'), 'bedtime');
    s = s.replaceAllMapped(
        RegExp(r'\b(having|taking|eating) (food|meal|meals)\b'), (Match m) => m[2]!);
    s = s.replaceAll(RegExp(r'(?<=\d)-(?=\d)'), ' ');
    s = s.replaceAll(RegExp(r'(?<=\d)/(?=\d)'), ' by ');
    s = s.replaceAll(RegExp(r'[^a-z0-9.\s]'), ' ');
    s = s.replaceAll(RegExp(r'(?<!\d)\.|\.(?!\d)'), ' ');
    s = s.replaceAllMapped(RegExp(r'(\d)([a-z])'), (Match m) => '${m[1]} ${m[2]}');
    s = s.replaceAllMapped(RegExp(r'\b([a-z]+)(\d)'), (Match m) {
      final String w = m[1]!;
      return const <String>{'d', 'b', 'xt'}.contains(w) ? m[0]! : '$w ${m[2]}';
    });
    List<String> toks = s.split(RegExp(r'\s+')).where((String t) => t.isNotEmpty).toList();
    toks = _wordsToNumbers(toks);
    toks = toks.map((String t) => _unitWords[t] ?? t).toList();
    final List<String> out = <String>[];
    for (int i = 0; i < toks.length; i++) {
      if (i + 1 < toks.length && toks[i] == 'm' && toks[i + 1] == 'g') {
        out.add('mg');
        i++;
      } else if (i + 1 < toks.length && toks[i] == 'i' && toks[i + 1] == 'u') {
        out.add('iu');
        i++;
      } else if (i + 1 < toks.length && toks[i] == 'international' && toks[i + 1] == 'iu') {
        out.add('iu');
        i++;
      } else {
        out.add(toks[i]);
      }
    }
    return out;
  }

  /// ['six','fifty'] → ['650'], ['one','zero','one'] → ['1','0','1'],
  /// ['two','point','five'] → ['2.5'], ['five','hundred'] → ['500'].
  static List<String> _wordsToNumbers(List<String> tokens) {
    final List<_V> v = tokens.map((String t) {
      if (_units.containsKey(t)) return _V('u', _units[t]!, t);
      if (_tens.containsKey(t)) return _V('t', _tens[t]!, t);
      if (t == 'hundred') return _V('h', 100, t);
      if (t == 'thousand') return _V('k', 1000, t);
      if (t == 'point') return _V('p', 0, t);
      return _V('w', 0, t);
    }).toList();
    bool unitRun(int j) => j + 1 < v.length && v[j + 1].k == 'u';
    final List<String> out = <String>[];
    int i = 0;
    while (i < v.length) {
      final _V cur = v[i];
      if (cur.k == 'u' || cur.k == 't') {
        int num = cur.n;
        int j = i + 1;
        if (cur.k == 't' && j < v.length && v[j].k == 'u' && v[j].n > 0 && v[j].n < 10 && !unitRun(j)) {
          num += v[j].n;
          j++;
        }
        while (j < v.length && (v[j].k == 'h' || v[j].k == 'k')) {
          num *= v[j].n;
          j++;
          // "five hundred fifty" — but not "five hundred one one one" (500, then 1-1-1)
          if (j < v.length && (v[j].k == 't' || v[j].k == 'u') && v[j].n > 0 && !(v[j].k == 'u' && unitRun(j))) {
            int add = v[j].n;
            j++;
            if (v[j - 1].k == 't' && j < v.length && v[j].k == 'u' && v[j].n > 0 && v[j].n < 10) {
              add += v[j].n;
              j++;
            }
            num += add;
          }
        }
        // "six fifty" → 650, "six twenty five" → 625
        if (cur.k == 'u' && cur.n >= 1 && cur.n <= 9 && j == i + 1 && j < v.length && v[j].k == 't') {
          int add = v[j].n;
          j++;
          if (j < v.length && v[j].k == 'u' && v[j].n > 0 && v[j].n < 10 && !unitRun(j)) {
            add += v[j].n;
            j++;
          }
          num = cur.n * 100 + add;
        }
        if (j < v.length && v[j].k == 'p' && j + 1 < v.length && v[j + 1].k == 'u') {
          out.add('$num.${v[j + 1].n}');
          i = j + 2;
          continue;
        }
        out.add('$num');
        i = j;
        continue;
      }
      if (cur.k == 'p' && out.isNotEmpty && _isInt.hasMatch(out.last) && i + 1 < v.length && v[i + 1].k == 'u') {
        out[out.length - 1] = '${out.last}.${v[i + 1].n}';
        i += 2;
        continue;
      }
      if (cur.k == 'h' || cur.k == 'k') {
        if (out.isNotEmpty && _isInt.hasMatch(out.last)) {
          out[out.length - 1] = '${int.parse(out.last) * cur.n}';
        } else {
          out.add('${cur.n}');
        }
        i++;
        continue;
      }
      out.add(cur.t);
      i++;
    }
    return out;
  }

  // ------------------------------------------------------------ medicine names

  /// Sound-alike spelling so "azithro mice in", "amoxycillin" and
  /// "cetrizine" land on the catalog names.
  static String phon(String s) {
    String x = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    x = x.replaceAll('ph', 'f').replaceAll('y', 'i').replaceAll('ck', 'k').replaceAll('q', 'k');
    x = x.replaceAll(RegExp(r'c(?=[eiy])'), 's');
    x = x.replaceAll('c', 'k').replaceAll('z', 's').replaceAll('x', 'ks').replaceAll('th', 't').replaceAll('w', 'v');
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

  static List<String> _aliasTokens(String text) {
    final String t = text.toLowerCase().replaceAll('+', ' ').replaceAll(RegExp(r'[()\-,]'), ' ');
    return t.split(RegExp(r'\s+')).where((String w) => w.isNotEmpty && w != 'and').toList();
  }

  static List<_Alias>? _aliasCache;

  /// Names, names without (…), the (…) part, short name, brands.
  static List<_Alias> get _aliases {
    final List<_Alias>? c = _aliasCache;
    if (c != null) return c;
    final List<_Alias> out = <_Alias>[];
    for (int idx = 0; idx < kMedicineCatalog.length; idx++) {
      final MedicineEntry e = kMedicineCatalog[idx];
      final Set<String> cands = <String>{};
      cands.add(_aliasTokens(e.name).join(' '));
      final String base = e.name.replaceAll(RegExp(r'\(.*?\)'), '').trim();
      cands.add(_aliasTokens(base).join(' '));
      for (final Match p in RegExp(r'\((.*?)\)').allMatches(e.name)) {
        if (p[1]!.toLowerCase() != 'eye') cands.add(_aliasTokens(p[1]!).join(' '));
      }
      if (!e.name.contains('+')) {
        final List<String> bt = _aliasTokens(base);
        if (bt.length >= 2 &&
            bt.first.length >= 5 &&
            !const <String>{'vitamin', 'oral', 'saline', 'ferrous'}.contains(bt.first)) {
          cands.add(bt.first);
        }
        if (bt.length >= 3) cands.add(bt.take(2).join(' '));
      }
      for (final String b in e.brands) {
        cands.add(_aliasTokens(b).join(' '));
      }
      for (final String a in cands) {
        if (a.isEmpty) continue;
        final List<String> at = a.split(' ');
        out.add(_Alias(at, idx, phon(a), at.any((String t) => _isInt.hasMatch(t))));
      }
    }
    return _aliasCache = out;
  }

  static double _minSim(int n) => n <= 4 ? 1.01 : (n <= 7 ? 0.8 : 0.75);

  static _Match? _findMedicine(List<String> toks, Map<String, int> usage) {
    _Match? best;
    for (int i = 0; i < toks.length; i++) {
      for (int len = 1; len <= 4; len++) {
        final int j = i + len;
        if (j > toks.length) break;
        final List<String> win = toks.sublist(i, j);
        if (_filler.contains(win.first) ||
            (_filler.contains(win.last) && !const <String>{'drops', 'eye', 'tears'}.contains(win.last))) {
          continue;
        }
        final String w = phon(win.join());
        if (w.isEmpty || _isNum.hasMatch(w)) continue;
        final bool winHasDigit = win.any((String t) => _isInt.hasMatch(t));
        for (final _Alias a in _aliases) {
          if (winHasDigit && !a.hasDigit) continue;
          double sim;
          if (w == a.phon) {
            sim = 1.0;
          } else {
            if ((w.length - a.phon.length).abs() > 3) continue;
            sim = 1 - _lev(w, a.phon) / math.max(w.length, a.phon.length);
            if (sim < _minSim(a.phon.length)) continue;
          }
          final bool fav = (usage[kMedicineCatalog[a.index].name.toLowerCase()] ?? 0) > 0;
          // More words matched = more specific; same word count as the alias = better fit.
          final double score = sim + 0.02 * win.length - 0.005 * (a.tokens.length - win.length).abs() + (fav ? 0.01 : 0);
          if (best == null || score > best.score) best = _Match(score, i, j, a.index, sim);
        }
      }
    }
    return best;
  }

  // ------------------------------------------------------------ strength helpers

  static bool _is012(String t) => t == '0' || t == '1' || t == '2';

  static String _fmt(String t) {
    final double f = double.parse(t);
    return f == f.truncateToDouble() ? '${f.toInt()}' : '$f';
  }

  static List<double> _components(String strength) => RegExp(r'\d+(?:\.\d+)?')
      .allMatches(strength.split('/').first)
      .map((Match m) => double.parse(m[0]!))
      .toList();

  static bool _matches(MedicineEntry? e, double n) =>
      e != null && e.strengths.any((String s) => _components(s).contains(n));

  /// Prefers the catalog's own strength text when the number matches.
  static String _snap(String? spoken, MedicineEntry? e, double n) {
    if (e != null) {
      final List<String> first = e.strengths.where((String s) {
        final List<double> c = _components(s);
        return c.isNotEmpty && c.first == n;
      }).toList();
      if (first.isNotEmpty) {
        if (spoken == null || first.first.contains(spoken.split(' ').last.split('/').first)) return first.first;
      }
      final List<String> any = e.strengths.where((String s) => _components(s).contains(n)).toList();
      if (spoken == null && any.isNotEmpty) return any.first;
    }
    if (spoken != null) return spoken;
    String unit = 'mg';
    if (e != null && e.strengths.isNotEmpty) {
      final Match? mm = RegExp(r'\d\s*([a-zA-Z%]+)').firstMatch(e.strengths.first);
      if (mm != null) unit = mm[1]!;
    }
    return '${_fmt('$n')} $unit';
  }

  // ------------------------------------------------------------ frequency / duration / timing

  static const List<String> _sos = <String>[
    ' sos ', ' when needed ', ' when required ', ' if needed ', ' if required ', ' as needed ',
    ' as required ', ' prn ', ' if fever ', ' if pain ', ' after every ', ' after each ', ' in case of ',
  ];
  static const List<String> _sosFor = <String>[
    'fever', 'pain', 'vomiting', 'loose', 'itching', 'migraine', 'breathlessness', 'headache',
    'cough', 'acidity', 'nausea', 'stomach',
  ];

  static bool _any(String j, List<String> ps) => ps.any(j.contains);

  static _Freq _frequency(List<String> toks, List<bool> used, String j) {
    if (_any(j, _sos)) return const _Freq('SOS', null);
    // Digit runs: 1 0 1 / 1 1 1 1 / 101
    for (int k = 0; k < toks.length; k++) {
      if (used[k]) continue;
      final String t = toks[k];
      if (const <String>{'101', '100', '001', '111', '110', '011', '010', '1111'}.contains(t)) {
        final String nxt = k + 1 < toks.length ? toks[k + 1] : '';
        if (!const <String>{'mg', 'mcg', 'iu', 'ml', 'g', 'days', 'day'}.contains(nxt)) {
          used[k] = true;
          return _Freq(t.split('').join('-'), null);
        }
      }
      final List<String> run = <String>[];
      int q = k;
      while (q < toks.length && !used[q] && _is012(toks[q]) && run.length < 4) {
        run.add(toks[q]);
        q++;
      }
      if (run.length >= 3) {
        final String nxt = q < toks.length ? toks[q] : '';
        if (run.length == 4 && nxt != 'day' && nxt != 'days') {
          for (int z = k; z < q; z++) {
            used[z] = true;
          }
          return _Freq(run.join('-'), null);
        }
        for (int z = k; z < k + 3; z++) {
          used[z] = true;
        }
        return _Freq(run.take(3).join('-'), null);
      }
    }
    for (final List<String> e in const <List<String>>[
      <String>['6', '1-1-1-1'], <String>['8', '1-1-1'], <String>['12', '1-0-1'], <String>['24', '1-0-0'],
    ]) {
      if (j.contains(' every ${e[0]} hours ') || j.contains(' every ${e[0]} hour ') || j.contains(' ${e[0]} hourly ')) {
        return _Freq(e[1], null);
      }
    }
    if (_any(j, const <String>[' qid ', ' four times ', ' 4 times '])) return const _Freq('1-1-1-1', null);
    if (_any(j, const <String>[
      ' tds ', ' tid ', ' t d s ', ' thrice ', ' three times ', ' 3 times ', ' morning afternoon night ',
      ' morning afternoon and night ', ' morning afternoon evening ',
    ])) {
      return const _Freq('1-1-1', null);
    }
    if (_any(j, const <String>[
      ' bd ', ' bid ', ' b d ', ' twice ', ' two times ', ' 2 times ', ' morning and night ',
      ' morning and evening ', ' morning evening ', ' morning night ',
    ])) {
      return const _Freq('1-0-1', null);
    }
    if (j.contains(' morning and afternoon ')) return const _Freq('1-1-0', null);
    if (j.contains(' afternoon and night ')) return const _Freq('0-1-1', null);
    final bool single = _any(j, const <String>[' single dose ', ' single application ', ' stat ', ' one time ']);
    final int? days = single ? 1 : null;
    final bool night = _any(j, const <String>[
      ' at night ', ' bedtime ', ' after dinner ', ' before dinner ', ' before sleep', ' in the night ', ' hs ', ' night ',
    ]);
    final bool lunch = _any(j, const <String>[' after lunch ', ' before lunch ', ' afternoon ']);
    final bool once = _any(j, const <String>[
      ' once ', ' od ', ' o d ', ' daily ', ' every day ', ' a day ', ' 1 time ', ' in the morning ', ' morning ',
      ' weekly ', ' after breakfast ', ' before breakfast ', ' empty stomach ',
    ]);
    if (night) return _Freq('0-0-1', days);
    if (lunch) return _Freq('0-1-0', days);
    if (once || single) return _Freq('1-0-0', days);
    for (final String w in _sosFor) {
      if (j.contains(' for $w')) return const _Freq('SOS', null);
    }
    return _Freq(null, days);
  }

  static int? _duration(List<String> toks, List<bool> used, String j) {
    if (_any(j, const <String>[
      ' continue ', ' ongoing ', ' long term ', ' lifelong ', ' till next visit ', ' until next visit ', ' regularly ',
    ])) {
      return 0;
    }
    for (int k = 0; k < toks.length; k++) {
      if (!_isInt.hasMatch(toks[k]) || used[k]) continue;
      final String nxt = k + 1 < toks.length ? toks[k + 1] : '';
      final int n = int.parse(toks[k]);
      if (nxt == 'day' || nxt == 'days') return n;
      if (nxt == 'week' || nxt == 'weeks') return n * 7;
      if (nxt == 'month' || nxt == 'months') return n * 30;
      if (nxt == 'by' && k + 2 < toks.length && toks[k + 2] == '7') return n;
    }
    if (j.contains(' fortnight ')) return 14;
    if (j.contains(' for a week ') || (j.contains(' a week ') && !j.contains(' once a week '))) return 7;
    if (j.contains(' for a month ') || j.contains(' a month ')) return 30;
    if (_any(j, const <String>[' single dose ', ' single application ', ' stat '])) return 1;
    return null;
  }

  static String? _timing(String j) {
    if (_any(j, const <String>[
      ' before food ', ' before meal ', ' before breakfast ', ' empty stomach ', ' before lunch ',
      ' before dinner ', ' before eating ', ' ac ',
    ])) {
      return 'Before food';
    }
    if (_any(j, const <String>[
      ' after food ', ' after meal ', ' after breakfast ', ' after lunch ', ' after dinner ', ' after eating ', ' pc ',
    ])) {
      return 'After food';
    }
    if (_any(j, const <String>[' with food ', ' with meal '])) return 'With food';
    if (_any(j, const <String>[' at bedtime ', ' bedtime ', ' before sleep', ' before sleeping ', ' hs '])) {
      return 'Bedtime';
    }
    if (j.contains(' any time ') || j.contains(' anytime ')) return 'Any time';
    return null;
  }
}

class _V {
  final String k; // u unit, t tens, h hundred, k thousand, p point, w word
  final int n;
  final String t;

  const _V(this.k, this.n, this.t);
}

class _Alias {
  final List<String> tokens;
  final int index;
  final String phon;
  final bool hasDigit;

  const _Alias(this.tokens, this.index, this.phon, this.hasDigit);
}

class _Match {
  final double score;
  final int start;
  final int end;
  final int index;
  final double sim;

  const _Match(this.score, this.start, this.end, this.index, this.sim);
}

class _Freq {
  final String? value;
  final int? days;

  const _Freq(this.value, this.days);
}
