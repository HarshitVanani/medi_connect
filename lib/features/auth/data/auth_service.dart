import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../notifications/push_service.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/errors/app_exception.dart';

/// All Firebase Auth + user-profile logic lives here.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<User?> get authChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Stream<DocumentSnapshot<Map<String, dynamic>>> userDoc(String uid) =>
      _db.collection('users').doc(uid).snapshots();

  /// Domains a doctor is allowed to sign up with.
  /// Stored in Firestore: config/doctorSignup  { allowedDomains: [...] }
  /// Falls back to this list if the config doc doesn't exist yet.
  static const List<String> _defaultAllowedDomains = [
    'hospital.com',
    'clinic.com',
    'med.in',
    'aiims.edu',
    'apollohospitals.com',
    'fortishealthcare.com',
    'manipalhospitals.com',
    // Add your clinic domain here, or update via Firestore config.
  ];

  Future<List<String>> _allowedDomains() async {
    try {
      final doc = await _db.collection('config').doc('doctorSignup').get();
      if (doc.exists) {
        final List<dynamic>? domains =
            doc.data()?['allowedDomains'] as List<dynamic>?;
        if (domains != null && domains.isNotEmpty) {
          return domains.map((d) => d.toString().toLowerCase()).toList();
        }
      }
    } catch (_) {}
    return _defaultAllowedDomains;
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? mciNumber, // required for doctors
  }) async {
    // ── Doctor-specific validation ──────────────────────────────────────────
    // Domain check removed: any email is allowed for doctors.
    // Verification is done by MCI number + admin approval instead.
    if (role == UserRole.doctor) {
      if (mciNumber == null || mciNumber.trim().isEmpty) {
        throw const AppException('Enter your MCI / NMC registration number.');
      }
    }
    // ────────────────────────────────────────────────────────────────────────

    final UserCredential cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final User user = cred.user!;
    try {
      await user.updateDisplayName(name.trim());

      // Doctors start as pending; admin must approve them.
      final String roleValue = role == UserRole.doctor
          ? UserRole.doctorPending.firestoreValue
          : role.firestoreValue;

      final Map<String, dynamic> userMap = {
        'name': name.trim(),
        'email': email.trim(),
        'role': roleValue,
        'createdAt': FieldValue.serverTimestamp(),
      };
      if (role == UserRole.doctor && mciNumber != null) {
        userMap['mciNumber'] = mciNumber.trim().toUpperCase();
        userMap['approvedAt'] = null;
        userMap['approvedBy'] = null;
      }

      await _db.collection('users').doc(user.uid).set(userMap);
    } catch (_) {
      await user.delete();
      rethrow;
    }
    // Ask the user to confirm their e-mail address (the admin checks this
    // before approving a doctor). Not fatal if the e-mail can't be sent now.
    try {
      await user.sendEmailVerification();
    } catch (_) {}
  }

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() async {
    await PushService.forgetDevice();
    await _auth.signOut();
  }

  static String friendlyError(Object error) {
    if (error is AppException) return error.message;
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'An account with this email already exists.';
        case 'invalid-email':
          return 'Enter a valid email address.';
        case 'weak-password':
          return 'Use a stronger password: at least 8 characters with letters and a number.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Incorrect email or password.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'requires-recent-login':
          return 'Please sign in again and retry.';
        default:
          // Never show raw server messages to users.
          return 'Something went wrong. Please try again.';
      }
    }
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'This action is not allowed for your account.';
    }
    return 'Something went wrong. Please try again.';
  }
}
