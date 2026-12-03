import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../services/presensi_service.dart';
import '../theme/app_theme.dart';

/// LiveCameraScreen — Layar kamera langsung untuk mengambil foto selfie presensi.
///
/// Mengembalikan [UploadFile] via `Navigator.pop` saat foto berhasil diambil.
class LiveCameraScreen extends StatefulWidget {
  const LiveCameraScreen({super.key});

  @override
  State<LiveCameraScreen> createState() => _LiveCameraScreenState();
}

class _LiveCameraScreenState extends State<LiveCameraScreen>
    with WidgetsBindingObserver {
  static const int _maxUploadBytes = 5 * 1024 * 1024; // 5MB

  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  CameraController? _controller;
  bool _initializing = true;
  bool _capturing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCameras();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _startCamera(_cameras[_cameraIndex]);
    }
  }

  Future<void> _initCameras() async {
    setState(() {
      _initializing = true;
      _errorMessage = null;
    });
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        throw Exception('Kamera tidak ditemukan di perangkat ini.');
      }
      // Utamakan kamera depan untuk selfie presensi
      final frontIdx = _cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _cameraIndex = frontIdx != -1 ? frontIdx : 0;
      await _startCamera(_cameras[_cameraIndex]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _formatCameraError(e);
        _initializing = false;
      });
    }
  }

  Future<void> _startCamera(CameraDescription camera) async {
    final prev = _controller;
    final next = CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    _controller = next;
    await prev?.dispose();

    try {
      await next.initialize();
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _formatCameraError(e);
        _initializing = false;
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _initializing || _capturing) return;
    setState(() => _initializing = true);
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _startCamera(_cameras[_cameraIndex]);
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _capturing) {
      return;
    }

    setState(() => _capturing = true);
    try {
      final XFile file = await controller.takePicture();
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.length > _maxUploadBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ukuran foto maksimal 5MB.', style: AppText.bodySm.copyWith(color: Colors.white)),
            backgroundColor: AppColors.error,
          ),
        );
        setState(() => _capturing = false);
        return;
      }

      final name = file.name.toLowerCase().endsWith('.png')
          ? file.name
          : 'selfie_${DateTime.now().millisecondsSinceEpoch}.jpg';

      if (!mounted) return;
      Navigator.of(context).pop(UploadFile(bytes, name));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: ${_formatCameraError(e)}',
              style: AppText.bodySm.copyWith(color: Colors.white)),
          backgroundColor: AppColors.error,
        ),
      );
      setState(() => _capturing = false);
    }
  }

  String _formatCameraError(Object e) {
    if (e is CameraException) {
      if (e.code == 'CameraAccessDenied' ||
          e.code == 'CameraAccessDeniedWithoutPrompt') {
        return 'Izin kamera ditolak. Aktifkan izin kamera di Pengaturan.';
      }
      return e.description ?? e.code;
    }
    return e.toString().replaceFirst('Exception: ', '');
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final isReady = controller != null &&
        controller.value.isInitialized &&
        !_initializing &&
        _errorMessage == null;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ── Preview Kamera ────────────────────────────────────────────────
            if (isReady)
              Center(
                child: AspectRatio(
                  aspectRatio: 1 / controller.value.aspectRatio,
                  child: CameraPreview(controller),
                ),
              )
            else if (_errorMessage != null)
              _buildErrorState()
            else
              const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),

            // ── Panduan bingkai wajah ─────────────────────────────────────────
            if (isReady)
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 240,
                    height: 300,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(140),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.65),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),

            // ── Top Bar ───────────────────────────────────────────────────────
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  _CircleIconButton(
                    icon: LucideIcons.chevronLeft,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Live Camera Presensi',
                      style: AppText.titleMd.copyWith(color: Colors.white),
                    ),
                  ),
                  if (_cameras.length > 1)
                    _CircleIconButton(
                      icon: LucideIcons.refreshCw,
                      onTap: _switchCamera,
                    ),
                ],
              ),
            ),

            // ── Bottom Shutter Bar ────────────────────────────────────────────
            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isReady)
                    Container(
                      margin: const EdgeInsets.only(bottom: 20),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        'Posisikan wajah di dalam bingkai',
                        style: AppText.captionMedium.copyWith(color: Colors.white),
                      ),
                    ),
                  GestureDetector(
                    onTap: isReady && !_capturing ? _capture : null,
                    child: Container(
                      width: 74,
                      height: 74,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3.5),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _capturing ? Colors.white54 : Colors.white,
                        ),
                        child: _capturing
                            ? const Padding(
                                padding: EdgeInsets.all(18),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: AppColors.brand,
                                ),
                              )
                            : const Icon(
                                LucideIcons.camera,
                                color: AppColors.textPrimary,
                                size: 28,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.cameraOff, color: Colors.white70, size: 48),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: AppText.bodyMd.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _initCameras,
              icon: const Icon(LucideIcons.rotateCcw, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: Colors.black54,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
