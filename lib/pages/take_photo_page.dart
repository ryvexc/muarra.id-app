import 'dart:io';

import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:muarra_app_v1/core/constants/app_colors.dart';
import 'package:muarra_app_v1/models/staff.dart';
import 'package:muarra_app_v1/features/staff/services/absen_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TakePhotoPage extends StatefulWidget {
  final List<Staff> staffs;
  final String initialStaffId;

  const TakePhotoPage({
    super.key,
    required this.staffs,
    required this.initialStaffId,
  });

  @override
  State<TakePhotoPage> createState() => _TakePhotoPageState();
}

class _TakePhotoPageState extends State<TakePhotoPage> {
  final AbsenService _absenService = AbsenService();

  CameraController? _cameraController;

  String? selectedStaffId;
  XFile? capturedImage;

  bool isSubmitting = false;
  bool isOpeningCamera = false;
  bool isCameraReady = false;
  String? cameraError;

  String? selectedCameraName;
  List<CameraDescription> availableCameraList = [];

  Staff? get selectedStaff {
    try {
      return widget.staffs.firstWhere((s) => s.id == selectedStaffId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _submitAbsen() async {
    if (selectedStaffId == null || capturedImage == null) return;

    setState(() => isSubmitting = true);

    try {
      final response = await _absenService.submitAbsen(
        staffId: selectedStaffId!,
        photoPath: capturedImage!.path,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response['message'] ?? 'Absensi berhasil disimpan.'),
        ),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response['message'] ?? 'Absensi berhasil disimpan.'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  Future<void> _initializeCamera() async {
    // Bersihkan controller lama (penting saat "Coba Lagi")
    await _cameraController?.dispose();
    _cameraController = null;

    if (mounted) {
      setState(() {
        isCameraReady = false;
        cameraError = null;
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        throw Exception('Tidak ada kamera yang terdeteksi');
      }

      availableCameraList = cameras;

      // Urutkan: kamera tersimpan dicoba lebih dulu, sisanya menyusul
      final savedCamera = prefs.getString('selected_camera');
      final ordered = [
        ...cameras.where((c) => c.name == savedCamera),
        ...cameras.where((c) => c.name != savedCamera),
      ];

      CameraController? workingController;
      CameraDescription? workingCamera;
      Object? lastError;

      for (final camera in ordered) {
        final controller = CameraController(
          camera,
          ResolutionPreset.medium,
          enableAudio: false,
        );

        try {
          await controller.initialize();
          workingController = controller;
          workingCamera = camera;
          break; // berhasil
        } catch (e) {
          lastError = e;
          debugPrint('Kamera gagal (${camera.name}): $e');
          await controller.dispose();
        }
      }

      if (workingController == null || workingCamera == null) {
        // Hapus preferensi kamera yang rusak
        await prefs.remove('selected_camera');
        throw Exception(
          'Semua kamera gagal diinisialisasi. Error terakhir: $lastError',
        );
      }

      if (!mounted) {
        await workingController.dispose();
        return;
      }

      _cameraController = workingController;

      setState(() {
        selectedCameraName = workingCamera!.name;
        isCameraReady = true;
        cameraError = null;
      });

      // Simpan hanya kamera yang terbukti berhasil
      await prefs.setString('selected_camera', workingCamera.name);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        cameraError = e.toString();
        isCameraReady = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();

    selectedStaffId = widget.staffs.any((s) => s.id == widget.initialStaffId)
        ? widget.initialStaffId
        : widget.staffs.isNotEmpty
        ? widget.staffs.first.id
        : null;

    _initializeCamera();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    if (isOpeningCamera || !isCameraReady) return;

    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    setState(() => isOpeningCamera = true);

    try {
      final image = await controller.takePicture();

      if (!mounted) return;

      setState(() {
        capturedImage = image;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    } finally {
      if (mounted) {
        setState(() => isOpeningCamera = false);
      }
    }
  }

  void _retakePhoto() {
    setState(() {
      capturedImage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'Kembali',
                ),
                const SizedBox(width: 8),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Take Photo',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111318),
                      ),
                    ),
                    Text(
                      'Ambil foto untuk absensi staff',
                      style: TextStyle(fontSize: 13, color: Color(0xFF858B98)),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Main Content
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Camera Panel
                  Expanded(flex: 3, child: _buildCameraPanel()),

                  const SizedBox(width: 20),

                  // Staff Panel
                  Expanded(flex: 2, child: _buildStaffPanel()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPanel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Camera Preview',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111318),
            ),
          ),

          const SizedBox(height: 16),

          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: capturedImage != null
                  ? Image.file(File(capturedImage!.path), fit: BoxFit.contain)
                  : isCameraReady
                  ? CameraPreview(_cameraController!)
                  : Center(
                      child: cameraError != null
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  size: 48,
                                  color: Colors.red,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Gagal menginisialisasi kamera',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  cameraError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: _initializeCamera,
                                  child: const Text('Coba Lagi'),
                                ),
                              ],
                            )
                          : const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 12),
                                Text('Menginisialisasi kamera...'),
                              ],
                            ),
                    ),
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: !isCameraReady || isOpeningCamera
                  ? null
                  : capturedImage != null
                  ? _retakePhoto
                  : _takePhoto,
              icon: Icon(
                capturedImage != null ? Icons.refresh : Icons.camera_alt,
              ),
              label: Text(
                isOpeningCamera
                    ? 'Membuka Kamera...'
                    : capturedImage != null
                    ? 'Ambil Ulang Foto'
                    : 'Take Photo',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

          if (capturedImage != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: isSubmitting ? null : _submitAbsen,
                icon: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  isSubmitting ? 'Mengirim Absensi...' : 'Submit Absensi',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStaffPanel() {
    final staff = selectedStaff;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Absensi Staff',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111318),
            ),
          ),

          const SizedBox(height: 4),

          const Text(
            'Pilih staff yang melakukan absensi',
            style: TextStyle(fontSize: 12, color: Color(0xFF858B98)),
          ),

          const SizedBox(height: 24),

          const Text(
            'Pilih Staff',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF4B5563),
            ),
          ),

          const SizedBox(height: 8),

          DropdownButtonFormField<String>(
            initialValue: selectedStaffId,
            isExpanded: true,
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: Colors.black.withValues(alpha: 0.08),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: Colors.black.withValues(alpha: 0.08),
                ),
              ),
            ),
            hint: const Text('Pilih staff'),
            items: widget.staffs.map((s) {
              return DropdownMenuItem<String>(
                value: s.id,
                child: Text(s.name, overflow: TextOverflow.ellipsis),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                selectedStaffId = value;
              });
            },
          ),

          const SizedBox(height: 24),

          const Divider(),

          const SizedBox(height: 16),

          const Text(
            'Informasi Staff',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111318),
            ),
          ),

          const SizedBox(height: 16),

          if (staff != null) ...[
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primaryColor.withValues(alpha: 0.1),
              child: Text(
                staff.name.isNotEmpty ? staff.name[0].toUpperCase() : '?',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryColor,
                ),
              ),
            ),

            const SizedBox(height: 12),

            Text(
              staff.name,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111318),
              ),
            ),

            const SizedBox(height: 4),

            Text(
              staff.email,
              style: const TextStyle(fontSize: 12, color: Color(0xFF858B98)),
            ),

            const SizedBox(height: 16),

            _infoItem('Cabang', staff.branchName ?? '-'),
            const SizedBox(height: 12),
            _infoItem('Telepon', staff.phoneNumber),
          ] else
            const Text(
              'Belum ada staff yang dipilih',
              style: TextStyle(fontSize: 12, color: Color(0xFF858B98)),
            ),

          const Spacer(),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: Color(0xFFEA580C), size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pastikan staff yang dipilih sesuai dengan orang yang melakukan absensi.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF9A3412)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF858B98)),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF111318),
          ),
        ),
      ],
    );
  }
}
