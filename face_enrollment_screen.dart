import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../services/services.dart';

class FaceEnrollmentScreen extends StatefulWidget {
  final Student student;

  const FaceEnrollmentScreen({super.key, required this.student});

  @override
  State<FaceEnrollmentScreen> createState() => _FaceEnrollmentScreenState();
}

class _FaceEnrollmentScreenState extends State<FaceEnrollmentScreen> {
  CameraController? _controller;
  late FaceRecognitionService _faceService;
  bool _isProcessing = false;
  String _status = 'Position your face in the camera';

  @override
  void initState() {
    super.initState();
    _faceService = FaceRecognitionService();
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
        title: const Text('Face Enrollment'),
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
                      const SizedBox(height: 16),
                      _isProcessing
                          ? const CircularProgressIndicator(color: Colors.white)
                          : ElevatedButton(
                              onPressed: _captureFace,
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 50),
                              ),
                              child: const Text('Capture Face'),
                            ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _captureFace() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    setState(() {
      _isProcessing = true;
      _status = 'Processing...';
    });

    try {
      final result = await _faceService.captureFaceEmbedding(_controller!);

      if (result != null) {
        final embeddings = result['embeddings'] as List<double>;

        // Update student with face data
        final updatedStudent = Student(
          id: widget.student.id,
          name: widget.student.name,
          email: widget.student.email,
          faceImageUrl: widget.student.faceImageUrl,
          faceEmbeddings: embeddings,
          isEnrolled: true,
          createdAt: widget.student.createdAt,
        );

        // Save to Firebase
        final firebaseService = FirebaseService();
        await firebaseService.updateStudent(updatedStudent);

        // Save to local database
        final localDb = LocalDatabaseService();
        await localDb.insertStudent(updatedStudent);

        setState(() {
          _status = 'Face enrolled successfully!';
        });

        // Show success and go back
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Face enrolled successfully!')),
        );

        Future.delayed(const Duration(seconds: 2), () {
          Navigator.of(context).pop();
        });
      } else {
        setState(() {
          _status = 'No face detected. Please try again.';
          _isProcessing = false;
        });
      }
    } catch (e) {
      setState(() {
        _status = 'Error occurred. Please try again.';
        _isProcessing = false;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _faceService.dispose();
    super.dispose();
  }
}