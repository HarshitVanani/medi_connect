import 'package:flutter/material.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/auth_scaffold.dart';
import '../../../shared/widgets/primary_button.dart';
import '../data/auth_service.dart';
import 'role_selector.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name     = TextEditingController();
  final TextEditingController _email    = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm  = TextEditingController();
  final TextEditingController _mci      = TextEditingController();
  UserRole _role = UserRole.patient;
  bool _obscure  = true;
  bool _loading  = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose(); _email.dispose(); _password.dispose();
    _confirm.dispose(); _mci.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _loading = true; _error = null; });
    try {
      await AuthService.instance.signUp(
        name:      _name.text,
        email:     _email.text,
        password:  _password.text,
        role:      _role,
        mciNumber: _role == UserRole.doctor ? _mci.text : null,
      );
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final bool isDoctor = _role == UserRole.doctor;

    return AuthScaffold(
      showBack: true,
      title: 'Create your\naccount.',
      subtitle: 'Choose how you will use MediConnect.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('I AM A',
                style: t.labelSmall?.copyWith(
                    color: AppColors.inkMuted, letterSpacing: 1.6)),
            const SizedBox(height: 10),
            RoleSelector(
              value: _role,
              onChanged: (UserRole r) => setState(() => _role = r),
            ),
            const SizedBox(height: 20),

            // ── Doctor notice ──────────────────────────────────────────────
            if (isDoctor) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.creamDeep,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        color: AppColors.red, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Doctor accounts are reviewed by an administrator before activation. '
                        'You will need an institutional email address and your MCI / NMC registration number.',
                        style: t.bodySmall?.copyWith(color: AppColors.ink),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            // ───────────────────────────────────────────────────────────────

            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: isDoctor ? 'Full name (as on degree)' : 'Full name',
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().length < 2) ? 'Enter your name' : null,
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: isDoctor
                    ? 'Institutional email (e.g. doctor@apollohospitals.com)'
                    : 'Email',
                prefixIcon: const Icon(Icons.mail_outline_rounded),
              ),
              validator: (v) {
                final val = (v ?? '').trim();
                if (val.isEmpty) return 'Enter your email';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(val)) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // ── MCI number (doctors only) ──────────────────────────────────
            if (isDoctor) ...[
              TextFormField(
                controller: _mci,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'MCI / NMC Registration Number',
                  prefixIcon: Icon(Icons.verified_outlined),
                  hintText: 'e.g. MH-123456',
                ),
                validator: (v) {
                  if (!isDoctor) return null;
                  if (v == null || v.trim().isEmpty) {
                    return 'Enter your MCI / NMC registration number';
                  }
                  if (v.trim().length < 4) return 'Enter a valid registration number';
                  return null;
                },
              ),
              const SizedBox(height: 16),
            ],
            // ───────────────────────────────────────────────────────────────

            TextFormField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(_obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                ),
              ),
              validator: (v) {
                final String p = v ?? '';
                if (p.length < 8) return 'Use at least 8 characters';
                if (!RegExp(r'[A-Za-z]').hasMatch(p) || !RegExp(r'[0-9]').hasMatch(p)) {
                  return 'Use letters and at least one number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirm,
              obscureText: _obscure,
              decoration: const InputDecoration(
                labelText: 'Confirm password',
                prefixIcon: Icon(Icons.lock_reset_rounded),
              ),
              validator: (v) =>
                  v != _password.text ? 'Passwords do not match' : null,
            ),
            const SizedBox(height: 20),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                label: isDoctor ? 'Submit for review' : 'Create account',
                icon: isDoctor
                    ? Icons.send_rounded
                    : Icons.arrow_forward_rounded,
                loading: _loading,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
