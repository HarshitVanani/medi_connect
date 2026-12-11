import 'package:flutter/material.dart';

import '../../core/constants/user_role.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/floating_nav_bar.dart';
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
import 'shell_navigation.dart';

/// Holds the bottom navigation. Patients and doctors get different tabs.
///
/// Patient: Home, Search, Health AI, Care Plan, Transcribe, My Health
/// Doctor:  Home, Appointments, Recent, Reports, News, Doctor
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
    NavItem(icon: Icons.event_note_outlined, activeIcon: Icons.event_note_rounded, label: 'Appointments'),
    NavItem(icon: Icons.history_outlined, activeIcon: Icons.history_rounded, label: 'Recent'),
    NavItem(icon: Icons.folder_copy_outlined, activeIcon: Icons.folder_copy_rounded, label: 'Reports'),
    NavItem(icon: Icons.newspaper_outlined, activeIcon: Icons.newspaper_rounded, label: 'News'),
    NavItem(icon: Icons.medical_services_outlined, activeIcon: Icons.medical_services_rounded, label: 'Doctor'),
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
