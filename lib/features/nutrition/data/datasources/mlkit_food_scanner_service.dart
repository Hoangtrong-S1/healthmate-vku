import 'package:healthmate_vku/features/nutrition/data/datasources/platform_mlkit.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/nutrition_label_parser.dart';
import 'package:image_picker/image_picker.dart';

/// On-device AI scanner powered by Google ML Kit (Barcode Scanning & Text OCR).
class MlKitFoodScannerService {
  MlKitFoodScannerService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<String?> scanBarcodeFromImage({
    ImageSource source = ImageSource.camera,
  }) async {
    if (!isMobileMlKitSupported) {
      throw UnsupportedError(
        'Quét mã vạch ML Kit chạy trên Android/iOS. Trên Web/Windows hãy dùng "Kho món Việt", "AI Vision" hoặc "Thêm tay".',
      );
    }
    final file = await _picker.pickImage(source: source, imageQuality: 85);
    if (file == null) return null;

    return scanBarcodeAtPath(file.path);
  }

  Future<NutritionFacts?> scanNutritionLabel({
    ImageSource source = ImageSource.camera,
  }) async {
    if (!isMobileMlKitSupported) {
      throw UnsupportedError(
        'Quét nhãn OCR ML Kit chạy trên Android/iOS. Trên Web/Windows hãy dùng "Kho món Việt", "AI Vision" hoặc "Thêm tay".',
      );
    }
    final file = await _picker.pickImage(source: source, imageQuality: 90);
    if (file == null) return null;

    final text = await recognizeTextAtPath(file.path);
    if (text == null || text.trim().isEmpty) return null;
    return NutritionLabelParser.parse(text);
  }
}
