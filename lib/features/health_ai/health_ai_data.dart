/// Offline knowledge for Health AI. It suggests the right kind of doctor and
/// gentle, non-drug self-care. It never recommends medicines.
class HealthTopic {
  final String title;
  final String concernLabel; // must match a label in kConcerns
  final List<String> keywords;
  final String summary;
  final List<String> exercises;
  final List<String> selfCare;
  final List<String> seeDoctorIf;

  const HealthTopic({
    required this.title,
    required this.concernLabel,
    required this.keywords,
    required this.summary,
    this.exercises = const [],
    this.selfCare = const [],
    this.seeDoctorIf = const [],
  });
}

/// Words that mean "get emergency help now".
const List<String> kEmergencyWords = [
  'chest pain', 'cant breathe', "can't breathe", 'cannot breathe',
  'difficulty breathing', 'unconscious', 'seizure', 'stroke',
  'heavy bleeding', 'suicide', 'overdose', 'paralysis', 'faint',
];

const List<HealthTopic> kHealthTopics = [
  HealthTopic(
    title: 'Joint pain',
    concernLabel: 'Joint Pain',
    keywords: ['joint', 'knee', 'elbow', 'wrist', 'ankle', 'hip', 'arthritis', 'stiff'],
    summary:
        'Joint pain is often linked to overuse, stiffness or wear. An orthopedic doctor or a physiotherapist can find the cause and plan your recovery.',
    exercises: [
      'Gentle range-of-motion: slowly bend and straighten the joint 10 times, 2-3 times a day.',
      'Straight-leg raises (knee/hip): lie down, lift one straight leg 30 cm, hold 5 seconds, 10 reps.',
      'Heel slides: lie on your back, slide the heel toward you and back, 10 reps.',
      'Ankle circles: 10 slow circles each way.',
      'Short, easy walks on flat ground; stop if pain increases.',
    ],
    selfCare: [
      'Rest the joint from heavy strain for a day or two.',
      'A warm compress for stiffness, or a cold pack wrapped in cloth for swelling (15 minutes).',
      'Avoid sitting in one position for long.',
    ],
    seeDoctorIf: [
      'The joint is swollen, red or hot.',
      'You cannot put weight on it or it looks deformed.',
      'Pain lasts more than a week or wakes you at night.',
    ],
  ),
  HealthTopic(
    title: 'Back pain',
    concernLabel: 'Back & Muscle Pain',
    keywords: ['back', 'spine', 'lumbar', 'waist', 'muscle', 'sciatica', 'slipped disc'],
    summary:
        'Most back pain comes from muscle strain or posture. A physiotherapist can teach exercises that strengthen your core and ease the pain.',
    exercises: [
      'Pelvic tilts: lie on your back with knees bent, flatten your lower back to the floor, hold 5 seconds, 10 reps.',
      'Knee-to-chest stretch: hug one knee, hold 20 seconds, switch sides.',
      'Cat-cow: on hands and knees, arch and round your back slowly, 10 reps.',
      'Bridge: lift hips off the floor, hold 5 seconds, 10 reps.',
      'Child pose: sit back on your heels with arms forward, hold 30 seconds.',
    ],
    selfCare: [
      'Keep moving gently; long bed rest slows recovery.',
      'Sit with back support and take a short walk every hour.',
      'Sleep on your side with a pillow between the knees.',
    ],
    seeDoctorIf: [
      'Pain spreads down the leg with numbness or weakness.',
      'You lose control of bladder or bowel.',
      'Pain follows a fall or injury.',
    ],
  ),
  HealthTopic(
    title: 'Neck and shoulder pain',
    concernLabel: 'Back & Muscle Pain',
    keywords: ['neck', 'shoulder', 'cervical', 'posture'],
    summary:
        'Long hours on a phone or desk commonly strain the neck and shoulders. Physiotherapy usually helps a lot.',
    exercises: [
      'Chin tucks: pull your chin straight back, hold 5 seconds, 10 reps.',
      'Neck side stretch: tilt ear toward shoulder, hold 20 seconds each side.',
      'Shoulder rolls: 10 slow circles forward and backward.',
      'Wall angels: back to a wall, slide arms up and down, 10 reps.',
      'Doorway chest stretch: hold 20 seconds.',
    ],
    selfCare: [
      'Raise your screen to eye level.',
      'Take a posture break every 30-40 minutes.',
      'A warm towel on the shoulders can relax tight muscles.',
    ],
    seeDoctorIf: [
      'Pain with tingling or weakness in the arm.',
      'Severe headache with neck stiffness and fever.',
    ],
  ),
  HealthTopic(
    title: 'Cold, cough or flu',
    concernLabel: 'Cold / Flu',
    keywords: ['cold', 'cough', 'flu', 'sneez', 'runny nose', 'blocked nose', 'sore throat', 'throat'],
    summary:
        'Most colds settle in a week with rest. A general physician can examine you and advise what is right for you.',
    selfCare: [
      'Rest and drink plenty of warm fluids.',
      'Steam inhalation can ease a blocked nose.',
      'Gargle with warm salt water for a sore throat.',
      'Cover your mouth when coughing; wash hands often.',
    ],
    seeDoctorIf: [
      'Fever above 39°C or lasting more than 3 days.',
      'Breathing is fast or difficult.',
      'Symptoms last more than 10 days or keep getting worse.',
    ],
  ),
  HealthTopic(
    title: 'Fever',
    concernLabel: 'Fever',
    keywords: ['fever', 'temperature', 'chills', 'shivering'],
    summary: 'Fever is a sign your body is fighting something. A doctor should check the cause, especially in children and older adults.',
    selfCare: [
      'Rest and drink plenty of fluids.',
      'Wear light clothing and keep the room comfortable.',
      'Note the temperature and how long it has lasted to tell the doctor.',
    ],
    seeDoctorIf: [
      'Fever lasts more than 2-3 days.',
      'A child under 3 months has any fever.',
      'Rash, stiff neck, confusion or repeated vomiting.',
    ],
  ),
  HealthTopic(
    title: 'Headache',
    concernLabel: 'Headache',
    keywords: ['headache', 'migraine', 'head pain', 'head hurts'],
    summary: 'Headaches have many causes, from stress and poor sleep to eye strain. A doctor can find the pattern.',
    exercises: [
      'Neck and shoulder rolls, 10 slow circles each way.',
      'Gentle neck side stretch, hold 20 seconds each side.',
      'Slow deep breathing: in for 4, out for 6, for 2 minutes.',
    ],
    selfCare: [
      'Drink water and avoid skipping meals.',
      'Rest in a quiet, dim room.',
      'Reduce screen time and keep a regular sleep schedule.',
    ],
    seeDoctorIf: [
      'The worst headache of your life or a sudden severe one.',
      'Headache with vision changes, weakness or confusion.',
      'Headaches are getting more frequent.',
    ],
  ),
  HealthTopic(
    title: 'Tooth or gum problem',
    concernLabel: 'Dental',
    keywords: ['tooth', 'teeth', 'gum', 'dental', 'cavity', 'jaw'],
    summary: 'Tooth pain rarely goes away on its own. A dentist can treat the cause before it spreads.',
    selfCare: [
      'Rinse gently with warm salt water.',
      'Brush softly twice a day and floss.',
      'Avoid very hot, cold or sugary foods until seen.',
    ],
    seeDoctorIf: [
      'Swelling of the face or gums.',
      'Fever with tooth pain.',
      'Pain lasting more than a day or two.',
    ],
  ),
  HealthTopic(
    title: 'Skin problem',
    concernLabel: 'Skin Rash',
    keywords: ['skin', 'rash', 'itch', 'acne', 'pimple', 'allergy', 'eczema', 'hair fall'],
    summary: 'A dermatologist can identify the cause of rashes, itching, acne or hair problems.',
    selfCare: [
      'Keep the area clean and dry; avoid scratching.',
      'Wear loose cotton clothing.',
      'Avoid new soaps or cosmetics until you know the trigger.',
    ],
    seeDoctorIf: [
      'The rash spreads quickly or blisters.',
      'Rash with fever or swelling of lips/face.',
    ],
  ),
  HealthTopic(
    title: 'Stomach trouble',
    concernLabel: 'Stomach Pain',
    keywords: ['stomach', 'abdomen', 'vomit', 'nausea', 'diarrhea', 'diarrhoea', 'loose motion', 'acidity', 'constipation', 'gas'],
    summary: 'Stomach problems are often food-related. A general physician or gastroenterologist can help.',
    selfCare: [
      'Sip water or oral rehydration solution often.',
      'Eat light, simple food; avoid oily and spicy meals.',
      'Rest, and wash hands before eating.',
    ],
    seeDoctorIf: [
      'Blood in vomit or stool.',
      'Severe or one-sided abdominal pain.',
      'Signs of dehydration: dry mouth, very little urine, dizziness.',
    ],
  ),
  HealthTopic(
    title: 'Eye problem',
    concernLabel: 'Eye Problems',
    keywords: ['eye', 'vision', 'blurry', 'red eye', 'watering'],
    summary: 'An eye specialist should check any change in vision or lasting eye discomfort.',
    selfCare: [
      'Follow the 20-20-20 rule: every 20 minutes look 20 feet away for 20 seconds.',
      'Do not rub your eyes.',
      'Wash hands before touching your face.',
    ],
    seeDoctorIf: [
      'Sudden loss or blurring of vision.',
      'Eye injury or severe pain.',
    ],
  ),
  HealthTopic(
    title: 'Ear, nose or throat',
    concernLabel: 'Ear / Nose / Throat',
    keywords: ['ear', 'hearing', 'sinus', 'nose bleed', 'tonsil', 'voice'],
    summary: 'An ENT specialist can examine ear, sinus and throat problems properly.',
    selfCare: [
      'Keep ears dry and do not insert anything into them.',
      'Steam can ease sinus congestion.',
    ],
    seeDoctorIf: [
      'Ear discharge or sudden hearing loss.',
      'Difficulty swallowing.',
    ],
  ),
  HealthTopic(
    title: 'Heart and blood pressure',
    concernLabel: 'Heart & BP',
    keywords: ['heart', 'palpitation', 'blood pressure', 'bp', 'hypertension'],
    summary: 'Heart and blood-pressure concerns need a proper check by a cardiologist.',
    exercises: [
      'Only light walking unless your doctor has cleared you for more.',
    ],
    selfCare: [
      'Reduce salt and avoid smoking.',
      'Keep a note of your readings to show the doctor.',
    ],
    seeDoctorIf: [
      'Chest discomfort, breathlessness or fainting: seek emergency care.',
    ],
  ),
  HealthTopic(
    title: "Women's health",
    concernLabel: "Women's Health",
    keywords: ['period', 'pregnan', 'menstrual', 'pcos', 'pcod', 'breast', 'menopause'],
    summary: 'A gynecologist can help with periods, pregnancy and other concerns.',
    selfCare: [
      'Track your cycle dates to share with the doctor.',
      'Eat balanced meals and stay hydrated.',
    ],
    seeDoctorIf: [
      'Very heavy or very painful periods.',
      'Bleeding during pregnancy.',
    ],
  ),
  HealthTopic(
    title: 'Child health',
    concernLabel: 'Child Health',
    keywords: ['child', 'baby', 'infant', 'toddler', 'kid', 'vaccin'],
    summary: 'A pediatrician is the best person for any concern about a baby or child.',
    selfCare: [
      'Keep the child hydrated and comfortable.',
      'Keep vaccinations up to date.',
    ],
    seeDoctorIf: [
      'A baby is not feeding, very drowsy or has a high fever.',
    ],
  ),
  HealthTopic(
    title: 'Stress, anxiety or low mood',
    concernLabel: 'Mental Health',
    keywords: ['stress', 'anxiety', 'anxious', 'depress', 'sad', 'panic', 'sleep', 'insomnia', 'worry', 'low mood'],
    summary: 'You are not alone, and help works. A psychiatrist can listen and guide you.',
    exercises: [
      'Box breathing: in 4, hold 4, out 4, hold 4, for 2 minutes.',
      'A 15-20 minute walk outdoors.',
      'Progressive muscle relaxation before bed.',
    ],
    selfCare: [
      'Keep a regular sleep and meal routine.',
      'Talk to someone you trust.',
      'Limit late-night screens and caffeine.',
    ],
    seeDoctorIf: [
      'Low mood lasts more than two weeks.',
      'You have thoughts of harming yourself: call a helpline or emergency services right away.',
    ],
  ),
  HealthTopic(
    title: 'Diabetes',
    concernLabel: 'Diabetes',
    keywords: ['diabetes', 'sugar', 'thirst', 'frequent urination'],
    summary: 'A diabetologist can check your sugar levels and plan care.',
    exercises: [
      'A 30-minute brisk walk most days, if your doctor agrees.',
    ],
    selfCare: [
      'Choose whole grains, vegetables and protein; limit sweets.',
      'Keep regular meal times.',
    ],
    seeDoctorIf: [
      'Excess thirst, weight loss or blurred vision.',
    ],
  ),
];

class HealthResult {
  final HealthTopic? topic;
  final bool emergency;
  const HealthResult({this.topic, this.emergency = false});
}

/// Finds the best matching topic by keyword score.
HealthResult analyseSymptoms(String input) {
  final String text = input.toLowerCase();
  for (final String w in kEmergencyWords) {
    if (text.contains(w)) return const HealthResult(emergency: true);
  }
  HealthTopic? best;
  int bestScore = 0;
  for (final HealthTopic topic in kHealthTopics) {
    int score = 0;
    for (final String k in topic.keywords) {
      if (text.contains(k)) score += k.length;
    }
    if (score > bestScore) {
      bestScore = score;
      best = topic;
    }
  }
  return HealthResult(topic: best);
}
