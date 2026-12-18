import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';

enum HealthReportFormat { json, csv, text }

extension HealthReportFormatX on HealthReportFormat {
  String get label => switch (this) {
        HealthReportFormat.json => 'JSON',
        HealthReportFormat.csv => 'CSV',
        HealthReportFormat.text => 'Văn bản',
      };
}

/// Báo cáo sức khỏe N ngày gần nhất (mặc định 7) để sao lưu / gửi tư vấn.
class WeeklyHealthReport extends Equatable {
  const WeeklyHealthReport({
    required this.profile,
    required this.days,
    required this.generatedAt,
  });

  final UserProfile profile;

  /// Tổng hợp từng ngày, từ cũ nhất -> hôm nay.
  final List<DailyHealthSummary> days;
  final DateTime generatedAt;

  int get totalWaterMl => days.fold(0, (sum, d) => sum + d.waterMl);
  int get totalWorkoutMinutes =>
      days.fold(0, (sum, d) => sum + d.workoutMinutes);
  int get totalCaloriesBurned =>
      days.fold(0, (sum, d) => sum + d.caloriesBurned);

  double get avgWaterMl => days.isEmpty ? 0 : totalWaterMl / days.length;
  double get avgSleepHours => days.isEmpty
      ? 0
      : days.fold<double>(0, (sum, d) => sum + d.sleepHours) / days.length;
  double get avgCaloriesIntake => days.isEmpty
      ? 0
      : days.fold<int>(0, (sum, d) => sum + d.caloriesIntake) / days.length;

  int get daysWaterGoalMet =>
      days.where((d) => d.waterMl >= profile.dailyWaterGoalMl).length;
  int get daysSleepGoalMet =>
      days.where((d) => d.sleepHours >= profile.dailySleepGoalHours).length;

  /// Cân nặng ghi nhận gần nhất (DailyHealthSummary.latestWeightKg là bản ghi
  /// mới nhất mọi thời điểm, không theo ngày), nếu chưa có thì dùng hồ sơ.
  double get latestWeightKg {
    for (final d in days.reversed) {
      if (d.latestWeightKg != null) return d.latestWeightKg!;
    }
    return profile.weightKg;
  }

  @override
  List<Object?> get props => [profile, days, generatedAt];
}

/// Chuyển [WeeklyHealthReport] sang JSON / CSV / văn bản dễ đọc.
class HealthReportExporter {
  const HealthReportExporter._();

  static String export(WeeklyHealthReport report, HealthReportFormat format) =>
      switch (format) {
        HealthReportFormat.json => toJson(report),
        HealthReportFormat.csv => toCsv(report),
        HealthReportFormat.text => toText(report),
      };

  static double _round1(double v) => (v * 10).round() / 10;

  static Map<String, Object?> toMap(WeeklyHealthReport r) {
    final p = r.profile;
    return {
      'app': 'HealthMate VKU',
      'report_type': 'weekly_health_summary',
      'generated_at': r.generatedAt.toIso8601String(),
      'period': {
        'from': r.days.isEmpty ? null : AppDateUtils.dayKey(r.days.first.date),
        'to': r.days.isEmpty ? null : AppDateUtils.dayKey(r.days.last.date),
        'days': r.days.length,
      },
      'profile': {
        'full_name': p.fullName,
        'height_cm': _round1(p.heightCm),
        'weight_kg': _round1(r.latestWeightKg),
        'target_weight_kg': _round1(p.targetWeightKg),
        'bmi': _round1(p.copyWith(weightKg: r.latestWeightKg).bmi),
        'bmi_category': p.copyWith(weightKg: r.latestWeightKg).bmiCategory,
      },
      'goals': {
        'water_ml': p.dailyWaterGoalMl,
        'calories_kcal': p.dailyCalorieGoal,
        'sleep_hours': p.dailySleepGoalHours,
      },
      'summary': {
        'avg_water_ml': r.avgWaterMl.round(),
        'avg_sleep_hours': _round1(r.avgSleepHours),
        'avg_calories_intake_kcal': r.avgCaloriesIntake.round(),
        'total_workout_minutes': r.totalWorkoutMinutes,
        'total_calories_burned_kcal': r.totalCaloriesBurned,
        'days_water_goal_met': r.daysWaterGoalMet,
        'days_sleep_goal_met': r.daysSleepGoalMet,
      },
      'daily': [
        for (final d in r.days)
          {
            'date': AppDateUtils.dayKey(d.date),
            'water_ml': d.waterMl,
            'sleep_hours': _round1(d.sleepHours),
            'calories_intake_kcal': d.caloriesIntake,
            'workout_minutes': d.workoutMinutes,
            'calories_burned_kcal': d.caloriesBurned,
          },
      ],
    };
  }

  static String toJson(WeeklyHealthReport report) =>
      const JsonEncoder.withIndent('  ').convert(toMap(report));

  static const csvHeader =
      'date,water_ml,sleep_hours,calories_intake_kcal,workout_minutes,'
      'calories_burned_kcal';

  static String toCsv(WeeklyHealthReport report) {
    final buffer = StringBuffer()..writeln(csvHeader);
    for (final d in report.days) {
      buffer.writeln(
        [
          AppDateUtils.dayKey(d.date),
          d.waterMl,
          _round1(d.sleepHours),
          d.caloriesIntake,
          d.workoutMinutes,
          d.caloriesBurned,
        ].join(','),
      );
    }
    return buffer.toString().trimRight();
  }

  static String toText(WeeklyHealthReport r) {
    final p = r.profile;
    final n = r.days.length;
    final from = r.days.isEmpty ? '-' : AppDateUtils.shortDayLabel(r.days.first.date);
    final to = r.days.isEmpty ? '-' : AppDateUtils.shortDayLabel(r.days.last.date);
    final bmiProfile = p.copyWith(weightKg: r.latestWeightKg);

    final buffer = StringBuffer()
      ..writeln('BÁO CÁO SỨC KHỎE $n NGÀY — HealthMate VKU')
      ..writeln('Người dùng: ${p.fullName}')
      ..writeln('Giai đoạn: $from → $to')
      ..writeln(
        'Chỉ số: ${p.heightCm.round()} cm · ${r.latestWeightKg.toStringAsFixed(1)} kg · '
        'BMI ${bmiProfile.bmi.toStringAsFixed(1)} (${bmiProfile.bmiCategory})',
      )
      ..writeln()
      ..writeln('TỔNG QUAN')
      ..writeln(
        '• Nước uống TB: ${r.avgWaterMl.round()} ml/ngày '
        '(đạt mục tiêu ${p.dailyWaterGoalMl} ml: ${r.daysWaterGoalMet}/$n ngày)',
      )
      ..writeln(
        '• Giấc ngủ TB: ${r.avgSleepHours.toStringAsFixed(1)} giờ/đêm '
        '(đạt mục tiêu ${p.dailySleepGoalHours.toStringAsFixed(1)}h: ${r.daysSleepGoalMet}/$n ngày)',
      )
      ..writeln(
        '• Năng lượng nạp TB: ${r.avgCaloriesIntake.round()} kcal/ngày '
        '(mục tiêu ${p.dailyCalorieGoal} kcal)',
      )
      ..writeln(
        '• Vận động: ${r.totalWorkoutMinutes} phút · đốt ~${r.totalCaloriesBurned} kcal',
      )
      ..writeln()
      ..writeln('CHI TIẾT TỪNG NGÀY');
    for (final d in r.days) {
      buffer.writeln(
        '${AppDateUtils.shortDayLabel(d.date)}: '
        '${d.waterMl} ml nước · ${d.sleepHours.toStringAsFixed(1)}h ngủ · '
        '${d.caloriesIntake} kcal · ${d.workoutMinutes} phút tập',
      );
    }
    return buffer.toString().trimRight();
  }
}
