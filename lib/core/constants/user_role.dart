enum UserRole {
  patient,
  doctor;

  String get label => this == UserRole.doctor ? 'Doctor' : 'Patient';

  static UserRole fromString(String? value) =>
      value == 'doctor' ? UserRole.doctor : UserRole.patient;
}
