enum UserRole { patient, doctor, doctorPending, admin }

extension UserRoleX on UserRole {
  String get label {
    switch (this) {
      case UserRole.patient:      return 'Patient';
      case UserRole.doctor:       return 'Doctor';
      case UserRole.doctorPending:return 'Doctor (pending)';
      case UserRole.admin:        return 'Admin';
    }
  }

  static UserRole fromString(String? s) {
    switch (s) {
      case 'doctor':         return UserRole.doctor;
      case 'doctor_pending': return UserRole.doctorPending;
      case 'admin':          return UserRole.admin;
      default:               return UserRole.patient;
    }
  }

  String get firestoreValue {
    switch (this) {
      case UserRole.patient:       return 'patient';
      case UserRole.doctor:        return 'doctor';
      case UserRole.doctorPending: return 'doctor_pending';
      case UserRole.admin:         return 'admin';
    }
  }
}
