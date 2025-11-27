import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import '../models/models.dart';
import '../services/services.dart';

class FaceRecognitionScreen extends StatefulWidget {
  final Schedule schedule;

  const FaceRecognitionScreen({super.key, required this.schedule});

  @override
  State<FaceRecognitionScreen> createState() => _FaceRecognitionScreenState();
}

class _FaceRecognitionScreenState extends State<FaceRecognitionScreen> {
  CameraController? _controller;
  late FaceRecognitionService _faceService;
  late FirebaseService _firebaseService;
  late LocalDatabaseService _localDb;
  bool _isProcessing = false;
  String _status = 'Position your face in the camera';
  Student? _recognizedStudent;

  @override
  void initState() {
    super.initState();
    _faceService = FaceRecognitionService();
    _firebaseService = FirebaseService();
    _localDb = LocalDatabaseService();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    final frontCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    await _controller!.initialize();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Attendance: ${widget.schedule.courseName}'),
      ),
      body: _controller == null || !_controller!.value.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: CameraPreview(_controller!),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.black87,
                  child: Column(
                    children: [
                      Text(
                        _status,
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                        textAlign: TextAlign.center,
                      ),
                      if (_recognizedStudent != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Recognized: ${_recognizedStudent!.name}',
                          style: const TextStyle(color: Colors.green, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _isProcessing
                          ? const CircularProgressIndicator(color: Colors.white)
                          : ElevatedButton(
                              onPressed: _recognizeAndMarkAttendance,
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 50),
                              ),
                              child: const Text('Mark Attendance'),
                            ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _recognizeAndMarkAttendance() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    setState(() {
      _isProcessing = true;
      _status = 'Processing...';
      _recognizedStudent = null;
    });

    try {
      // Check location if geofencing is enabled
      Position? position;
      if (widget.schedule.latitude != null && widget.schedule.longitude != null) {
        position = await _getCurrentPosition();
        if (position == null) {
          setState(() {
            _status = 'Location access required for attendance';
            _isProcessing = false;
          });
          return;
        }

        final distance = _calculateDistance(
          position.latitude,
          position.longitude,
          widget.schedule.latitude!,
          widget.schedule.longitude!,
        );

        if (distance > 100) { // 100 meters radius
          setState(() {
            _status = 'You are not in the designated location';
            _isProcessing = false;
          });
          return;
        }
      }

      // Check liveness
      final isLive = await _faceService.isLiveFace(_controller!);
      if (!isLive) {
        setState(() {
          _status = 'Liveness check failed. Please try again.';
          _isProcessing = false;
        });
        return;
      }

      // Capture and recognize face
      final result = await _faceService.captureFaceEmbedding(_controller!);
      if (result == null) {
        setState(() {
          _status = 'No face detected. Please try again.';
          _isProcessing = false;
        });
        return;
      }

      final capturedEmbeddings = result['embeddings'] as List<double>;

      // Get all enrolled students for this schedule
      final allStudents = await _firebaseService.getAllStudents();
      final enrolledStudents = allStudents.where((s) =>
        s.isEnrolled &&
        s.faceEmbeddings != null &&
        widget.schedule.enrolledStudentIds.contains(s.id)
      ).toList();

      // Create embeddings map for recognition
      final embeddingsMap = <String, List<double>>{};
      for (final student in enrolledStudents) {
        embeddingsMap[student.id] = student.faceEmbeddings!;
      }

      // Recognize face
      final recognizedId = _faceService.recognizeFace(capturedEmbeddings, embeddingsMap);

      if (recognizedId == null) {
        setState(() {
          _status = 'Face not recognized. Please try again.';
          _isProcessing = false;
        });
        return;
      }

      final student = enrolledStudents.firstWhere((s) => s.id == recognizedId);

      // Check if already marked attendance today
      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      final existingAttendance = await _firebaseService.getAttendanceForStudent(student.id);
      final todayAttendance = existingAttendance.where((a) =>
        a.scheduleId == widget.schedule.id &&
        a.timestamp.isAfter(startOfDay) &&
        a.timestamp.isBefore(endOfDay)
      ).toList();

      if (todayAttendance.isNotEmpty) {
        setState(() {
          _status = 'Attendance already marked for today';
          _recognizedStudent = student;
          _isProcessing = false;
        });
        return;
      }

      // Determine if late
      final now = DateTime.now();
      final isLate = now.isAfter(widget.schedule.startTime.add(Duration(minutes: widget.schedule.lateThresholdMinutes)));
      final status = isLate ? AttendanceStatus.late : AttendanceStatus.present;

      // Create attendance record
      var attendance = Attendance(
        id: '${student.id}_${widget.schedule.id}_${now.millisecondsSinceEpoch}',
        studentId: student.id,
        scheduleId: widget.schedule.id,
        timestamp: now,
        status: status,
        latitude: position?.latitude,
        longitude: position?.longitude,
        isOffline: false,
      );

      // Try to save to Firebase, fallback to local if offline
      try {
        await _firebaseService.addAttendance(attendance);
        attendance = Attendance(
          id: attendance.id,
          studentId: attendance.studentId,
          scheduleId: attendance.scheduleId,
          timestamp: attendance.timestamp,
          status: attendance.status,
          latitude: attendance.latitude,
          longitude: attendance.longitude,
          isOffline: false, // Successfully synced
          notes: attendance.notes,
        );
      } catch (e) {
        // Offline mode - mark as offline
        attendance = Attendance(
          id: attendance.id,
          studentId: attendance.studentId,
          scheduleId: attendance.scheduleId,
          timestamp: attendance.timestamp,
          status: attendance.status,
          latitude: attendance.latitude,
          longitude: attendance.longitude,
          isOffline: true,
          notes: attendance.notes,
        );
        setState(() {
          _status = 'Attendance saved locally (offline mode)';
        });
      }

      // Always save to local database
      await _localDb.insertAttendance(attendance);

      setState(() {
        _status = 'Attendance marked successfully!';
        _recognizedStudent = student;
        _isProcessing = false;
      });

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Attendance marked for ${student.name}')),
      );

    } catch (e) {
      setState(() {
        _status = 'Error occurred. Please try again.';
        _isProcessing = false;
      });
    }
  }

  Future<Position?> _getCurrentPosition() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      return null;
    }
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371000; // meters
    final double dLat = (lat2 - lat1) * (3.141592653589793 / 180);
    final double dLon = (lon2 - lon1) * (3.141592653589793 / 180);
    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  @override
  void dispose() {
    _controller?.dispose();
    _faceService.dispose();
    super.dispose();
  }
}
