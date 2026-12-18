import 'dart:io';

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

bool get isMobileMlKitSupported => Platform.isAndroid || Platform.isIOS;

Future<List<int>> readLocalFileBytes(String imagePath) async {
  final file = File(imagePath);
  return file.existsSync() ? file.readAsBytes() : const <int>[];
}

Future<String?> scanBarcodeAtPath(String filePath) async {
  final inputImage = InputImage.fromFilePath(filePath);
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

Future<String?> recognizeTextAtPath(String filePath) async {
  final inputImage = InputImage.fromFilePath(filePath);
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final recognized = await recognizer.processImage(inputImage);
    return recognized.text;
  } finally {
    await recognizer.close();
  }
}
