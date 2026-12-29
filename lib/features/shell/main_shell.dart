import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

import '../../core/constants/user_role.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/floating_nav_bar.dart';
import '../../shared/widgets/responsive.dart';
import '../appointments/presentation/doctor_appointments_page.dart';
import '../appointments/presentation/patient_home_page.dart';
import '../appointments/presentation/recent_page.dart';
import '../doctors/presentation/doctor_home_page.dart';
import '../health_ai/health_ai_page.dart';
import '../news/news_page.dart';
import '../transcribe/transcribe_page.dart';
import '../doctors/presentation/doctor_profile_tab.dart';
import '../prescriptions/presentation/documents_page.dart';
import '../profile/profile_page.dart';
import '../reports/presentation/doctor_reports_page.dart';
import '../search/search_page.dart';
import '../auth/data/auth_service.dart';
import '../doctors/data/doctor_repository.dart';
import '../notifications/push_service.dart';
import 'shell_navigation.dart';

/// Holds the bottom navigation. Patients and doctors get different tabs.
///
/// Patient: Home, Search, Health AI, Care Plan, Transcribe, My Health
/// Doctor:  Home, OPD, Records, Reports, News, Profile
class MainShell extends StatefulWidget {
  final UserRole role;

  const MainShell({super.key, required this.role});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    ShellNavigation.requestedTab.addListener(_onTabRequested);
    PushService.start(); // register this phone for appointment alerts
    // Security: move an old public signature into the doctor's private doc.
    final String? uid = AuthService.instance.currentUser?.uid;
    if (widget.role == UserRole.doctor && uid != null) {
      DoctorRepository.instance.migrateSignature(uid);
    }
  }

  @override
  void dispose() {
    ShellNavigation.requestedTab.removeListener(_onTabRequested);
    super.dispose();
  }

  void _onTabRequested() {
    final int? i = ShellNavigation.requestedTab.value;
    if (i == null) return;
    ShellNavigation.requestedTab.value = null;
    if (mounted) setState(() => _index = i);
  }

  static const List<NavItem> _patientItems = [
    NavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    NavItem(icon: Icons.search_rounded, activeIcon: Icons.search_rounded, label: 'Search'),
    NavItem(icon: Icons.auto_awesome_outlined, activeIcon: Icons.auto_awesome, label: 'Health AI'),
    NavItem(icon: Icons.assignment_outlined, activeIcon: Icons.assignment_rounded, label: 'Care Plan'),
    NavItem(icon: Icons.mic_none_rounded, activeIcon: Icons.mic_rounded, label: 'Transcribe'),
    NavItem(icon: Icons.monitor_heart_outlined, activeIcon: Icons.monitor_heart, label: 'My Health'),
  ];

  static const List<NavItem> _doctorItems = [
    NavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    NavItem(icon: Icons.event_note_outlined, activeIcon: Icons.event_note_rounded, label: 'OPD'),
    NavItem(icon: Icons.history_outlined, activeIcon: Icons.history_rounded, label: 'Records'),
    NavItem(icon: Icons.folder_copy_outlined, activeIcon: Icons.folder_copy_rounded, label: 'Reports'),
    NavItem(icon: Icons.newspaper_outlined, activeIcon: Icons.newspaper_rounded, label: 'News'),
    NavItem(icon: Icons.medical_services_outlined, activeIcon: Icons.medical_services_rounded, label: 'Profile'),
  ];

  static const List<Widget> _patientPages = [
    PatientHomePage(),
    SearchPage(),
    HealthAiPage(),
    DocumentsPage(),
    TranscribePage(),
    ProfilePage(role: UserRole.patient),
  ];

  static const List<Widget> _doctorPages = [
    DoctorHomePage(),
    DoctorAppointmentsPage(),
    RecentPage(),
    DoctorReportsPage(),
    NewsPage(),
    DoctorProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    final bool isDoctor = widget.role == UserRole.doctor;
    final List<NavItem> items = isDoctor ? _doctorItems : _patientItems;
    final List<Widget> pages = isDoctor ? _doctorPages : _patientPages;
    final int safeIndex = _index < pages.length ? _index : 0;

    // Website on a wide screen: sidebar on the left, content in the middle.
    if (isWide(context)) {
      return Scaffold(
        backgroundColor: AppColors.white,
        body: Row(
          children: [
            _SideNav(
              items: items,
              currentIndex: safeIndex,
              isDoctor: isDoctor,
              onTap: (int i) => setState(() => _index = i),
            ),
            const VerticalDivider(width: 1, thickness: 1, color: AppColors.line),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final double w = box.maxWidth < Breakpoints.content ? box.maxWidth : Breakpoints.content;
                  final MediaQueryData mq = MediaQuery.of(context);
                  return Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: w,
                      child: MediaQuery(
                        data: mq.copyWith(size: Size(w, mq.size.height)),
                        child: AppBackground(
                          child: IndexedStack(index: safeIndex, children: pages),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: AppBackground(
        child: IndexedStack(index: safeIndex, children: pages),
      ),
      bottomNavigationBar: FloatingNavBar(
        items: items,
        currentIndex: safeIndex,
        onTap: (int i) => setState(() => _index = i),
      ),
    );
  }
}

/// Website sidebar: logo, the same tabs as the bottom bar, one per row.
class _SideNav extends StatelessWidget {
  final List<NavItem> items;
  final int currentIndex;
  final bool isDoctor;
  final ValueChanged<int> onTap;

  const _SideNav({
    required this.items,
    required this.currentIndex,
    required this.isDoctor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Container(
      width: 248,
      color: AppColors.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 6),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.red,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.add_rounded, color: AppColors.onRed, size: 28),
                  ),
                  const SizedBox(width: 10),
                  Text('MediConnect',
                      style: t.titleMedium?.copyWith(color: AppColors.red, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
              child: Text(
                isDoctor ? 'DOCTOR' : 'PATIENT',
                style: t.labelSmall?.copyWith(
                    color: AppColors.inkMuted, letterSpacing: 1.6, fontWeight: FontWeight.w600),
              ),
            ),
            for (int i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Material(
                  color: i == currentIndex ? AppColors.creamDeep : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onTap(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Icon(i == currentIndex ? items[i].activeIcon : items[i].icon,
                              size: 22, color: i == currentIndex ? AppColors.red : AppColors.navIcon),
                          const SizedBox(width: 14),
                          Text(
                            items[i].label,
                            style: t.bodyLarge?.copyWith(
                              color: i == currentIndex ? AppColors.red : AppColors.ink,
                              fontWeight: i == currentIndex ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
              child: Text('Book your doctor.\nSkip the waiting room.',
                  style: t.bodySmall?.copyWith(color: AppColors.inkMuted, height: 1.5)),
            ),
          ],
        ),
      ),
    );
  }
}
