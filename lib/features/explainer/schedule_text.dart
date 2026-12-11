import '../prescriptions/data/prescription.dart';
import 'explain_lang.dart';

/// Turns the doctor's shorthand (1-0-1, After food, 5 days) into a plain
/// sentence in the patient's language. Only rewords what the doctor wrote.

enum Slot { morning, afternoon, evening, night }

class ParsedDose {
  /// Amount per slot, as written ("1", "½", "2"); empty map = only when needed.
  final Map<Slot, String> perSlot;
  final bool whenNeeded;
  final bool understood;

  const ParsedDose(this.perSlot, {this.whenNeeded = false, this.understood = true});
}

ParsedDose parseFrequency(String f) {
  final String s = f.trim().toUpperCase();
  if (s == 'SOS' || s == 'PRN') {
    return const ParsedDose(<Slot, String>{}, whenNeeded: true);
  }
  final List<String> parts = s.split(RegExp(r'\s*-\s*'));
  List<Slot> slots;
  if (parts.length == 3) {
    slots = <Slot>[Slot.morning, Slot.afternoon, Slot.night];
  } else if (parts.length == 4) {
    slots = <Slot>[Slot.morning, Slot.afternoon, Slot.evening, Slot.night];
  } else {
    return const ParsedDose(<Slot, String>{}, understood: false);
  }
  final Map<Slot, String> m = <Slot, String>{};
  for (int i = 0; i < parts.length; i++) {
    final String v = parts[i].trim();
    if (v.isEmpty || v == '0') continue;
    m[slots[i]] = v;
  }
  return ParsedDose(m);
}

Tr slotName(Slot s) {
  switch (s) {
    case Slot.morning:
      return ExplainText.morning;
    case Slot.afternoon:
      return ExplainText.afternoon;
    case Slot.evening:
      return ExplainText.evening;
    case Slot.night:
      return ExplainText.night;
  }
}

/// "in the morning" / "सुबह" / "સવારે"
Tr _slotWhen(Slot s) {
  switch (s) {
    case Slot.morning:
      return const Tr('in the morning', 'सुबह', 'સવારે');
    case Slot.afternoon:
      return const Tr('in the afternoon', 'दोपहर को', 'બપોરે');
    case Slot.evening:
      return const Tr('in the evening', 'शाम को', 'સાંજે');
    case Slot.night:
      return const Tr('at night', 'रात को', 'રાત્રે');
  }
}

/// Word for one unit: tablet, capsule, puff, dose.
Tr unitWord(String form, {required bool plural}) {
  switch (form) {
    case 'Tablet':
      return plural
          ? const Tr('tablets', 'गोलियाँ', 'ગોળી')
          : const Tr('tablet', 'गोली', 'ગોળી');
    case 'Capsule':
      return plural
          ? const Tr('capsules', 'कैप्सूल', 'કેપ્સ્યુલ')
          : const Tr('capsule', 'कैप्सूल', 'કેપ્સ્યુલ');
    case 'Sachet':
      return plural
          ? const Tr('sachets', 'पाउच', 'પાઉચ')
          : const Tr('sachet', 'पाउच', 'પાઉચ');
    case 'Inhaler':
      return plural
          ? const Tr('puffs', 'पफ', 'પફ')
          : const Tr('puff', 'पफ', 'પફ');
    default:
      return plural
          ? const Tr('doses', 'खुराक', 'ડોઝ')
          : const Tr('dose', 'खुराक', 'ડોઝ');
  }
}

String _amount(String v, String form, ExplainLang l) {
  final bool plural = !(v == '1' || v == '½' || v == '1/2');
  return '$v ${unitWord(form, plural: plural).of(l)}';
}

Tr timingText(String timing) {
  switch (timing) {
    case 'After food':
      return const Tr('after food', 'खाने के बाद', 'જમ્યા પછી');
    case 'Before food':
      return const Tr('before food', 'खाने से पहले', 'જમતા પહેલાં');
    case 'With food':
      return const Tr('with food', 'खाने के साथ', 'જમવાની સાથે');
    case 'Bedtime':
      return const Tr('at bedtime', 'सोने से पहले', 'સૂતા પહેલાં');
    case 'Any time':
      return const Tr('at any time of day', 'दिन में किसी भी समय', 'દિવસમાં ગમે ત્યારે');
    default:
      return Tr(timing, timing, timing);
  }
}

Tr durationText(int days) {
  if (days <= 0) {
    return const Tr(
      'Continue until your doctor tells you to stop.',
      'डॉक्टर के बंद करने को कहने तक जारी रखें।',
      'ડૉક્ટર બંધ કરવાનું કહે ત્યાં સુધી ચાલુ રાખો.',
    );
  }
  if (days == 1) {
    return const Tr('For 1 day.', '1 दिन के लिए।', '1 દિવસ માટે.');
  }
  return Tr('For $days days.', '$days दिन तक।', '$days દિવસ સુધી.');
}

/// Full "how to take it" sentence, e.g.
/// "Take 1 tablet in the morning and 1 tablet at night, after food. For 5 days."
String howToTake(PrescriptionItem it, ExplainLang l) {
  final ParsedDose d = parseFrequency(it.frequency);
  final String timing =
      it.timing.isEmpty ? '' : timingText(it.timing).of(l);
  final String duration = durationText(it.durationDays).of(l);

  if (d.whenNeeded) {
    final String core = <ExplainLang, String>{
      ExplainLang.en: 'Take only when needed (for example when the pain or fever comes back)',
      ExplainLang.hi: 'केवल ज़रूरत पड़ने पर लें (जैसे दर्द या बुखार वापस आने पर)',
      ExplainLang.gu: 'ફક્ત જરૂર પડે ત્યારે લો (જેમ કે દુખાવો કે તાવ પાછો આવે ત્યારે)',
    }[l]!;
    return timing.isEmpty ? '$core. $duration' : '$core, $timing. $duration';
  }
  if (!d.understood || d.perSlot.isEmpty) {
    final String asWritten = <ExplainLang, String>{
      ExplainLang.en: 'Take as written by your doctor: ${it.frequency}',
      ExplainLang.hi: 'डॉक्टर के लिखे अनुसार लें: ${it.frequency}',
      ExplainLang.gu: 'ડૉક્ટરે લખ્યા મુજબ લો: ${it.frequency}',
    }[l]!;
    return timing.isEmpty ? '$asWritten. $duration' : '$asWritten, $timing. $duration';
  }

  final List<String> bits = <String>[];
  d.perSlot.forEach((Slot s, String v) {
    final String amt = _amount(v, it.form, l);
    switch (l) {
      case ExplainLang.en:
        bits.add('$amt ${_slotWhen(s).en}');
      case ExplainLang.hi:
        bits.add('${_slotWhen(s).hi} $amt');
      case ExplainLang.gu:
        bits.add('${_slotWhen(s).gu} $amt');
    }
  });
  final int times = d.perSlot.length;
  String joined;
  switch (l) {
    case ExplainLang.en:
      joined = bits.length == 1
          ? bits.first
          : '${bits.sublist(0, bits.length - 1).join(', ')} and ${bits.last}';
      final String timesTxt = times == 1 ? 'once a day' : '$times times a day';
      return 'Take $joined ($timesTxt)${timing.isEmpty ? '' : ', $timing'}. $duration';
    case ExplainLang.hi:
      joined = bits.join(', ');
      return '$joined लें (दिन में $times बार)${timing.isEmpty ? '' : ', $timing'}। $duration';
    case ExplainLang.gu:
      joined = bits.join(', ');
      return '$joined લો (દિવસમાં $times વાર)${timing.isEmpty ? '' : ', $timing'}. $duration';
  }
}
