import 'package:flutter/material.dart';

/// A common health concern shown on the patient home. Tapping it lists the
/// doctors of the matching specialities.
class Concern {
  final String label;
  final IconData icon;
  final List<String> specialities;

  const Concern(this.label, this.icon, this.specialities);
}

const List<Concern> kConcerns = <Concern>[
  Concern('Cold / Flu', Icons.sick_outlined, ['General Physician']),
  Concern('Fever', Icons.device_thermostat_rounded, ['General Physician', 'Pediatrician']),
  Concern('Joint Pain', Icons.accessibility_new_rounded, ['Orthopedic', 'Physiotherapy']),
  Concern('Dental', Icons.sentiment_satisfied_alt_rounded, ['Dentist']),
  Concern('Skin Rash', Icons.healing_rounded, ['Dermatologist']),
  Concern('Stomach Pain', Icons.restaurant_menu_rounded, ['General Physician', 'Gastroenterologist']),
  Concern('Eye Problems', Icons.remove_red_eye_outlined, ['Eye Specialist']),
  Concern('Ear / Nose / Throat', Icons.hearing_rounded, ['ENT Specialist']),
  Concern('Heart & BP', Icons.favorite_border_rounded, ['Cardiologist']),
  Concern("Women's Health", Icons.pregnant_woman_rounded, ['Gynecologist']),
  Concern('Child Health', Icons.child_care_rounded, ['Pediatrician']),
  Concern('Mental Health', Icons.psychology_outlined, ['Psychiatrist']),
  Concern('Diabetes', Icons.bloodtype_outlined, ['Diabetologist', 'General Physician']),
  Concern('Headache', Icons.psychology_alt_outlined, ['Neurologist', 'General Physician']),
  Concern('Back & Muscle Pain', Icons.fitness_center_rounded, ['Physiotherapy', 'Orthopedic']),
];
