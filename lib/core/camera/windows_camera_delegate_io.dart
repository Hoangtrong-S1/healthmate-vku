import 'dart:async';
import 'dart:io';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/router/app_router.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// Registers a real webcam [ImagePickerCameraDelegate] on Windows Desktop so
/// `ImagePicker().pickImage(source: ImageSource.camera)` opens a live webcam
/// preview with a shutter button instead of throwing `requires a cameraDelegate`.
void registerWindowsCameraDelegate() {
  if (!Platform.isWindows) return;
  final platform = ImagePickerPlatform.instance;
  if (platform is CameraDelegatingImagePickerPlatform) {
    platform.cameraDelegate = _WindowsWebcamCameraDelegate();
  }
}

class _WindowsWebcamCameraDelegate extends ImagePickerCameraDelegate {
  bool _busy = false;

  @override
  Future<XFile?> takePhoto({
    ImagePickerCameraDelegateOptions options =
        const ImagePickerCameraDelegateOptions(),
  }) async {
    if (_busy) return null;
    _busy = true;
    try {
      final nav = rootNavigatorKey.currentState;
      final overlayCtx = nav?.overlay?.context;
      if (nav == null || overlayCtx == null) {
        return null;
      }

      // Let any closing modal bottom sheet finish its current frame cleanly.
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (!overlayCtx.mounted) return null;

      return await nav.push<XFile?>(
        DialogRoute<XFile?>(
          context: overlayCtx,
          barrierDismissible: false,
          builder: (_) => const _WindowsWebcamDialog(),
        ),
      );
    } finally {
      _busy = false;
    }
  }

  @override
  Future<XFile?> takeVideo({
    ImagePickerCameraDelegateOptions options =
        const ImagePickerCameraDelegateOptions(),
  }) async {
    throw UnimplementedError('Quay video chưa được hỗ trợ trên Windows.');
  }
}

class _WindowsWebcamDialog extends StatefulWidget {
  const _WindowsWebcamDialog();

  @override
  State<_WindowsWebcamDialog> createState() => _WindowsWebcamDialogState();
}

class _WindowsWebcamDialogState extends State<_WindowsWebcamDialog> {
  List<CameraDescription> _cameras = const [];
  int _selectedIdx = 0;
  int _cameraId = -1;
  bool _initializing = true;
  bool _capturing = false;
  Size _previewSize = const Size(16, 9);
  String? _error;
  StreamSubscription<CameraInitializedEvent>? _initSub;
  StreamSubscription<CameraErrorEvent>? _errSub;

  @override
  void initState() {
    super.initState();
    unawaited(_bootCameras());
  }

  Future<void> _bootCameras() async {
    try {
      final cams = await CameraPlatform.instance
          .availableCameras()
          .timeout(const Duration(seconds: 6));
      if (!mounted) return;
      if (cams.isEmpty) {
        setState(() {
          _initializing = false;
          _error =
              'Không tìm thấy webcam trên máy tính. Hãy kiểm tra kết nối camera hoặc dùng "Chọn ảnh từ thư viện".';
        });
        return;
      }
      _cameras = cams;
      await _openCamera(0);
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error =
            'Camera phản hồi quá lâu. Kiểm tra quyền Camera trong Windows Settings (Privacy & security -> Camera) hoặc tắt ứng dụng khác đang dùng webcam.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Không thể mở camera Windows: $e';
      });
    }
  }

  Future<void> _disposeCurrentCamera() async {
    await _initSub?.cancel();
    _initSub = null;
    await _errSub?.cancel();
    _errSub = null;
    if (_cameraId >= 0) {
      final id = _cameraId;
      _cameraId = -1;
      try {
        await CameraPlatform.instance
            .dispose(id)
            .timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
  }

  Future<void> _openCamera(int index) async {
    setState(() {
      _initializing = true;
      _error = null;
    });
    await _disposeCurrentCamera();
    try {
      final cam = _cameras[index];
      final id = await CameraPlatform.instance
          .createCameraWithSettings(
            cam,
            const MediaSettings(
              resolutionPreset: ResolutionPreset.medium,
              enableAudio: false,
            ),
          )
          .timeout(const Duration(seconds: 6));
      if (!mounted) {
        await CameraPlatform.instance.dispose(id);
        return;
      }
      _cameraId = id;
      _selectedIdx = index;

      final initCompleter = Completer<void>();
      _initSub = CameraPlatform.instance.onCameraInitialized(id).listen((ev) {
        if (!initCompleter.isCompleted) initCompleter.complete();
        if (mounted) {
          setState(() {
            if (ev.previewWidth > 0 && ev.previewHeight > 0) {
              _previewSize = Size(ev.previewWidth, ev.previewHeight);
            }
            _initializing = false;
          });
        }
      });
      _errSub = CameraPlatform.instance.onCameraError(id).listen((ev) {
        if (!initCompleter.isCompleted) initCompleter.complete();
        if (mounted) {
          setState(() {
            _error = 'Lỗi camera: ${ev.description}';
            _initializing = false;
          });
        }
      });

      await CameraPlatform.instance
          .initializeCamera(id)
          .timeout(const Duration(seconds: 8));
      await initCompleter.future.timeout(
        const Duration(seconds: 4),
        onTimeout: () {},
      );
      if (mounted && _initializing) {
        setState(() => _initializing = false);
      }
    } on TimeoutException {
      await _disposeCurrentCamera();
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error =
            'Khởi tạo webcam quá thời gian. Hãy kiểm tra quyền truy cập Camera của Windows (Settings -> Privacy & security -> Camera -> Let desktop apps access your camera).';
      });
    } catch (e) {
      await _disposeCurrentCamera();
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _error = 'Không khởi tạo được camera: $e';
      });
    }
  }

  Future<void> _capture() async {
    if (_capturing || _initializing || _cameraId < 0) return;
    setState(() => _capturing = true);
    try {
      final file = await CameraPlatform.instance
          .takePicture(_cameraId)
          .timeout(const Duration(seconds: 8));
      await _disposeCurrentCamera();
      if (mounted) {
        Navigator.of(context).pop(file);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'Chụp ảnh thất bại: $e';
      });
    }
  }

  @override
  void dispose() {
    unawaited(_disposeCurrentCamera());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _previewSize.height > 0
        ? _previewSize.width / _previewSize.height
        : 16 / 9;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Chụp ảnh trực tiếp (Camera)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_cameras.length > 1)
                    IconButton(
                      tooltip: 'Đổi camera',
                      onPressed: _initializing || _capturing
                          ? null
                          : () =>
                              _openCamera((_selectedIdx + 1) % _cameras.length),
                      icon: const Icon(Icons.cameraswitch_rounded),
                    ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () async {
                      await _disposeCurrentCamera();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  color: Colors.black,
                  constraints: const BoxConstraints(maxHeight: 400),
                  width: double.infinity,
                  child: _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.videocam_off_rounded,
                                color: Colors.white70,
                                size: 42,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _bootCameras,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Thử mở lại Camera'),
                              ),
                            ],
                          ),
                        )
                      : _initializing || _cameraId < 0
                          ? const SizedBox(
                              height: 260,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(),
                                    SizedBox(height: 12),
                                    Text(
                                      'Đang mở webcam...',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : AspectRatio(
                              aspectRatio: ratio.clamp(0.75, 2.0),
                              child: CameraPlatform.instance.buildPreview(
                                _cameraId,
                              ),
                            ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () async {
                      await _disposeCurrentCamera();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text('Hủy'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: (_error != null || _initializing || _capturing)
                        ? null
                        : _capture,
                    icon: _capturing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.camera_rounded),
                    label: Text(_capturing ? 'Đang chụp...' : 'Chụp ảnh'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
