import 'lab_reference.dart';
import 'lab_value.dart';

/// Turns one line of a lab report into a [LabValue].
///
/// "Haemoglobin  10.8  L  g/dL  13.0 - 17.0" → name, value, unit, range.
/// Lines without a recognised test AND without a printed range are skipped
/// (patient name, dates, page numbers…).
class LabParser {
  LabParser._();

  static const String _num = r'\d[\d,]*(?:\.\d+)?';
  static final RegExp _range =
      RegExp('($_num)\\s*(?:-|to)\\s*($_num)', caseSensitive: false);
  static final RegExp _lt =
      RegExp('(?:<=?|≤|less than|up ?to|below)\\s*($_num)', caseSensitive: false);
  static final RegExp _gt =
      RegExp('(?:>=?|≥|more than|above|over)\\s*($_num)', caseSensitive: false);
  static final RegExp _value = RegExp('(?<![A-Za-z0-9.\\-/])($_num)(?![A-Za-z0-9])');
  static final RegExp _stop = RegExp(
    r'patient|name|\bage\b|\bsex\b|gender|date|sample|collected|reported|received|'
    r'\bref\b|referred|page|phone|mobile|doctor|\bdr\b|regist|\bid\b|uhid|address|'
    r'time|printed|barcode|report|method|specimen|\blab\b|\bpin\b|years|\bdob\b',
    caseSensitive: false,
  );
  static final RegExp _flag =
      RegExp(r'^(h|l|high|low|\*+|↑|↓|hh|ll|critical|abnormal)$', caseSensitive: false);

  static double? number(String s) {
    String t = s.trim();
    if (RegExp(r'^\d+,\d{1,2}$').hasMatch(t)) {
      t = t.replaceAll(',', '.'); // "10,8" written with a decimal comma
    } else {
      t = t.replaceAll(',', ''); // "2,35,000"
    }
    return double.tryParse(t);
  }

  /// Fixes common camera-reading mistakes inside numbers: 1O.8 → 10.8.
  static String fixOcr(String s) => s
      .replaceAllMapped(RegExp(r'(?<=\d)[Oo](?=[\d.,\s]|$)'), (_) => '0')
      .replaceAllMapped(RegExp(r'(?<=[\d.])[Oo]'), (_) => '0')
      .replaceAllMapped(RegExp(r'(?<=\d)[lI](?=\d)'), (_) => '1')
      .replaceAll('–', '-')
      .replaceAll('—', '-');

  static LabValue? parseRow(String row, {bool female = false}) {
    final String s = fixOcr(row).trim();
    double? low;
    double? high;
    int cut = s.length;
    bool printed = false;

    // 1. Printed normal range (last one on the line).
    final List<RegExpMatch> ranges = _range.allMatches(s).toList();
    if (ranges.isNotEmpty) {
      final RegExpMatch m = ranges.last;
      final double? a = number(m.group(1)!);
      final double? b = number(m.group(2)!);
      if (a != null && b != null && a <= b) {
        low = a;
        high = b;
        cut = m.start;
        printed = true;
      }
    }
    if (!printed) {
      final List<RegExpMatch> lt = _lt.allMatches(s).toList();
      final List<RegExpMatch> gt = _gt.allMatches(s).toList();
      if (lt.isNotEmpty) {
        high = number(lt.last.group(1)!);
        cut = lt.last.start;
        printed = high != null;
      } else if (gt.isNotEmpty) {
        low = number(gt.last.group(1)!);
        cut = gt.last.start;
        printed = low != null;
      }
    }

    // 2. The result: first number after the test name.
    final String prefix = s.substring(0, cut);
    RegExpMatch? vm;
    for (final RegExpMatch m in _value.allMatches(prefix)) {
      if (m.start == 0) continue; // a line must start with the test name
      vm = m;
      break;
    }
    if (vm == null) return null;

    // 3. Test name.
    String name = prefix.substring(0, vm.start).trim();
    name = name.replaceAll(RegExp(r'^[\s:\-|.]+|[\s:\-|.]+$'), '');
    name = name.replaceAll(RegExp(r'\s{2,}'), ' ');
    final int letters = RegExp(r'[A-Za-z]').allMatches(name).length;
    if (letters < 2 || name.length > 60) return null;
    if (_stop.hasMatch(name)) return null;

    final double? value = number(vm.group(1)!);
    if (value == null) return null;

    // 4. Unit: what is left between the result and the range (minus H / L).
    final String rest = prefix.substring(vm.end).trim();
    String unit = rest
        .split(RegExp(r'\s+'))
        .where((String t) => t.isNotEmpty && !_flag.hasMatch(t))
        .join(' ')
        .replaceAll(RegExp(r'^[\s:|()\[\]]+|[\s:|()\[\]]+$'), '');
    if (unit.length > 16) unit = '';

    // 5. Known test? Fill in a missing range from the app's own table.
    final LabTest? test = LabReference.find(name);
    if (!printed) {
      if (test == null) return null; // not a lab line we can trust
      final LabRange r = test.rangeFor(value, female: female);
      low = r.low;
      high = r.high;
      if (unit.isEmpty) unit = test.unit;
    }

    return LabValue(
      name: name,
      value: value,
      unit: unit,
      low: low,
      high: high,
      rangeFromReport: printed,
      key: test?.key ?? '',
    );
  }

  static List<LabValue> parseRows(Iterable<String> rows, {bool female = false}) {
    final List<LabValue> out = <LabValue>[];
    final Set<String> seen = <String>{};
    for (final String r in rows) {
      final LabValue? v = parseRow(r, female: female);
      if (v == null) continue;
      final String id = '${v.name.toLowerCase()}|${v.valueText}';
      if (seen.add(id)) out.add(v);
    }
    return out;
  }
}
