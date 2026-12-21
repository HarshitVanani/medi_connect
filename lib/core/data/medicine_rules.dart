/// Which medicines need a prescription, and which can't be given over a
/// video consultation. A safety aid for doctors, not a legal database:
/// the official Schedule H / H1 / X lists and the Telemedicine Practice
/// Guidelines (2020) always take priority.
library;

/// Commonly sold without a prescription (no "Rx" tag). Everything else,
/// including anything typed that is not in the catalog, is tagged "Rx".
const Set<String> _otc = <String>{
  'paracetamol',
  'oral rehydration salts (ors)',
  'antacid (aluminium + magnesium hydroxide)',
  'isabgol (psyllium husk)',
  'probiotic (lactobacillus)',
  'multivitamin',
  'vitamin c',
  'zinc',
  'calcium + vitamin d3',
  'omega-3 fatty acids',
  'saline nasal',
  'calamine',
  'povidone iodine',
  'chlorhexidine',
  'carboxymethylcellulose (eye)',
};

/// Schedule H1 medicines in our catalog (stricter: the pharmacy keeps a
/// separate register of every sale).
const Set<String> _h1 = <String>{
  'cefixime',
  'cefpodoxime',
  'levofloxacin',
  'moxifloxacin (eye)',
};

/// Not allowed in telemedicine (Schedule X and narcotic / psychotropic
/// medicines). Matched as words inside the typed name.
const List<String> _teleProhibited = <String>[
  'alprazolam',
  'clonazepam',
  'diazepam',
  'lorazepam',
  'nitrazepam',
  'chlordiazepoxide',
  'zolpidem',
  'tramadol',
  'tapentadol',
  'codeine',
  'morphine',
  'fentanyl',
  'buprenorphine',
  'pentazocine',
  'pethidine',
  'methadone',
  'methylphenidate',
  'ketamine',
  'phenobarbital',
];

String _key(String name, String form) {
  final String n = name.trim().toLowerCase();
  if ((form == 'Drops') && (n == 'moxifloxacin' || n == 'ciprofloxacin')) {
    return '$n (eye)';
  }
  return n;
}

/// True if the medicine needs a doctor's prescription.
bool isRxOnly(String name, String form) => !_otc.contains(_key(name, form));

/// True if the medicine is Schedule H1.
bool isScheduleH1(String name, String form) => _h1.contains(_key(name, form));

/// True if the medicine must not be prescribed in a video consultation.
bool isTeleProhibited(String name) {
  final String n = name.toLowerCase();
  return _teleProhibited.any((String w) => n.contains(w));
}

/// Short tag for the PDF and the verification page: "Rx", "Rx · H1" or "".
String rxTag(String name, String form) {
  if (isScheduleH1(name, form)) return 'Rx · H1';
  if (isRxOnly(name, form)) return 'Rx';
  return '';
}
