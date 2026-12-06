import 'dart:math' as math;

import '../data/medicine_catalog.dart';

/// Typo-tolerant medicine name search for the prescription writer.
/// Works offline: prefix match first, then "contains", then near matches
/// (so "paracetmol" still finds Paracetamol). Medicines the doctor already
/// prescribes often are ranked higher.
class MedicineSearch {
  MedicineSearch._();

  static List<MedicineEntry> suggest(
    String query, {
    Map<String, int> usage = const <String, int>{},
    int limit = 6,
  }) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return const <MedicineEntry>[];

    final List<_Scored> scored = <_Scored>[];
    for (final MedicineEntry e in kMedicineCatalog) {
      final double base = _score(q, e);
      if (base <= 0) continue;
      final int used = usage[e.name.toLowerCase()] ?? 0;
      final double boost = (used > 10 ? 10 : used) * 2.0;
      scored.add(_Scored(e, base + boost));
    }

    scored.sort((_Scored a, _Scored b) {
      final int byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.entry.name.compareTo(b.entry.name);
    });

    return scored.take(limit).map((_Scored s) => s.entry).toList();
  }

  static double _score(String q, MedicineEntry e) {
    double best = 0;
    final List<String> names = <String>[e.name, ...e.brands];

    for (final String raw in names) {
      final String n = raw.toLowerCase();
      double s = 0;

      if (n == q) {
        s = 120;
      } else if (n.startsWith(q)) {
        s = 100;
      } else if (n.contains(' $q') || n.contains('+ $q')) {
        s = 80;
      } else if (n.contains(q)) {
        s = 60;
      } else if (q.length >= 4) {
        final int allowed = q.length >= 7 ? 2 : 1;
        final String head = n.length > q.length ? n.substring(0, q.length) : n;
        final int d1 = _distance(q, head);
        if (d1 <= allowed) s = 50 - d1 * 8.0;
        final int d2 = _distance(q, n.split(' ').first);
        if (d2 <= allowed && 55 - d2 * 8.0 > s) s = 55 - d2 * 8.0;
      }

      if (s > best) best = s;
    }

    return best == 0 ? 0 : best - e.name.length * 0.01;
  }

  /// Levenshtein edit distance.
  static int _distance(String a, String b) {
    final int m = a.length;
    final int n = b.length;
    if (m == 0) return n;
    if (n == 0) return m;

    List<int> prev = List<int>.generate(n + 1, (int i) => i);
    for (int i = 1; i <= m; i++) {
      final List<int> cur = List<int>.filled(n + 1, 0);
      cur[0] = i;
      for (int j = 1; j <= n; j++) {
        final int cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        cur[j] = math.min(
          math.min(prev[j] + 1, cur[j - 1] + 1),
          prev[j - 1] + cost,
        );
      }
      prev = cur;
    }
    return prev[n];
  }
}

class _Scored {
  final MedicineEntry entry;
  final double score;

  const _Scored(this.entry, this.score);
}
