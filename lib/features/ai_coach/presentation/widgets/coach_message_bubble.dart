import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';

/// Rich formatted AI Coach chat bubble with bold markdown rendering,
/// metric highlight chips, executable action buttons, and follow-up prompts.
class CoachMessageBubble extends StatelessWidget {
  const CoachMessageBubble({
    super.key,
    required this.message,
    required this.isLatestAi,
    required this.onActionTap,
    required this.onFollowUpTap,
  });

  final CoachMessage message;
  final bool isLatestAi;
  final ValueChanged<CoachAction> onActionTap;
  final ValueChanged<String> onFollowUpTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(
            message.text,
            style: const TextStyle(color: Colors.white, height: 1.38),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                child: Icon(
                  _modeIcon(message.mode),
                  size: 16,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(6),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(18),
                    ),
                    border: Border.all(
                      color: theme.dividerColor.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.title != null &&
                          message.title!.isNotEmpty) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                message.title!,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                message.mode.label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (message.metrics.isNotEmpty) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: message.metrics.map((m) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: m.isHighlight
                                    ? AppColors.primary.withValues(alpha: 0.12)
                                    : theme.colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: RichText(
                                text: TextSpan(
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  children: [
                                    TextSpan(text: '${m.label}: '),
                                    TextSpan(
                                      text: m.value,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: m.isHighlight
                                            ? AppColors.primary
                                            : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                      ],
                      _RichMarkdownText(
                        text: message.text,
                        baseStyle: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.45,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      if (message.actions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: message.actions.map((action) {
                            return FilledButton.tonalIcon(
                              onPressed: () => onActionTap(action),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: Icon(_actionIcon(action.type), size: 16),
                              label: Text(
                                action.label,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            message.provider == 'gemini'
                                ? Icons.cloud_done_outlined
                                : Icons.memory_rounded,
                            size: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              message.provider == 'gemini'
                                  ? 'Gemini Cloud AI'
                                  : 'HealthMate Expert AI (Offline)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (isLatestAi && message.followUps.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 38),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: message.followUps.map((q) {
                  return ActionChip(
                    label: Text(q, style: const TextStyle(fontSize: 11.5)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onFollowUpTap(q),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  IconData _modeIcon(CoachMode mode) => switch (mode) {
        CoachMode.general => Icons.auto_awesome_rounded,
        CoachMode.gym => Icons.fitness_center_rounded,
        CoachMode.nutrition => Icons.restaurant_rounded,
        CoachMode.recovery => Icons.bedtime_rounded,
      };

  IconData _actionIcon(CoachActionType type) => switch (type) {
        CoachActionType.addWater => Icons.water_drop_rounded,
        CoachActionType.addFood => Icons.add_circle_outline_rounded,
        CoachActionType.startGymTemplate => Icons.play_arrow_rounded,
        CoachActionType.jumpTab => Icons.open_in_new_rounded,
      };
}

/// Renders lightweight `**bold**` segments cleanly inside AI responses.
class _RichMarkdownText extends StatelessWidget {
  const _RichMarkdownText({required this.text, this.baseStyle});

  final String text;
  final TextStyle? baseStyle;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final parts = text.split('**');
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      final isBold = i.isOdd;
      spans.add(
        TextSpan(
          text: parts[i],
          style: isBold
              ? baseStyle?.copyWith(fontWeight: FontWeight.w700)
              : baseStyle,
        ),
      );
    }
    return RichText(text: TextSpan(style: baseStyle, children: spans));
  }
}

class CoachThinkingBubble extends StatelessWidget {
  const CoachThinkingBubble({super.key, required this.mode});

  final CoachMode mode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
            child: const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              '${mode.label} AI đang phân tích dữ liệu của bạn...',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
