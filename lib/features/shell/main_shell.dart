import 'package:flutter/material.dart';

import '../../core/constants/user_role.dart';
import '../../shared/widgets/floating_nav_bar.dart';
import '../../shared/widgets/hero_background.dart';
import '../../shared/widgets/placeholder_page.dart';
import '../appointments/presentation/doctor_appointments_page.dart';
import '../appointments/presentation/patient_home_page.dart';
import '../doctors/presentation/doctor_profile_tab.dart';
import '../prescriptions/presentation/documents_page.dart';
import '../profile/profile_page.dart';
import '../search/search_page.dart';
import 'shell_navigation.dart';

/// Holds the 5-tab navigation. Tabs differ for patients and doctors.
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
    NavItem(icon: Icons.description_outlined, activeIcon: Icons.description_rounded, label: 'Documents'),
    NavItem(icon: Icons.sports_esports_outlined, activeIcon: Icons.sports_esports_rounded, label: 'Games'),
    NavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
  ];

  static const List<NavItem> _doctorItems = [
    NavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    NavItem(icon: Icons.newspaper_outlined, activeIcon: Icons.newspaper_rounded, label: 'News'),
    NavItem(icon: Icons.event_note_outlined, activeIcon: Icons.event_note_rounded, label: 'Appointments'),
    NavItem(icon: Icons.history_outlined, activeIcon: Icons.history_rounded, label: 'Records'),
    NavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
  ];

  static const List<Widget> _patientPages = [
    PatientHomePage(),
    SearchPage(),
    DocumentsPage(),
    PlaceholderPage(title: 'Games'),
    ProfilePage(role: UserRole.patient),
  ];

  static const List<Widget> _doctorPages = [
    PlaceholderPage(title: 'Doctor Home'),
    PlaceholderPage(title: 'Health News'),
    DoctorAppointmentsPage(),
    PlaceholderPage(title: 'Past Records'),
    DoctorProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    final bool isDoctor = widget.role == UserRole.doctor;

    return Scaffold(
      extendBody: true,
      body: HeroBackground(
        child: IndexedStack(
          index: _index,
          children: isDoctor ? _doctorPages : _patientPages,
        ),
      ),
      bottomNavigationBar: FloatingNavBar(
        items: isDoctor ? _doctorItems : _patientItems,
        currentIndex: _index,
        onTap: (int i) => setState(() => _index = i),
      ),
    );
  }
}
