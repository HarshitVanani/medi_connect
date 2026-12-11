import '../../explainer/explain_lang.dart';
import 'lab_value.dart';

/// Plain-language summary of lab values in English, Hindi or Gujarati.
class LabSummary {
  LabSummary._();

  static const Tr _low = Tr('low', 'कम', 'ઓછું');
  static const Tr _high = Tr('high', 'ज़्यादा', 'વધારે');
  static const Tr _veryLow = Tr('very low', 'बहुत कम', 'ખૂબ ઓછું');
  static const Tr _veryHigh = Tr('very high', 'बहुत ज़्यादा', 'ખૂબ વધારે');
  static const Tr _normal = Tr('normal', 'सामान्य', 'સામાન્ય');
  static const Tr _noRange = Tr('no range', 'सीमा नहीं', 'મર્યાદા નથી');

  static const Tr resultsTitle = Tr('Your results', 'आपके परिणाम', 'તમારા પરિણામ');
  static const Tr normalRange = Tr('Normal range', 'सामान्य सीमा', 'સામાન્ય મર્યાદા');
  static const Tr appRange = Tr(
    'range not printed on the report: usual adult range used',
    'रिपोर्ट पर सीमा नहीं छपी: सामान्य वयस्क सीमा ली गई',
    'રિપોર્ટ પર મર્યાદા છપાઈ નથી: સામાન્ય પુખ્ત મર્યાદા લીધી',
  );
  static const Tr checkedByDoctor = Tr(
    'Values were read from the report by the app and checked by your doctor. '
        'Follow your doctor\'s advice; do not change medicines on your own.',
    'ये मान ऐप ने रिपोर्ट से पढ़े और आपके डॉक्टर ने जाँचे हैं। '
        'डॉक्टर की सलाह मानें; खुद से दवा न बदलें।',
    'આ મૂલ્યો ઍપે રિપોર્ટમાંથી વાંચ્યા અને તમારા ડૉક્ટરે તપાસ્યા છે. '
        'ડૉક્ટરની સલાહ માનો; જાતે દવા ન બદલો.',
  );

  static String statusWord(String status, ExplainLang l) {
    switch (status) {
      case LabStatus.low:
        return _low.of(l);
      case LabStatus.high:
        return _high.of(l);
      case LabStatus.criticalLow:
        return _veryLow.of(l);
      case LabStatus.criticalHigh:
        return _veryHigh.of(l);
      case LabStatus.normal:
        return _normal.of(l);
      default:
        return _noRange.of(l);
    }
  }

  /// "Outside the normal range: Haemoglobin (low), WBC (high). 9 other
  /// values are normal."
  static String of(List<LabValue> values, ExplainLang l) {
    final List<LabValue> critical =
        values.where((LabValue v) => LabStatus.isCritical(v.status)).toList();
    final List<LabValue> off = values
        .where((LabValue v) =>
            LabStatus.isAbnormal(v.status) && !LabStatus.isCritical(v.status))
        .toList();
    final int normal = values.where((LabValue v) => v.status == LabStatus.normal).length;

    String list(List<LabValue> vs) =>
        vs.map((LabValue v) => '${v.name} (${statusWord(v.status, l)})').join(', ');

    final List<String> parts = <String>[];
    if (critical.isNotEmpty) {
      parts.add(const Tr(
        'Very abnormal: {x}. Please contact your doctor today.',
        'बहुत असामान्य: {x}। कृपया आज ही अपने डॉक्टर से संपर्क करें।',
        'ખૂબ અસામાન્ય: {x}. કૃપા કરીને આજે જ ડૉક્ટરનો સંપર્ક કરો.',
      ).of(l).replaceAll('{x}', list(critical)));
    }
    if (off.isNotEmpty) {
      parts.add(const Tr(
        'Outside the normal range: {x}.',
        'सामान्य सीमा से बाहर: {x}।',
        'સામાન્ય મર્યાદાની બહાર: {x}.',
      ).of(l).replaceAll('{x}', list(off)));
    }
    if (critical.isEmpty && off.isEmpty) {
      parts.add(const Tr(
        'All {n} values are within the normal range.',
        'सभी {n} मान सामान्य सीमा में हैं।',
        'બધા {n} મૂલ્યો સામાન્ય મર્યાદામાં છે.',
      ).of(l).replaceAll('{n}', '$normal'));
    } else if (normal > 0) {
      parts.add(const Tr(
        '{n} other values are normal.',
        'बाकी {n} मान सामान्य हैं।',
        'બાકીના {n} મૂલ્યો સામાન્ય છે.',
      ).of(l).replaceAll('{n}', '$normal'));
    }
    return parts.join(' ');
  }

  /// Short count line: "2 high · 1 low · 9 normal".
  static String counts(List<LabValue> values) {
    int hi = 0, lo = 0, ok = 0;
    for (final LabValue v in values) {
      final String s = v.status;
      if (s == LabStatus.normal) {
        ok++;
      } else if (LabStatus.isLow(s)) {
        lo++;
      } else if (LabStatus.isAbnormal(s)) {
        hi++;
      }
    }
    return [
      if (hi > 0) '$hi high',
      if (lo > 0) '$lo low',
      if (ok > 0) '$ok normal',
    ].join(' · ');
  }
}
