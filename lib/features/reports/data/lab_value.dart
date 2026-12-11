import 'lab_reference.dart';

/// Result of one test, compared with its normal range.
class LabStatus {
  LabStatus._();

  static const String normal = 'normal';
  static const String low = 'low';
  static const String high = 'high';
  static const String criticalLow = 'critical_low';
  static const String criticalHigh = 'critical_high';
  static const String unknown = 'unknown'; // no range to compare with

  static bool isAbnormal(String s) => s != normal && s != unknown;
  static bool isCritical(String s) => s == criticalLow || s == criticalHigh;
  static bool isLow(String s) => s == low || s == criticalLow;
}

/// One line of a lab report: "Haemoglobin 10.8 g/dL (13.0 – 17.0)".
class LabValue {
  String name;
  double? value;
  String unit;
  double? low; // null = no lower limit
  double? high; // null = no upper limit
  bool rangeFromReport; // printed on the report (vs. app's own table)
  String key; // matched test in LabReference ('' = not recognised)

  LabValue({
    required this.name,
    required this.value,
    this.unit = '',
    this.low,
    this.high,
    this.rangeFromReport = true,
    this.key = '',
  });

  LabTest? get test => LabReference.byKey(key);

  bool get hasRange => low != null || high != null;

  String get rangeText {
    if (low != null && high != null) return '${fmt(low)} – ${fmt(high)}';
    if (high != null) return '< ${fmt(high)}';
    if (low != null) return '> ${fmt(low)}';
    return '';
  }

  String get valueText => fmt(value);

  /// Compares the value with the range; very abnormal values of known
  /// tests are marked critical.
  String get status {
    final double? v = value;
    if (v == null || !hasRange) return LabStatus.unknown;
    final LabTest? t = test;
    if (t != null && t.sameScale(v)) {
      if (t.critLow != null && v < t.critLow!) return LabStatus.criticalLow;
      if (t.critHigh != null && v > t.critHigh!) return LabStatus.criticalHigh;
    }
    if (low != null && v < low!) return LabStatus.low;
    if (high != null && v > high!) return LabStatus.high;
    return LabStatus.normal;
  }

  static String fmt(double? v) {
    if (v == null) return '';
    if (v == v.roundToDouble() && v.abs() < 1e9) return v.toInt().toString();
    String s = v.toStringAsFixed(2);
    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'name': name,
        'value': value,
        'unit': unit,
        'low': low,
        'high': high,
        'fromReport': rangeFromReport,
        'key': key,
        'status': status,
      };

  factory LabValue.fromMap(Map<String, dynamic> m) => LabValue(
        name: (m['name'] as String?) ?? '',
        value: (m['value'] as num?)?.toDouble(),
        unit: (m['unit'] as String?) ?? '',
        low: (m['low'] as num?)?.toDouble(),
        high: (m['high'] as num?)?.toDouble(),
        rangeFromReport: m['fromReport'] != false,
        key: (m['key'] as String?) ?? '',
      );

  LabValue copy() => LabValue(
        name: name,
        value: value,
        unit: unit,
        low: low,
        high: high,
        rangeFromReport: rangeFromReport,
        key: key,
      );
}
