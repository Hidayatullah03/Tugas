import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../services/services.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  List<Schedule> _schedules = [];
  List<Attendance> _attendance = [];
  Student? _student;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.currentUser!.id;

    // Get student data
    _student = await _firebaseService.getStudent(userId);

    // Get all schedules
    final allSchedules = await _firebaseService.getAllSchedules();
    _schedules = allSchedules.where((s) => s.enrolledStudentIds.contains(userId)).toList();

    // Get attendance history
    _attendance = await _firebaseService.getAttendanceForStudent(userId);

    setState(() {
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Student Dashboard'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'My Classes'),
              Tab(text: 'Attendance'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildClassesTab(),
                  _buildAttendanceTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildClassesTab() {
    if (_schedules.isEmpty) {
      return const Center(
        child: Text('You are not enrolled in any classes'),
      );
    }

    return ListView.builder(
      itemCount: _schedules.length,
      itemBuilder: (context, index) {
        final schedule = _schedules[index];
        final isActive = schedule.isActiveNow();

        return Card(
          margin: const EdgeInsets.all(8),
          child: ListTile(
            title: Text('${schedule.courseName} (${schedule.courseCode})'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${schedule.dayOfWeek} ${schedule.startTime.hour}:${schedule.startTime.minute.toString().padLeft(2, '0')} - ${schedule.endTime.hour}:${schedule.endTime.minute.toString().padLeft(2, '0')}'),
                Text('Location: ${schedule.location}'),
                Text('Teacher: ${schedule.teacherName}'),
                Text(
                  'Status: ${isActive ? 'In Session' : 'Not in Session'}',
                  style: TextStyle(
                    color: isActive ? Colors.green : Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAttendanceTab() {
    if (_attendance.isEmpty) {
      return const Center(
        child: Text('No attendance records found'),
      );
    }

    // Group attendance by schedule
    final attendanceBySchedule = <String, List<Attendance>>{};
    for (final attendance in _attendance) {
      if (!attendanceBySchedule.containsKey(attendance.scheduleId)) {
        attendanceBySchedule[attendance.scheduleId] = [];
      }
      attendanceBySchedule[attendance.scheduleId]!.add(attendance);
    }

    return ListView.builder(
      itemCount: attendanceBySchedule.length,
      itemBuilder: (context, index) {
        final scheduleId = attendanceBySchedule.keys.elementAt(index);
        final schedule = _schedules.firstWhere(
          (s) => s.id == scheduleId,
          orElse: () => Schedule(
            id: scheduleId,
            courseName: 'Unknown Course',
            courseCode: 'N/A',
            teacherId: '',
            teacherName: 'Unknown Teacher',
            startTime: DateTime.now(),
            endTime: DateTime.now(),
            dayOfWeek: 'N/A',
            location: 'N/A',
          ),
        );
        final attendanceList = attendanceBySchedule[scheduleId]!;

        // Calculate attendance statistics
        final totalClasses = _calculateTotalClasses(schedule);
        final presentCount = attendanceList.where((a) => a.status == AttendanceStatus.present).length;
        final lateCount = attendanceList.where((a) => a.status == AttendanceStatus.late).length;
        final absentCount = totalClasses - presentCount - lateCount;

        final attendancePercentage = totalClasses > 0 ? ((presentCount + lateCount) / totalClasses * 100) : 0.0;

        return Card(
          margin: const EdgeInsets.all(8),
          child: ExpansionTile(
            title: Text('${schedule.courseName} (${schedule.courseCode})'),
            subtitle: Text('Attendance: ${attendancePercentage.toStringAsFixed(1)}% (${presentCount + lateCount}/${totalClasses})'),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatCard('Present', presentCount, Colors.green),
                        _buildStatCard('Late', lateCount, Colors.orange),
                        _buildStatCard('Absent', absentCount, Colors.red),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Recent Attendance',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...attendanceList.take(10).map((a) {
                      final statusColor = a.status == AttendanceStatus.present
                          ? Colors.green
                          : a.status == AttendanceStatus.late
                              ? Colors.orange
                              : Colors.red;

                      return ListTile(
                        dense: true,
                        title: Text('${a.timestamp.day}/${a.timestamp.month}/${a.timestamp.year}'),
                        subtitle: Text('Time: ${a.timestamp.hour}:${a.timestamp.minute.toString().padLeft(2, '0')}'),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            a.status.name.toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard(String label, int count, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            count.toString(),
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  int _calculateTotalClasses(Schedule schedule) {
    // Simple calculation: assume classes happen every week
    // In a real app, you'd have a proper calendar system
    final now = DateTime.now();
    final startDate = DateTime(2024, 1, 1); // Assume semester start
    final weeksPassed = now.difference(startDate).inDays ~/ 7;
    return weeksPassed > 0 ? weeksPassed : 1;
  }
}