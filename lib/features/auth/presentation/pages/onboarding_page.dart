import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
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

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.profile.fullName);
    _heightCm = widget.profile.heightCm;
    _weightKg = widget.profile.weightKg;
    _targetWeightKg = widget.profile.targetWeightKg;
    _sleepGoalHours = widget.profile.dailySleepGoalHours;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  int get _suggestedWater => UserProfile.recommendedWaterMl(_weightKg);

  int get _suggestedCalories =>
      UserProfile.recommendedCalories(_weightKg, _targetWeightKg);

  double get _bmi {
    final m = _heightCm / 100.0;
    return m <= 0 ? 0 : _weightKg / (m * m);
  }

  void _complete() {
    final updated = widget.profile.copyWith(
      fullName: _nameCtrl.text.trim().isEmpty
          ? widget.profile.fullName
          : _nameCtrl.text.trim(),
      heightCm: _heightCm,
      weightKg: _weightKg,
      targetWeightKg: _targetWeightKg,
      dailyWaterGoalMl: _suggestedWater,
      dailyCalorieGoal: _suggestedCalories,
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
          TextButton(onPressed: _complete, child: const Text('Bỏ qua')),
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
                      onPressed: () {
                        if (_step < 2) {
                          setState(() => _step++);
                        } else {
                          _complete();
                        }
                      },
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
          controller: _nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Tên hiển thị',
            prefixIcon: Icon(Icons.badge_outlined),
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
                  label: 'Chiều cao',
                  valueText: '${_heightCm.round()} cm',
                  value: _heightCm,
                  min: 130,
                  max: 210,
                  onChanged: (v) => setState(() => _heightCm = v),
                ),
                const Divider(),
                _SliderRow(
                  label: 'Cân nặng hiện tại',
                  valueText: '${_weightKg.toStringAsFixed(1)} kg',
                  value: _weightKg,
                  min: 35,
                  max: 140,
                  onChanged: (v) => setState(() => _weightKg = v),
                ),
                const Divider(),
                _SliderRow(
                  label: 'Cân nặng mục tiêu',
                  valueText: '${_targetWeightKg.toStringAsFixed(1)} kg',
                  value: _targetWeightKg,
                  min: 35,
                  max: 140,
                  onChanged: (v) => setState(() => _targetWeightKg = v),
                ),
              ],
            ),
          ),
        ),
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
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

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
        Slider(value: value, min: min, max: max, onChanged: onChanged),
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
