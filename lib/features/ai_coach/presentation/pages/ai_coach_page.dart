import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';

class AiCoachPage extends StatefulWidget {
  const AiCoachPage({super.key});

  @override
  State<AiCoachPage> createState() => _AiCoachPageState();
}

class _AiCoachPageState extends State<AiCoachPage> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  static const _quickPrompts = [
    'Phân tích hôm nay',
    'Tôi cần uống thêm bao nhiêu nước?',
    'Gợi ý bữa tối lành mạnh',
    'Đánh giá giấc ngủ của tôi',
  ];

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _send(String text) {
    final profile = context.read<AuthCubit>().currentProfile;
    final summary = context.read<HealthCubit>().state.summary;
    if (profile == null) return;

    final snapshot = HealthSnapshot(
      fullName: profile.fullName,
      bmi: profile.bmi,
      waterMl: summary?.waterMl ?? 0,
      waterGoalMl: profile.dailyWaterGoalMl,
      sleepHours: summary?.sleepHours ?? 0,
      sleepGoalHours: profile.dailySleepGoalHours,
      caloriesIntake: summary?.caloriesIntake ?? 0,
      calorieGoal: profile.dailyCalorieGoal,
      workoutMinutes: summary?.workoutMinutes ?? 0,
      caloriesBurned: summary?.caloriesBurned ?? 0,
    );

    _inputCtrl.clear();
    context.read<AiCoachCubit>().sendMessage(prompt: text, snapshot: snapshot);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: _quickPrompts.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final prompt = _quickPrompts[index];
              return ActionChip(
                label: Text(prompt, style: const TextStyle(fontSize: 12)),
                onPressed: () => _send(prompt),
              );
            },
          ),
        ),
        Expanded(
          child: BlocConsumer<AiCoachCubit, AiCoachState>(
            listener: (context, state) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollCtrl.hasClients) {
                  _scrollCtrl.animateTo(
                    _scrollCtrl.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                  );
                }
              });
            },
            builder: (context, state) {
              return ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.all(16),
                itemCount: state.messages.length + (state.isThinking ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= state.messages.length) {
                    return const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Text('HealthMate Coach đang phân tích...'),
                      ),
                    );
                  }
                  final msg = state.messages[index];
                  return Align(
                    alignment: msg.isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      constraints: const BoxConstraints(maxWidth: 320),
                      decoration: BoxDecoration(
                        color: msg.isUser
                            ? AppColors.primary
                            : theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: msg.isUser
                            ? null
                            : Border.all(
                                color: theme.dividerColor.withValues(alpha: 0.3),
                              ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.text,
                            style: TextStyle(
                              color: msg.isUser
                                  ? Colors.white
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          if (!msg.isUser) ...[
                            const SizedBox(height: 6),
                            Text(
                              msg.provider == 'gemini'
                                  ? 'Gemini Cloud AI'
                                  : 'On-Device Health Analyzer',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: const InputDecoration(
                      hintText: 'Hỏi về nước, giấc ngủ, dinh dưỡng...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _send(_inputCtrl.text),
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
