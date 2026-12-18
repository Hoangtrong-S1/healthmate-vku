import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/services/onboarding_validator.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late final TextEditingController _nameCtrl;
  late double _heightCm;
  late double _weightKg;
  late double _targetWeightKg;
  late double _sleepGoalHours;
  int _step = 0;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.profile.fullName);
    // Clamp về đúng phạm vi Slider để tránh lỗi khi hồ sơ cũ có giá trị lạ.
    _heightCm = _clamp(
      widget.profile.heightCm,
      OnboardingValidator.minHeightCm,
      OnboardingValidator.maxHeightCm,
    );
    _weightKg = _clamp(
      widget.profile.weightKg,
      OnboardingValidator.minWeightKg,
      OnboardingValidator.maxWeightKg,
    );
    _targetWeightKg = _clamp(
      widget.profile.targetWeightKg,
      OnboardingValidator.minWeightKg,
      OnboardingValidator.maxWeightKg,
    );
    _sleepGoalHours = _clamp(widget.profile.dailySleepGoalHours, 5.0, 10.0);
  }

  static double _clamp(double value, double min, double max) =>
      value.isNaN ? min : value.clamp(min, max).toDouble();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  int get _suggestedWater => UserProfile.recommendedWaterMl(_weightKg);

  int get _suggestedCalories =>
      UserProfile.recommendedCalories(_weightKg, _targetWeightKg);

  double get _bmi =>
      OnboardingValidator.bmiOf(weightKg: _weightKg, heightCm: _heightCm);

  String? get _bodyError => OnboardingValidator.validateBodyStep(
        heightCm: _heightCm,
        weightKg: _weightKg,
        targetWeightKg: _targetWeightKg,
      );

  void _next() {
    if (_step == 0) {
      final error = OnboardingValidator.validateName(_nameCtrl.text);
      setState(() => _nameError = error);
      if (error != null) return;
    } else if (_step == 1) {
      if (_bodyError != null) {
        setState(() {}); // Hiển thị lại thông báo lỗi.
        return;
      }
    }
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _complete();
    }
  }

  /// [skip] = true khi bấm "Bỏ qua": tự chỉnh mục tiêu về mức an toàn.
  void _complete({bool skip = false}) {
    final name = _nameCtrl.text.trim();
    var target = _targetWeightKg;
    if (skip &&
        OnboardingValidator.validateTargetWeight(
              targetWeightKg: target,
              heightCm: _heightCm,
            ) !=
            null) {
      target = OnboardingValidator.minHealthyTargetKg(_heightCm)
          .clamp(OnboardingValidator.minWeightKg, OnboardingValidator.maxWeightKg)
          .toDouble();
    }
    final updated = widget.profile.copyWith(
      fullName: OnboardingValidator.validateName(name) == null
          ? name
          : widget.profile.fullName,
      heightCm: _heightCm,
      weightKg: _weightKg,
      targetWeightKg: target,
      dailyWaterGoalMl: _suggestedWater,
      dailyCalorieGoal: UserProfile.recommendedCalories(_weightKg, target),
      dailySleepGoalHours: _sleepGoalHours,
      onboardingCompleted: true,
      updatedAt: DateTime.now(),
    );
    context.read<AuthCubit>().saveProfile(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thiết lập hồ sơ'),
        actions: [
          TextButton(
            onPressed: () => _complete(skip: true),
            child: const Text('Bỏ qua'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: (_step + 1) / 3,
                borderRadius: BorderRadius.circular(8),
                minHeight: 8,
              ),
              const SizedBox(height: 8),
              Text(
                'Bước ${_step + 1} / 3',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: SingleChildScrollView(
                  child: switch (_step) {
                    0 => _buildStepBasic(theme),
                    1 => _buildStepBody(theme),
                    _ => _buildStepSummary(theme),
                  },
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _step--),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('Quay lại'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      key: const ValueKey('onboarding-next-button'),
                      onPressed: _next,
                      child: Text(_step < 2 ? 'Tiếp tục' : 'Bắt đầu ngay'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepBasic(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Chào bạn! Tên bạn là gì?',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'HealthMate sẽ cá nhân hóa mục tiêu nước uống, giấc ngủ và calo theo chỉ số của bạn.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          key: const ValueKey('onboarding-name-field'),
          controller: _nameCtrl,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
          decoration: InputDecoration(
            labelText: 'Tên hiển thị',
            prefixIcon: const Icon(Icons.badge_outlined),
            errorText: _nameError,
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mục tiêu giấc ngủ: ${_sleepGoalHours.toStringAsFixed(1)} giờ / đêm',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Slider(
                  value: _sleepGoalHours,
                  min: 5.0,
                  max: 10.0,
                  divisions: 10,
                  label: '${_sleepGoalHours.toStringAsFixed(1)}h',
                  onChanged: (v) => setState(() => _sleepGoalHours = v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepBody(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Chỉ số cơ thể hiện tại',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _SliderRow(
                  sliderKey: const ValueKey('onboarding-height-slider'),
                  label: 'Chiều cao',
                  valueText: '${_heightCm.round()} cm',
                  value: _heightCm,
                  min: OnboardingValidator.minHeightCm,
                  max: OnboardingValidator.maxHeightCm,
                  onChanged: (v) => setState(() => _heightCm = v),
                ),
                const Divider(),
                _SliderRow(
                  sliderKey: const ValueKey('onboarding-weight-slider'),
                  label: 'Cân nặng hiện tại',
                  valueText: '${_weightKg.toStringAsFixed(1)} kg',
                  value: _weightKg,
                  min: OnboardingValidator.minWeightKg,
                  max: OnboardingValidator.maxWeightKg,
                  onChanged: (v) => setState(() => _weightKg = v),
                ),
                const Divider(),
                _SliderRow(
                  sliderKey: const ValueKey('onboarding-target-slider'),
                  label: 'Cân nặng mục tiêu',
                  valueText: '${_targetWeightKg.toStringAsFixed(1)} kg',
                  value: _targetWeightKg,
                  min: OnboardingValidator.minWeightKg,
                  max: OnboardingValidator.maxWeightKg,
                  onChanged: (v) => setState(() => _targetWeightKg = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'BMI hiện tại: ${_bmi.toStringAsFixed(1)}',
          key: const ValueKey('onboarding-live-bmi'),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (_bodyError case final error?) ...[
          const SizedBox(height: 8),
          Row(
            key: const ValueKey('onboarding-body-error'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 18,
                color: theme.colorScheme.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  error,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStepSummary(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mục tiêu đề xuất cho bạn',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'BMI hiện tại: ${_bmi.toStringAsFixed(1)} — bạn có thể chỉnh lại bất kỳ lúc nào trong Hồ sơ.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        _GoalPreviewTile(
          icon: Icons.water_drop_rounded,
          color: AppColors.water,
          title: 'Nước uống hằng ngày',
          value: '$_suggestedWater ml',
        ),
        const SizedBox(height: 12),
        _GoalPreviewTile(
          icon: Icons.local_fire_department_rounded,
          color: AppColors.calories,
          title: 'Năng lượng mục tiêu',
          value: '$_suggestedCalories kcal',
        ),
        const SizedBox(height: 12),
        _GoalPreviewTile(
          icon: Icons.bedtime_rounded,
          color: AppColors.sleep,
          title: 'Giấc ngủ mục tiêu',
          value: '${_sleepGoalHours.toStringAsFixed(1)} giờ',
        ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    this.sliderKey,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final Key? sliderKey;
  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              valueText,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          key: sliderKey,
          value: value,
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _GoalPreviewTile extends StatelessWidget {
  const _GoalPreviewTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color),
        ),
        title: Text(title),
        trailing: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    );
  }
}
