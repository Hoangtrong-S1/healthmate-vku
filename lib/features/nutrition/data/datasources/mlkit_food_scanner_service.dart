import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/nutrition_label_parser.dart';
import 'package:image_picker/image_picker.dart';

/// On-device AI scanner powered by Google ML Kit (Barcode Scanning & Text OCR).
class MlKitFoodScannerService {
  MlKitFoodScannerService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  bool get _isMobileSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<String?> scanBarcodeFromImage({
    ImageSource source = ImageSource.camera,
  }) async {
    if (!_isMobileSupported) {
      throw UnsupportedError(
        'Quét mã vạch ML Kit chạy trên Android/iOS. Trên Windows hãy dùng "Thêm tay" hoặc chạy trên Android Emulator.',
      );
    }
    final file = await _picker.pickImage(source: source, imageQuality: 85);
    if (file == null) return null;

    final inputImage = InputImage.fromFilePath(file.path);
    final scanner = BarcodeScanner();
    try {
      final barcodes = await scanner.processImage(inputImage);
      for (final barcode in barcodes) {
        final raw = barcode.rawValue?.trim();
        if (raw != null && raw.isNotEmpty) return raw;
      }
      return null;
    } finally {
      await scanner.close();
    }
  }

  Future<NutritionFacts?> scanNutritionLabel({
    ImageSource source = ImageSource.camera,
  }) async {
    if (!_isMobileSupported) {
      throw UnsupportedError(
        'Quét nhãn OCR ML Kit chạy trên Android/iOS. Trên Windows hãy dùng "Thêm tay" hoặc chạy trên Android Emulator.',
      );
    }
    final file = await _picker.pickImage(source: source, imageQuality: 90);
    if (file == null) return null;

    final inputImage = InputImage.fromFilePath(file.path);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(inputImage);
      return NutritionLabelParser.parse(recognized.text);
    } finally {
      await recognizer.close();
    }
  }
}
