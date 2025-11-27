import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import 'admin_dashboard_screen.dart';
import 'teacher_dashboard_screen.dart';
import 'student_dashboard_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    // Default to admin if not authenticated
    final effectiveUser = user ?? User(
      id: 'default-admin',
      name: 'Admin',
      email: 'admin@example.com',
      role: UserRole.admin,
    );

    Widget dashboard;
    switch (effectiveUser.role) {
      case UserRole.admin:
        dashboard = const AdminDashboardScreen();
        break;
      case UserRole.teacher:
        dashboard = const TeacherDashboardScreen();
        break;
      case UserRole.student:
        dashboard = const StudentDashboardScreen();
        break;
      default:
        dashboard = const Center(child: Text("Peran pengguna tidak dikenal"));
        break;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Absen Cerdas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authProvider.signOut();
            },
          ),
        ],
      ),
      body: dashboard,
    );
  }
}

// **CATATAN:** Bagian yang error di bawah ini telah dihapus.
// import 'admin_dashboard_screen.dart';
// import 'teacher_dashboard_screen.dart';
// import 'student_dashboard_screen.dart';