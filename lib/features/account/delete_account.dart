import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../auth/data/auth_service.dart';
import '../doctors/data/doctor_repository.dart';
import '../reports/data/medical_report.dart';
import '../reports/data/report_repository.dart';

/// "Delete account" (required by Google Play): erases what the user owns now,
/// files a deletion request so remaining shared records (appointments,
/// prescriptions) are cleaned up within 30 days, then deletes the sign-in.
class DeleteAccountButton extends StatelessWidget {
  final bool isDoctor;

  const DeleteAccountButton({super.key, required this.isDoctor});

  Future<void> _start(BuildContext context) async {
    final NavigatorState nav = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String? password = await showDialog<String>(
      context: context,
      builder: (_) => _ConfirmDialog(isDoctor: isDoctor),
    );
    if (password == null) return;
    showDialog<void>(
      context: nav.context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator(color: AppColors.white)),
      ),
    );
    try {
      await AccountDeletion.run(password: password, isDoctor: isDoctor);
      nav.pop(); // spinner; the app returns to the sign-in screen by itself
    } catch (e) {
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text(_message(e))));
    }
  }

  static String _message(Object e) {
    if (e is FirebaseAuthException &&
        (e.code == 'wrong-password' || e.code == 'invalid-credential')) {
      return 'That password is not correct. Your account was not deleted.';
    }
    return 'Could not delete the account: ${AuthService.friendlyError(e)}';
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => _start(context),
      icon: const Icon(Icons.delete_forever_outlined, size: 20),
      label: const Text('Delete account'),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.danger,
        minimumSize: const Size.fromHeight(46),
      ),
    );
  }
}

/// Confirmation with the password (Firebase requires a fresh sign-in to delete).
/// Owns its own controller, disposed only after the dialog has closed.
class _ConfirmDialog extends StatefulWidget {
  final bool isDoctor;

  const _ConfirmDialog({required this.isDoctor});

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final TextEditingController _pw = TextEditingController();
  bool _understood = false;
  bool _hide = true;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  void _close([String? v]) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final bool ready = _understood && _pw.text.isNotEmpty;
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.isDoctor
                  ? 'Your doctor profile and sign-in will be deleted, and patients will no longer '
                      'find you. Prescriptions you issued are kept only as long as the law requires.'
                  : 'Your profile, saved documents, reports, X-rays and transcripts will be deleted. '
                      'Remaining appointment and prescription records are erased within 30 days, '
                      'except where the law requires your doctor to keep them.',
              style: const TextStyle(height: 1.4),
            ),
            const SizedBox(height: 10),
            const Text('This cannot be undone.', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(
              controller: _pw,
              obscureText: _hide,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Your password',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _understood,
              activeColor: AppColors.danger,
              onChanged: (bool? v) => setState(() => _understood = v ?? false),
              title: const Text('I understand my data will be deleted', style: TextStyle(fontSize: 14)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => _close(), child: const Text('Keep my account')),
        FilledButton(
          onPressed: ready ? () => _close(_pw.text) : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}

class AccountDeletion {
  AccountDeletion._();

  static Future<void> run({required String password, required bool isDoctor}) async {
    final User user = FirebaseAuth.instance.currentUser!;
    final String uid = user.uid;
    final FirebaseFirestore db = FirebaseFirestore.instance;

    // 1 · Prove it's really them (Firebase only deletes after a recent sign-in).
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email ?? '', password: password),
    );

    // 2 · Record the request, so shared records are finished within 30 days.
    await db.collection('deletionRequests').doc(uid).set(<String, dynamic>{
      'uid': uid,
      'email': user.email,
      'role': isDoctor ? 'doctor' : 'patient',
      'requestedAt': FieldValue.serverTimestamp(),
    });

    // 3 · Reports and X-rays this user uploaded (with their page images).
    final QuerySnapshot<Map<String, dynamic>> reps = await db
        .collection('reports')
        .where(isDoctor ? 'doctorUid' : 'patientUid', isEqualTo: uid)
        .get();
    final List<MedicalReport> mine = reps.docs
        .map(MedicalReport.fromDoc)
        .where((MedicalReport r) => r.uploaderUid == uid)
        .toList();
    await ReportRepository.instance.deleteAll(mine);

    // 4 · Patient's consultation transcripts.
    if (!isDoctor) {
      final QuerySnapshot<Map<String, dynamic>> tr =
          await db.collection('transcripts').where('patientUid', isEqualTo: uid).get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in tr.docs) {
        await d.reference.delete();
      }
    }

    // 5 · Doctor: templates, voice counts, then the profile (before the user
    // doc: the rule checks the doctor role there).
    if (isDoctor) {
      final QuerySnapshot<Map<String, dynamic>> tpl =
          await db.collection('rxTemplates').where('doctorUid', isEqualTo: uid).get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in tpl.docs) {
        await d.reference.delete();
      }
      try {
        await db.collection('voiceStats').doc(uid).delete();
      } catch (_) {}
      await DoctorRepository.instance.deletePrivate(uid); // private signature
      await db.collection('doctors').doc(uid).delete();
    }

    // 6 · Profile, bookmarks, role.
    await db.collection('users').doc(uid).delete();

    // 7 · The sign-in itself. The app then returns to the sign-in screen.
    await user.delete();
  }
}
