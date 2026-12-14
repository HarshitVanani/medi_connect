import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'fairness_report.dart';
import '../../core/utils/name_utils.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/app_card.dart';
import '../auth/data/auth_service.dart';

/// Admin panel: approve or reject pending doctor accounts.
class AdminPanelPage extends StatefulWidget {
  const AdminPanelPage({super.key});

  @override
  State<AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<AdminPanelPage> {
  int _tab = 0; // 0 = doctor approvals, 1 = fairness report

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Admin Panel',
                          style: t.displaySmall?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w300)),
                    ),
                    IconButton(
                      onPressed: () => AuthService.instance.signOut(),
                      icon: const Icon(Icons.logout_rounded,
                          color: AppColors.inkMuted),
                      tooltip: 'Sign out',
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                child: SegmentedButton<int>(
                  segments: const <ButtonSegment<int>>[
                    ButtonSegment<int>(
                      value: 0,
                      icon: Icon(Icons.verified_user_outlined),
                      label: Text('Practitioner verification'),
                    ),
                    ButtonSegment<int>(
                      value: 1,
                      icon: Icon(Icons.balance_rounded),
                      label: Text('Fairness'),
                    ),
                  ],
                  selected: <int>{_tab},
                  onSelectionChanged: (Set<int> v) => setState(() => _tab = v.first),
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: AppColors.red,
                    selectedForegroundColor: AppColors.onRed,
                  ),
                ),
              ),
              Expanded(
                child: _tab == 0 ? const _PendingList() : const FairnessReport(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingList extends StatefulWidget {
  const _PendingList();

  @override
  State<_PendingList> createState() => _PendingListState();
}

class _PendingListState extends State<_PendingList> {
  // Created ONCE. Creating the stream inside build() made it restart on
  // every rebuild (e.g. keyboard closing after login) -> endless loader.
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor_pending')
          .snapshots();

  bool _slow = false;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    _slowTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _slow = true);
    });
    // Separate one-shot read so the real error is printed to the console.
    FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'doctor_pending')
        .get()
        .then((q) => debugPrint('MEDICONNECT admin query OK: ${q.size} pending'))
        .catchError((Object e) {
      debugPrint('MEDICONNECT ERROR (admin query): $e');
      return null;
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          debugPrint('MEDICONNECT ERROR (admin stream): ${snap.error}');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load pending doctors.\n\n${snap.error}\n\n'
                'Make sure the latest Firestore rules are published and your '
                'account has role "admin".',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: AppColors.red),
                if (_slow) ...[
                  const SizedBox(height: 20),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      'Firestore is not answering. Usually this means the '
                      'published rules do not let this account list users. '
                      'Check the debug console for "MEDICONNECT".',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.inkMuted),
                    ),
                  ),
                ],
              ],
            ),
          );
        }
        // Copy before sorting, oldest first.
        final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs =
            List.of(snap.data!.docs)
              ..sort((a, b) {
                final Object? at = a.data()['createdAt'];
                final Object? bt = b.data()['createdAt'];
                if (at is! Timestamp) return 1;
                if (bt is! Timestamp) return -1;
                return at.compareTo(bt);
              });
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_outline_rounded,
                    color: AppColors.success, size: 56),
                const SizedBox(height: 16),
                Text('No practitioners awaiting verification',
                    style: const TextStyle(color: AppColors.inkMuted)),
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) => _DoctorCard(doc: docs[i]),
        );
      },
    );
  }
}

class _DoctorCard extends StatefulWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;

  const _DoctorCard({required this.doc});

  @override
  State<_DoctorCard> createState() => _DoctorCardState();
}

class _DoctorCardState extends State<_DoctorCard> {
  bool _busy = false;

  Future<void> _decide(bool approve) async {
    setState(() => _busy = true);
    final admin = AuthService.instance.currentUser;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.doc.id)
          .update(approve
              ? {
                  'role': 'doctor',
                  'approvedAt': FieldValue.serverTimestamp(),
                  'approvedBy': admin?.uid ?? 'admin',
                }
              : {
                  'role': 'doctor_rejected',
                  'rejectedAt': FieldValue.serverTimestamp(),
                  'rejectedBy': admin?.uid ?? 'admin',
                });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(approve
              ? '${widget.doc['name']} approved ✓'
              : '${widget.doc['name']} rejected'),
          backgroundColor: approve ? AppColors.success : AppColors.danger,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Map<String, dynamic> d = widget.doc.data();
    final String name    = (d['name'] as String?) ?? '—';
    final String email   = (d['email'] as String?) ?? '—';
    final String mci     = (d['mciNumber'] as String?) ?? 'Not provided';
    final Timestamp? ts  = d['createdAt'] as Timestamp?;
    final String joined  = ts != null
        ? prettyDate(ts.toDate().toIso8601String().substring(0, 10))
        : '—';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.creamDeep,
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(
                      color: AppColors.red,
                      fontWeight: FontWeight.w700,
                      fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(withDr(name),
                        style: t.titleSmall?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600)),
                    Text(email,
                        style: t.bodySmall?.copyWith(
                            color: AppColors.inkMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(color: AppColors.line, height: 1),
          const SizedBox(height: 10),
          _Row(label: 'MCI / NMC No.', value: mci),
          _Row(label: 'Email domain',  value: '@${email.split('@').last}'),
          _Row(label: 'Applied on',    value: joined),
          const SizedBox(height: 14),
          if (_busy)
            const Center(
                child: CircularProgressIndicator(color: AppColors.red))
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _decide(false),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(44),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _decide(true),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(44),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;

  const _Row({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style:
                    t.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ),
          Expanded(
            child: Text(value,
                style: t.bodySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
