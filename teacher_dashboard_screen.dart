import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../services/services.dart';
import 'face_recognition_screen.dart';
import 'package:intl/intl.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  List<Schedule> _schedules = [];
  List<Attendance> _todayAttendance = [];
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
    final teacherId = authProvider.currentUser!.id;

    _schedules = await _firebaseService.getSchedulesForTeacher(teacherId);

    // Get today's attendance for all schedules
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    _todayAttendance = [];
    for (final schedule in _schedules) {
      final attendance = await _firebaseService.getAttendanceForSchedule(schedule.id);
      _todayAttendance.addAll(attendance.where((a) =>
        a.timestamp.isAfter(startOfDay) && a.timestamp.isBefore(endOfDay)
      ));
    }

    // Schedule notifications for upcoming classes
    await _scheduleClassReminders();

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _scheduleClassReminders() async {
    final notificationService = Provider.of<NotificationService>(context, listen: false);
    await notificationService.cancelAllNotifications();

    final now = DateTime.now();
    for (final schedule in _schedules) {
      // Schedule reminder 15 minutes before class starts
      final reminderTime = DateTime(
        now.year,
        now.month,
        now.day,
        schedule.startTime.hour,
        schedule.startTime.minute,
      ).subtract(const Duration(minutes: 15));

      if (reminderTime.isAfter(now)) {
        await notificationService.scheduleClassReminder(
          id: schedule.id.hashCode,
          title: 'Upcoming Class',
          body: '${schedule.courseName} starts at ${DateFormat('HH:mm').format(schedule.startTime)}',
          scheduledDate: reminderTime,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Teacher Dashboard'),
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
                Text(
                  'Status: ${isActive ? 'Active' : 'Inactive'}',
                  style: TextStyle(
                    color: isActive ? Colors.green : Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            trailing: isActive
                ? ElevatedButton(
                    onPressed: () => _takeAttendance(schedule),
                    child: const Text('Take Attendance'),
                  )
                : null,
          ),
        );
      },
    );
  }

  Widget _buildAttendanceTab() {
    if (_todayAttendance.isEmpty) {
      return const Center(
        child: Text('No attendance records for today'),
      );
    }

    // Group attendance by schedule
    final attendanceBySchedule = <String, List<Attendance>>{};
    for (final attendance in _todayAttendance) {
      if (!attendanceBySchedule.containsKey(attendance.scheduleId)) {
        attendanceBySchedule[attendance.scheduleId] = [];
      }
      attendanceBySchedule[attendance.scheduleId]!.add(attendance);
    }

    return ListView.builder(
      itemCount: attendanceBySchedule.length,
      itemBuilder: (context, index) {
        final scheduleId = attendanceBySchedule.keys.elementAt(index);
        final schedule = _schedules.firstWhere((s) => s.id == scheduleId);
        final attendance = attendanceBySchedule[scheduleId]!;

        return Card(
          margin: const EdgeInsets.all(8),
          child: ExpansionTile(
            title: Text('${schedule.courseName} (${schedule.courseCode})'),
            subtitle: Text('${attendance.length} students marked attendance'),
            children: attendance.map((a) {
              final statusColor = a.status == AttendanceStatus.present
                  ? Colors.green
                  : a.status == AttendanceStatus.late
                      ? Colors.orange
                      : Colors.red;

              return ListTile(
                title: Text('Student ID: ${a.studentId}'),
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
            }).toList(),
          ),
        );
      },
    );
  }

  void _takeAttendance(Schedule schedule) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FaceRecognitionScreen(schedule: schedule),
      ),
    ).then((_) => _loadData());
  }
}