import 'package:healthmate_vku/features/nutrition/data/datasources/platform_mlkit.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/nutrition_label_parser.dart';
import 'package:image_picker/image_picker.dart';

class BarcodeScanOutcome {
  const BarcodeScanOutcome({
    this.cancelled = false,
    this.barcode,
    this.imagePath,
    this.fileName,
    this.imageBytes,
  });

  final bool cancelled;
  final String? barcode;
  final String? imagePath;
  final String? fileName;
  final List<int>? imageBytes;
}

class LabelScanOutcome {
  const LabelScanOutcome({
    this.cancelled = false,
    this.facts,
    this.imagePath,
    this.fileName,
    this.imageBytes,
  });

  final bool cancelled;
  final NutritionFacts? facts;
  final String? imagePath;
  final String? fileName;
  final List<int>? imageBytes;
}

/// Cross-platform scanner powered by Google ML Kit on Android/iOS and
/// webcam/gallery + Cloud Vision fallback on Windows/Desktop/Web.
class MlKitFoodScannerService {
  MlKitFoodScannerService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Validates standard EAN-13 / EAN-8 / UPC-A check digits so OCR fallback
  /// only accepts real printed product barcodes below the bars.
  static bool isValidGtinChecksum(String digits) {
    if (digits.length != 8 && digits.length != 12 && digits.length != 13) {
      return false;
    }
    int sum = 0;
    final len = digits.length;
    for (int i = 0; i < len - 1; i++) {
      final d = digits.codeUnitAt(i) - 48;
      if (d < 0 || d > 9) return false;
      final weight = ((len - 2 - i) % 2 == 0) ? 3 : 1;
      sum += d * weight;
    }
    final check = (10 - (sum % 10)) % 10;
    return check == (digits.codeUnitAt(len - 1) - 48);
  }

  /// Extracts a valid EAN-13 / UPC-A / EAN-8 code printed under blurry bars.
  static String? extractBarcodeFromOcrText(String rawText) {
    final compactLines = rawText.split(RegExp(r'[\r\n]+'));
    for (final line in compactLines) {
      final trimmed = line.trim();
      // Barcode digit captions contain only digits and spacing/separators (e.g. "8 935217 400058").
      if (RegExp(r'^[\d\s\-]+$').hasMatch(trimmed)) {
        final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
        for (final len in const [13, 12, 8]) {
          if (digitsOnly.length == len && isValidGtinChecksum(digitsOnly)) {
            return digitsOnly;
          }
        }
      }
      for (final match in RegExp(r'\b\d{12,13}\b').allMatches(trimmed)) {
        final candidate = match.group(0)!;
        if (isValidGtinChecksum(candidate)) {
          return candidate;
        }
      }
    }
    return null;
  }

  Future<BarcodeScanOutcome> scanBarcodeOutcome({
    ImageSource source = ImageSource.camera,
  }) async {
    // Keep full image clarity (no JPEG recompression) so thin barcode bars stay sharp.
    final file = await _picker.pickImage(source: source);
    if (file == null) return const BarcodeScanOutcome(cancelled: true);

    if (isMobileMlKitSupported) {
      final directCode = await scanBarcodeAtPath(file.path);
      if (directCode != null && directCode.isNotEmpty) {
        return BarcodeScanOutcome(
          barcode: directCode,
          imagePath: file.path,
          fileName: file.name,
        );
      }

      // Fallback on mobile: read the GTIN digits printed right below the bars via OCR.
      try {
        final ocrText = await recognizeTextAtPath(file.path);
        if (ocrText != null && ocrText.isNotEmpty) {
          final fromDigits = extractBarcodeFromOcrText(ocrText);
          if (fromDigits != null) {
            return BarcodeScanOutcome(
              barcode: fromDigits,
              imagePath: file.path,
              fileName: file.name,
            );
          }
        }
      } catch (_) {}
    }

    // Return picked/webcam image bytes so caller can fall back to Cloud AI barcode reader.
    final bytes = await file.readAsBytes();
    return BarcodeScanOutcome(
      imagePath: file.path,
      fileName: file.name,
      imageBytes: bytes,
    );
  }

  Future<String?> scanBarcodeFromImage({
    ImageSource source = ImageSource.camera,
  }) async {
    final outcome = await scanBarcodeOutcome(source: source);
    return outcome.barcode;
  }

  Future<LabelScanOutcome> scanNutritionLabelOutcome({
    ImageSource source = ImageSource.camera,
  }) async {
    final file = await _picker.pickImage(source: source, maxWidth: 1600);
    if (file == null) return const LabelScanOutcome(cancelled: true);

    if (isMobileMlKitSupported) {
      final text = await recognizeTextAtPath(file.path);
      final parsed = (text != null && text.trim().isNotEmpty)
          ? NutritionLabelParser.parse(text)
          : null;
      if (parsed != null) {
        return LabelScanOutcome(
          facts: parsed,
          imagePath: file.path,
          fileName: file.name,
        );
      }
    }

    // On Desktop/Web (or when on-device OCR couldn't parse a complex label),
    // return picked/webcam image bytes so caller can use Cloud AI Vision label reader.
    final bytes = await file.readAsBytes();
    return LabelScanOutcome(
      imagePath: file.path,
      fileName: file.name,
      imageBytes: bytes,
    );
  }

  Future<NutritionFacts?> scanNutritionLabel({
    ImageSource source = ImageSource.camera,
  }) async {
    final outcome = await scanNutritionLabelOutcome(source: source);
    return outcome.facts;
  }
}
