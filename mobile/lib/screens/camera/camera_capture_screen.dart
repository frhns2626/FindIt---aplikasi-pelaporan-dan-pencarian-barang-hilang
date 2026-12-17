import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/photo_picker.dart';

class CameraCaptureScreen extends StatefulWidget {
  final Future<List<CameraDescription>> Function()? camerasLoader;

  const CameraCaptureScreen({super.key, this.camerasLoader});

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen>
    with WidgetsBindingObserver {
  List<CameraDescription> _cameras = [];
  CameraController? _controller;
  int _selectedCameraIndex = 0;
  int _cameraGeneration = 0;

  bool _isInitializing = true;
  bool _isCapturing = false;
  String? _errorMessage;

  Uint8List? _capturedBytes;
  String? _capturedName;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    _cameraGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _cameraGeneration++;
      _controller?.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed && _capturedBytes == null) {
      _initCamera();
    }
  }

  Future<void> _initCamera({int? cameraIndex}) async {
    final generation = ++_cameraGeneration;
    CameraController? pending;
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    await _controller?.dispose();
    _controller = null;

    try {
      if (_cameras.isEmpty) {
        final loader = widget.camerasLoader ?? availableCameras;
        _cameras = await loader();
      }

      if (!mounted || generation != _cameraGeneration) return;
      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializing = false;
          _errorMessage = 'Tidak ada kamera yang terdeteksi di perangkat ini. Anda tetap bisa memilih foto dari galeri.';
        });
        return;
      }

      final targetIndex =
          (cameraIndex ?? _selectedCameraIndex) % _cameras.length;
      _selectedCameraIndex = targetIndex;

      final controller = pending = CameraController(
        _cameras[targetIndex],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();

      if (!mounted || generation != _cameraGeneration) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _isInitializing = false;
      });
    } on CameraException catch (e) {
      await pending?.dispose();
      if (!mounted || generation != _cameraGeneration) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = _mapCameraError(e);
      });
    } catch (e) {
      await pending?.dispose();
      if (!mounted || generation != _cameraGeneration) return;
      setState(() {
        _isInitializing = false;
        _errorMessage =
            'Gagal membuka kamera ($e). Silakan coba lagi atau pilih foto dari galeri.';
      });
    }
  }

  String _mapCameraError(CameraException e) {
    final code = e.code.toLowerCase();
    if (code.contains('access') || code.contains('permission')) {
      return 'Izin kamera ditolak. Izinkan akses kamera pada browser/perangkat Anda, lalu tekan Coba Lagi.';
    }
    if (code.contains('notfound') || code.contains('no')) {
      return 'Kamera tidak ditemukan pada perangkat ini. Silakan pilih foto dari galeri.';
    }
    return e.description?.isNotEmpty == true
        ? 'Gagal membuka kamera: ${e.description}'
        : 'Gagal membuka kamera (${e.code}).';
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      final name = PhotoPickerHelper.normalizeImageFilename(
        file.name,
        mimeType: file.mimeType,
        fallbackPrefix: 'kamera',
      );
      if (!mounted) return;
      setState(() {
        _capturedBytes = bytes;
        _capturedName = name;
        _isCapturing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCapturing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _fallbackToGallery() async {
    final picked = await PhotoPickerHelper.pickFromGallery(
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.error),
        );
      },
    );
    if (picked != null && mounted) {
      Navigator.pop(context, picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Ambil Foto',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        actions: [
          if (_capturedBytes == null && _cameras.length > 1 && !_isInitializing)
            IconButton(
              icon: const Icon(
                Icons.cameraswitch_outlined,
                color: Colors.white,
              ),
              tooltip: 'Ganti Kamera',
              onPressed: () =>
                  _initCamera(cameraIndex: _selectedCameraIndex + 1),
            ),
        ],
      ),
      body: SafeArea(
        child: _capturedBytes != null
            ? _buildCapturedPreview()
            : _isInitializing
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : _errorMessage != null
            ? _buildErrorView()
            : _buildLiveCameraView(),
      ),
    );
  }

  Widget _buildLiveCameraView() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return _buildErrorView();
    }

    return Column(
      children: [
        Expanded(
          child: Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: CameraPreview(controller),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          color: Colors.black,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton.icon(
                onPressed: _fallbackToGallery,
                icon: const Icon(
                  Icons.photo_library_outlined,
                  color: Colors.white70,
                ),
                label: const Text(
                  'Galeri',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              GestureDetector(
                onTap: _isCapturing ? null : _takePicture,
                child: Container(
                  width: 72,
                  height: 72,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _isCapturing ? Colors.grey : AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: _isCapturing
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 72),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCapturedPreview() {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(_capturedBytes!, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _capturedBytes = null;
                      _capturedName = null;
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  label: const Text(
                    'Ulangi',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white54),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(
                      context,
                      PickedPhoto(
                        bytes: _capturedBytes!,
                        name: _capturedName ?? 'kamera.jpg',
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_rounded, color: Colors.white),
                  label: const Text(
                    'Gunakan Foto',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_off_outlined,
              color: Colors.white70,
              size: 54,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Kamera tidak tersedia.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _initCamera(),
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  label: const Text(
                    'Coba Lagi',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white54),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _fallbackToGallery,
                  icon: const Icon(
                    Icons.photo_library_outlined,
                    color: Colors.white,
                  ),
                  label: const Text(
                    'Pilih dari Galeri',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
