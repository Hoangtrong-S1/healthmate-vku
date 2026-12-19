import 'dart:async';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/camera/windows_camera_delegate_io.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';

class _FakeWindowsCameraPlatform extends CameraPlatform {
  _FakeWindowsCameraPlatform({this.cameras = const []});

  final List<CameraDescription> cameras;
  final _events = StreamController<CameraEvent>.broadcast();
  bool disposed = false;

  @override
  Future<List<CameraDescription>> availableCameras() async => cameras;

  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings? mediaSettings,
  ) async =>
      42;

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {
    _events.add(
      CameraInitializedEvent(
        cameraId,
        1280,
        720,
        ExposureMode.auto,
        false,
        FocusMode.auto,
        false,
      ),
    );
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      _events.stream
          .where((e) => e is CameraInitializedEvent && e.cameraId == cameraId)
          .cast<CameraInitializedEvent>();

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => _events.stream
      .where((e) => e is CameraErrorEvent && e.cameraId == cameraId)
      .cast<CameraErrorEvent>();

  @override
  Widget buildPreview(int cameraId) => Texture(textureId: cameraId);

  @override
  Future<XFile> takePicture(int cameraId) async => XFile('captured_meal.jpg');

  @override
  Future<void> dispose(int cameraId) async {
    disposed = true;
  }
}

void main() {
  testWidgets(
    'WindowsWebcamDialog lays out Texture cleanly on narrow 380x700 window & captures photo',
    (tester) async {
      final fake = _FakeWindowsCameraPlatform(
        cameras: const [
          CameraDescription(
            name: 'Integrated Webcam',
            lensDirection: CameraLensDirection.front,
            sensorOrientation: 0,
          ),
        ],
      );
      CameraPlatform.instance = fake;

      tester.view.physicalSize = const Size(380, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      XFile? captured;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    captured = await Navigator.of(ctx).push<XFile?>(
                      DialogRoute<XFile?>(
                        context: ctx,
                        barrierDismissible: false,
                        builder: (_) => const WindowsWebcamDialog(),
                      ),
                    );
                  },
                  child: const Text('Mở cam'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mở cam'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.byType(Texture), findsOneWidget);
      final textureSize = tester.getSize(find.byType(Texture));
      expect(textureSize.width, greaterThan(200));
      expect(textureSize.height, greaterThan(150));

      await tester.tap(find.text('Chụp ảnh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(
        captured?.path,
        'captured_meal.jpg',
        reason:
            'disposed=${fake.disposed}, hasCapturing=${find.text("Đang chụp...").evaluate().length}, hasBtn=${find.text("Chụp ảnh").evaluate().length}',
      );
      expect(fake.disposed, isTrue);
    },
  );

  testWidgets(
    'WindowsWebcamDialog shows graceful error & retry button when no webcam exists',
    (tester) async {
      CameraPlatform.instance = _FakeWindowsCameraPlatform(cameras: const []);

      tester.view.physicalSize = const Size(380, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: WindowsWebcamDialog()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Không tìm thấy webcam'), findsOneWidget);
      expect(find.text('Thử mở lại Camera'), findsOneWidget);
    },
  );
}
