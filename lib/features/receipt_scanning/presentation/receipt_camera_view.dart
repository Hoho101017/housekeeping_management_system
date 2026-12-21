import 'dart:io';

import 'package:housekeeping_management_system/core/themes/app_theme.dart';

import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// In-app camera: live preview + gallery (left), shutter (centre), flash (right).
/// Calls [onCaptured] with the photo file (from the camera or the gallery).
class ReceiptCameraView extends StatefulWidget {
  const ReceiptCameraView({super.key, required this.onCaptured});

  final ValueChanged<File> onCaptured;

  @override
  State<ReceiptCameraView> createState() => _ReceiptCameraViewState();
}

class _ReceiptCameraViewState extends State<ReceiptCameraView>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _initializing = false;
  bool _torch = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_initializing) return;
    if (state == AppLifecycleState.inactive && _controller != null) {
      final c = _controller;
      _controller = null;
      c?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _init();
    }
  }

  Future<void> _init() async {
    if (_initializing) return;
    _initializing = true;
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        if (mounted) setState(() => _error = 'No camera found on this device.');
        return;
      }
      final cam = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final c = CameraController(
        cam,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await c.initialize();
      try {
        await c.setFlashMode(FlashMode.off);
      } catch (_) {}
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _error = null;
        _torch = false;
      });
    } on CameraException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.code.toLowerCase().contains('denied')
              ? 'Camera permission was denied. Allow it in Settings, or use the gallery button.'
              : 'Camera error: ${e.description ?? e.code}';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not start the camera.');
    } finally {
      _initializing = false;
    }
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null ||
        !c.value.isInitialized ||
        c.value.isTakingPicture ||
        _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final x = await c.takePicture();
      widget.onCaptured(File(x.path));
    } catch (_) {
      _snack('Could not take the photo. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    try {
      await c.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      setState(() => _torch = !_torch);
    } catch (_) {
      _snack('Flash is not available on this device.');
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        imageQuality: 85,
      );
      if (x != null) widget.onCaptured(File(x.path));
    } catch (_) {
      _snack('Could not open the gallery.');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;

    Widget preview;
    if (_error != null) {
      preview = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                color: Colors.white70,
                size: 40,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _init,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    } else if (c == null || !c.value.isInitialized) {
      preview = const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    } else {
      final size = c.value.previewSize!;
      preview = SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            // previewSize is landscape; the screen is portrait -> swap.
            width: size.height,
            height: size.width,
            child: CameraPreview(c),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        color: const Color(0xFF2E3B2A),
        child: Stack(
          children: [
            Positioned.fill(child: preview),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black54, Colors.transparent],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Choose from gallery',
                      onPressed: _busy ? null : _pickFromGallery,
                      icon: const Icon(
                        Icons.photo_library_outlined,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    GestureDetector(
                      onTap: _capture,
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                            color: const Color(0xFFFBC02D),
                            width: 4,
                          ),
                        ),
                        child: _busy
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                ),
                              )
                            : const Icon(
                                Icons.photo_camera,
                                color: AppColors.primaryIndigo,
                                size: 30,
                              ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Flash',
                      onPressed: _toggleTorch,
                      icon: Icon(
                        _torch ? Icons.flash_on : Icons.flash_off,
                        color: _torch ? const Color(0xFFFBC02D) : Colors.white,
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
