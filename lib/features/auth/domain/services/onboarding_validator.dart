/// Quy tắc kiểm tra dữ liệu 3 bước Onboarding.
///
/// Mỗi hàm trả về `null` nếu hợp lệ, ngược lại trả về thông báo lỗi tiếng Việt.
class OnboardingValidator {
  const OnboardingValidator._();

  static const double minHeightCm = 130;
  static const double maxHeightCm = 210;
  static const double minWeightKg = 35;
  static const double maxWeightKg = 140;

  /// Không khuyến khích đặt mục tiêu rơi vào vùng thiếu cân (BMI < 18.5).
  static const double minTargetBmi = 18.5;

  static String? validateName(String name) {
    final trimmed = name.trim();
    if (trimmed.length < 2) return 'Tên hiển thị cần tối thiểu 2 ký tự';
    if (trimmed.length > 40) return 'Tên hiển thị tối đa 40 ký tự';
    return null;
  }

  static String? validateHeight(double heightCm) {
    if (heightCm.isNaN || heightCm < minHeightCm || heightCm > maxHeightCm) {
      return 'Chiều cao cần trong khoảng '
          '${minHeightCm.round()}–${maxHeightCm.round()} cm';
    }
    return null;
  }

  static String? validateWeight(double weightKg) {
    if (weightKg.isNaN || weightKg < minWeightKg || weightKg > maxWeightKg) {
      return 'Cân nặng cần trong khoảng '
          '${minWeightKg.round()}–${maxWeightKg.round()} kg';
    }
    return null;
  }

  static double bmiOf({required double weightKg, required double heightCm}) {
    final m = heightCm / 100.0;
    return m <= 0 ? 0 : weightKg / (m * m);
  }

  /// Cân nặng mục tiêu tối thiểu (làm tròn lên 0.1 kg) để BMI >= 18.5.
  static double minHealthyTargetKg(double heightCm) {
    final m = heightCm / 100.0;
    return (minTargetBmi * m * m * 10).ceil() / 10;
  }

  static String? validateTargetWeight({
    required double targetWeightKg,
    required double heightCm,
  }) {
    final rangeError = validateWeight(targetWeightKg);
    if (rangeError != null) return 'Mục tiêu: ${rangeError.toLowerCase()}';
    final bmi = bmiOf(weightKg: targetWeightKg, heightCm: heightCm);
    if (bmi < minTargetBmi) {
      final minKg = minHealthyTargetKg(heightCm);
      return 'Mục tiêu quá thấp (BMI ${bmi.toStringAsFixed(1)} < 18.5). '
          'Hãy chọn từ ${minKg.toStringAsFixed(1)} kg trở lên.';
    }
    return null;
  }

  /// Lỗi đầu tiên của bước chỉ số cơ thể (bước 2), hoặc `null`.
  static String? validateBodyStep({
    required double heightCm,
    required double weightKg,
    required double targetWeightKg,
  }) {
    return validateHeight(heightCm) ??
        validateWeight(weightKg) ??
        validateTargetWeight(
          targetWeightKg: targetWeightKg,
          heightCm: heightCm,
        );
  }
}
