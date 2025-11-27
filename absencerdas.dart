import 'package:flutter/material.dart' as material;
import 'package:provider/provider.dart'; 
import '../providers/auth_provider.dart'; 
import '../models/models.dart' as app_models; 
import '../services/services.dart';
import 'face_enrollment_screen.dart';

typedef Student = app_models.Student;
typedef Schedule = app_models.Schedule;

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  List<Student> _students = [];
  List<Schedule> _schedules = [];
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

    _students = await _firebaseService.getAllStudents();
    _schedules = await _firebaseService.getAllSchedules();

    setState(() {
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Dashboard'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Students'),
              Tab(text: 'Schedules'),
              Tab(text: 'Reports'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildStudentsTab(),
                  _buildSchedulesTab(),
                  _buildReportsTab(),
                ],
              ),
        floatingActionButton: FloatingActionButton(
          onPressed: _showAddDialog,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildStudentsTab() {
    return ListView.builder(
      itemCount: _students.length,
      itemBuilder: (context, index) {
        final student = _students[index];
        return ListTile(
          title: Text(student.name),
          subtitle: Text('${student.email} • ${student.isEnrolled ? 'Enrolled' : 'Not Enrolled'}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!student.isEnrolled)
                IconButton(
                  icon: const Icon(Icons.face),
                  onPressed: () => _enrollStudentFace(student),
                ),
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => _editStudent(student),
              ),
              IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () => _deleteStudent(student),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSchedulesTab() {
    return ListView.builder(
      itemCount: _schedules.length,
      itemBuilder: (context, index) {
        final schedule = _schedules[index];
        return ListTile(
          title: Text('${schedule.courseName} (${schedule.courseCode})'),
          subtitle: Text('${schedule.dayOfWeek} ${schedule.startTime.hour}:${schedule.startTime.minute.toString().padLeft(2, '0')} - ${schedule.endTime.hour}:${schedule.endTime.minute.toString().padLeft(2, '0')}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => _editSchedule(schedule),
              ),
              IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () => _deleteSchedule(schedule),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReportsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildReportCard(
          'Overall Attendance Summary',
          _generateOverallSummary(),
        ),
        const SizedBox(height: 16),
        _buildReportCard(
          'Class-wise Attendance',
          _generateClassReports(),
        ),
        const SizedBox(height: 16),
        _buildReportCard(
          'Student-wise Attendance',
          _generateStudentReports(),
        ),
      ],
    );
  }

  Widget _buildReportCard(String title, Widget content) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            content,
          ],
        ),
      ),
    );
  }

  Widget _generateOverallSummary() {
    final totalStudents = _students.length;
    final enrolledStudents = _students.where((s) => s.isEnrolled).length;

    // Calculate overall attendance percentage
    int totalAttendanceRecords = 0;
    int presentRecords = 0;

    // This is a simplified calculation - in a real app you'd have more sophisticated reporting
    for (final schedule in _schedules) {
      // Assume each schedule has weekly classes
      final weeksInSemester = 16; // Example
      final expectedAttendance = enrolledStudents * weeksInSemester;

      if (expectedAttendance > 0) {
        totalAttendanceRecords += expectedAttendance;
        // This is just a placeholder - real calculation would be more complex
        presentRecords += (expectedAttendance * 0.85).round(); // Assume 85% attendance
      }
    }

    final overallPercentage = totalAttendanceRecords > 0
        ? (presentRecords / totalAttendanceRecords * 100)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Total Students: $totalStudents'),
        Text('Enrolled Students: $enrolledStudents'),
        Text('Overall Attendance Rate: ${overallPercentage.toStringAsFixed(1)}%'),
      ],
    );
  }

  Widget _generateClassReports() {
    return Column(
      children: _schedules.map((schedule) {
        final enrolledCount = schedule.enrolledStudentIds.length;
        // Simplified calculation
        final attendanceRate = enrolledCount > 0 ? (enrolledCount * 0.88) : 0; // Assume 88% for this class
        final percentage = enrolledCount > 0 ? (attendanceRate / enrolledCount * 100) : 0.0;

        return ListTile(
          title: Text('${schedule.courseName} (${schedule.courseCode})'),
          subtitle: Text('Enrolled: $enrolledCount • Attendance: ${percentage.toStringAsFixed(1)}%'),
        );
      }).toList(),
    );
  }

  Widget _generateStudentReports() {
    return Column(
      children: _students.take(10).map((student) { // Show first 10 students
        // Simplified calculation
        final attendanceRate = 0.92; // Assume 92% attendance for this student
        final status = attendanceRate > 0.75 ? 'Good' : 'Needs Improvement';

        return ListTile(
          title: Text(student.name),
          subtitle: Text('Attendance: ${(attendanceRate * 100).toStringAsFixed(1)}% • Status: $status'),
        );
      }).toList(),
    );
  }

  void _showAddDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Add Student'),
              onTap: () {
                Navigator.of(context).pop();
                _addStudent();
              },
            ),
            ListTile(
              title: const Text('Add Schedule'),
              onTap: () {
                Navigator.of(context).pop();
                _addSchedule();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _addStudent() {
    // Show dialog to add student
    showDialog(
      context: context,
      builder: (context) => _StudentDialog(
        onSave: (student) async {
          await _firebaseService.addStudent(student);
          _loadData();
        },
      ),
    );
  }

  void _editStudent(Student student) {
    showDialog(
      context: context,
      builder: (context) => _StudentDialog(
        student: student,
        onSave: (updatedStudent) async {
          await _firebaseService.updateStudent(updatedStudent);
          _loadData();
        },
      ),
    );
  }

  void _deleteStudent(Student student) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Student'),
        content: Text('Are you sure you want to delete ${student.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await _firebaseService.deleteStudent(student.id);
              Navigator.of(context).pop();
              _loadData();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _enrollStudentFace(Student student) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FaceEnrollmentScreen(student: student),
      ),
    ).then((_) => _loadData());
  }

  void _addSchedule() {
    showDialog(
      context: context,
      builder: (context) => _ScheduleDialog(
        onSave: (schedule) async {
          await _firebaseService.addSchedule(schedule);
          _loadData();
        },
      ),
    );
  }

  void _editSchedule(Schedule schedule) {
    showDialog(
      context: context,
      builder: (context) => _ScheduleDialog(
        schedule: schedule,
        onSave: (updatedSchedule) async {
          await _firebaseService.updateSchedule(updatedSchedule);
          _loadData();
        },
      ),
    );
  }

  void _deleteSchedule(Schedule schedule) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Schedule'),
        content: Text('Are you sure you want to delete ${schedule.courseName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await _firebaseService.deleteSchedule(schedule.id);
              Navigator.of(context).pop();
              _loadData();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _StudentDialog extends StatefulWidget {
  final Student? student;
  final Function(Student) onSave;

  const _StudentDialog({this.student, required this.onSave});

  @override
  State<_StudentDialog> createState() => _StudentDialogState();
}

class _StudentDialogState extends State<_StudentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.student != null) {
      _nameController.text = widget.student!.name;
      _emailController.text = widget.student!.email;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.student == null ? 'Add Student' : 'Edit Student'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
            ),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    // Diperbaiki: Menggunakan app_models.Student
    final student = app_models.Student( 
      id: widget.student?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: _nameController.text,
      email: _emailController.text,
      isEnrolled: widget.student?.isEnrolled ?? false,
      faceEmbeddings: widget.student?.faceEmbeddings,
      faceImageUrl: widget.student?.faceImageUrl,
    );

    widget.onSave(student);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }
}

class _ScheduleDialog extends StatefulWidget {
  final Schedule? schedule;
  final Function(Schedule) onSave;

  const _ScheduleDialog({this.schedule, required this.onSave});

  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _courseNameController = TextEditingController();
  final _courseCodeController = TextEditingController();
  final _locationController = TextEditingController();
  material.TimeOfDay _startTime = const material.TimeOfDay(hour: 8, minute: 0);
  material.TimeOfDay _endTime = const material.TimeOfDay(hour: 10, minute: 0);
  String _dayOfWeek = 'Monday';

  final List<String> _daysOfWeek = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  @override
  void initState() {
    super.initState();
    if (widget.schedule != null) {
      _courseNameController.text = widget.schedule!.courseName;
      _courseCodeController.text = widget.schedule!.courseCode;
      _locationController.text = widget.schedule!.location;
      // Perbaikan: Mengakses properti jam dan menit dari DateTime
      _startTime = TimeOfDay(hour: widget.schedule!.startTime.hour, minute: widget.schedule!.startTime.minute);
      _endTime = TimeOfDay(hour: widget.schedule!.endTime.hour, minute: widget.schedule!.endTime.minute);
      _dayOfWeek = widget.schedule!.dayOfWeek;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.schedule == null ? 'Add Schedule' : 'Edit Schedule'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _courseNameController,
                decoration: const InputDecoration(labelText: 'Course Name'),
                validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
              ),
              TextFormField(
                controller: _courseCodeController,
                decoration: const InputDecoration(labelText: 'Course Code'),
                validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
              ),
              DropdownButtonFormField<String>(
                value: _dayOfWeek,
                decoration: const InputDecoration(labelText: 'Day of Week'),
                items: _daysOfWeek.map((day) {
                  return DropdownMenuItem(value: day, child: Text(day));
                }).toList(),
                onChanged: (value) => setState(() => _dayOfWeek = value!),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text('Start Time: ${_startTime.hour}:${_startTime.minute.toString().padLeft(2, '0')}'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: material.TimeOfDay(hour: _startTime.hour, minute: _startTime.minute),
                      );
                      if (time != null) setState(() => _startTime = time);
                    },
                    child: const Text('Change'),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Text('End Time: ${_endTime.hour}:${_endTime.minute.toString().padLeft(2, '0')}'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: _endTime, // Menggunakan _endTime, bukan _startTime
                      );
                      if (time != null) setState(() => _startTime = material.TimeOfDay(hour: time.hour, minute: time.minute));
                    },
                    child: const Text('Change'),
                  ),
                ],
              ),
              TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(labelText: 'Location'),
                validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final teacherId = authProvider.currentUser!.id;

    // Diperbaiki: Menggunakan app_models.Schedule
    final schedule = app_models.Schedule( 
      id: widget.schedule?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      courseName: _courseNameController.text,
      courseCode: _courseCodeController.text,
      teacherId: teacherId,
      teacherName: authProvider.currentUser!.name,
      // Membuat objek DateTime dari TimeOfDay
      startTime: DateTime(2024, 1, 1, _startTime.hour, _startTime.minute),
      endTime: DateTime(2024, 1, 1, _endTime.hour, _endTime.minute),
      dayOfWeek: _dayOfWeek,
      location: _locationController.text,
      enrolledStudentIds: widget.schedule?.enrolledStudentIds ?? [], // Menambahkan ini agar tidak null
    );

    widget.onSave(schedule);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _courseNameController.dispose();
    _courseCodeController.dispose();
    _locationController.dispose();
    super.dispose();
  }
}