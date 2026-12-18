import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';

/// Returns the signature accent color for each specialist [CoachMode].
Color coachModeAccent(CoachMode mode) => switch (mode) {
      CoachMode.general => AppColors.primary,
      CoachMode.gym => AppColors.workout,
      CoachMode.nutrition => AppColors.calories,
      CoachMode.recovery => AppColors.sleep,
    };

IconData coachModeIcon(CoachMode mode) => switch (mode) {
      CoachMode.general => Icons.auto_awesome_rounded,
      CoachMode.gym => Icons.fitness_center_rounded,
      CoachMode.nutrition => Icons.restaurant_rounded,
      CoachMode.recovery => Icons.bedtime_rounded,
    };

/// Rich modern AI Coach chat bubble with full lightweight Markdown rendering,
/// finite typewriter animation for fresh replies, visual food/workout/log cards,
/// metric highlight chips, 1-tap executable actions with completed state,
/// copy-to-clipboard button, and contextual follow-up prompts.
class CoachMessageBubble extends StatelessWidget {
  const CoachMessageBubble({
    super.key,
    required this.message,
    required this.isLatestAi,
    required this.onActionTap,
    required this.onFollowUpTap,
    this.completedActionKeys = const {},
    this.animateTyping = false,
    this.onAnimationComplete,
  });

  final CoachMessage message;
  final bool isLatestAi;
  final void Function(String messageId, CoachAction action) onActionTap;
  final ValueChanged<String> onFollowUpTap;
  final Set<String> completedActionKeys;
  final bool animateTyping;
  final VoidCallback? onAnimationComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = coachModeAccent(message.mode);

    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary,
                AppColors.primary.withValues(alpha: 0.88),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.18),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (message.imageLabel != null &&
                  message.imageLabel!.isNotEmpty) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_camera_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          message.imageLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Text(
                message.text,
                style: const TextStyle(color: Colors.white, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    // Filter bottom actions to avoid duplicating buttons already rendered inside cards
    final cardActionKeys = message.cards
        .where((c) => c.action != null)
        .map((c) => c.action!.actionKey(message.id))
        .toSet();
    final extraActions = message.actions
        .where((a) => !cardActionKeys.contains(a.actionKey(message.id)))
        .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.22),
                      accent.withValues(alpha: 0.08),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  coachModeIcon(message.mode),
                  size: 15,
                  color: accent,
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
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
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
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                message.mode.label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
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
                                    ? accent.withValues(alpha: 0.12)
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
                                            ? accent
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
                      _TypewriterMarkdown(
                        text: message.text,
                        animate: animateTyping,
                        onComplete: onAnimationComplete,
                        baseStyle: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.48,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      if (message.cards.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Column(
                          children: message.cards.map((card) {
                            final action = card.action;
                            final isDone = action != null &&
                                completedActionKeys
                                    .contains(action.actionKey(message.id));
                            return _CoachPlanCard(
                              card: card,
                              isCompleted: isDone,
                              onActionTap: action == null
                                  ? null
                                  : () => onActionTap(message.id, action),
                            );
                          }).toList(),
                        ),
                      ],
                      if (extraActions.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: extraActions.map((action) {
                            final isDone = completedActionKeys
                                .contains(action.actionKey(message.id));
                            return FilledButton.tonalIcon(
                              onPressed: isDone
                                  ? null
                                  : () => onActionTap(message.id, action),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                visualDensity: VisualDensity.compact,
                                backgroundColor: isDone
                                    ? AppColors.success.withValues(alpha: 0.14)
                                    : null,
                                disabledBackgroundColor:
                                    AppColors.success.withValues(alpha: 0.14),
                                disabledForegroundColor: AppColors.success,
                              ),
                              icon: Icon(
                                isDone
                                    ? Icons.check_circle_rounded
                                    : _actionIcon(action.type),
                                size: 16,
                              ),
                              label: Text(
                                isDone ? 'Đã lưu' : action.label,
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
                                : Icons.bolt_rounded,
                            size: 13,
                            color: message.provider == 'gemini'
                                ? AppColors.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              message.provider == 'gemini'
                                  ? 'Gemini Cloud AI'
                                  : 'HealthMate Smart AI (Offline)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              final plain =
                                  message.text.replaceAll('**', '').replaceAll('*', '');
                              await Clipboard.setData(ClipboardData(text: plain));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Đã sao chép câu trả lời của AI Coach'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.copy_rounded,
                                    size: 12,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Sao chép',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 10.5,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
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
                    avatar: Icon(
                      Icons.subdirectory_arrow_right_rounded,
                      size: 14,
                      color: accent,
                    ),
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

  static IconData _actionIcon(CoachActionType type) => switch (type) {
        CoachActionType.addWater => Icons.water_drop_rounded,
        CoachActionType.addFood => Icons.add_circle_outline_rounded,
        CoachActionType.addCustomMeal => Icons.restaurant_menu_rounded,
        CoachActionType.logSleep => Icons.bedtime_rounded,
        CoachActionType.logWeight => Icons.monitor_weight_outlined,
        CoachActionType.logWorkout => Icons.directions_run_rounded,
        CoachActionType.startGymTemplate => Icons.play_arrow_rounded,
        CoachActionType.jumpTab => Icons.open_in_new_rounded,
      };
}

class _CoachPlanCard extends StatelessWidget {
  const _CoachPlanCard({
    required this.card,
    required this.isCompleted,
    this.onActionTap,
  });

  final CoachCardItem card;
  final bool isCompleted;
  final VoidCallback? onActionTap;

  Color _kindColor() => switch (card.kind) {
        'food' => AppColors.calories,
        'workout' => AppColors.workout,
        'water' => AppColors.water,
        'sleep' => AppColors.sleep,
        'weight' => const Color(0xFF8B5CF6),
        _ => AppColors.primary,
      };

  IconData _kindIcon() => switch (card.kind) {
        'food' => Icons.restaurant_rounded,
        'workout' => Icons.fitness_center_rounded,
        'water' => Icons.water_drop_rounded,
        'sleep' => Icons.bedtime_rounded,
        'weight' => Icons.monitor_weight_outlined,
        _ => Icons.auto_awesome_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _kindColor();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(_kindIcon(), size: 16, color: color),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      card.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (card.badge != null && card.badge!.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    card.badge!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (card.action != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: isCompleted ? null : onActionTap,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  backgroundColor: isCompleted
                      ? AppColors.success.withValues(alpha: 0.15)
                      : color.withValues(alpha: 0.14),
                  foregroundColor: isCompleted ? AppColors.success : color,
                  disabledBackgroundColor:
                      AppColors.success.withValues(alpha: 0.15),
                  disabledForegroundColor: AppColors.success,
                ),
                icon: Icon(
                  isCompleted
                      ? Icons.check_circle_rounded
                      : CoachMessageBubble._actionIcon(card.action!.type),
                  size: 15,
                ),
                label: Text(
                  isCompleted ? 'Đã lưu vào nhật ký' : card.action!.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Finite smooth typewriter reveal wrapper around [_RichMarkdownText].
/// Settles quickly (~450ms) so widget tests using `pumpAndSettle()` stay fast.
class _TypewriterMarkdown extends StatefulWidget {
  const _TypewriterMarkdown({
    required this.text,
    required this.animate,
    this.baseStyle,
    this.onComplete,
  });

  final String text;
  final bool animate;
  final TextStyle? baseStyle;
  final VoidCallback? onComplete;

  @override
  State<_TypewriterMarkdown> createState() => _TypewriterMarkdownState();
}

class _TypewriterMarkdownState extends State<_TypewriterMarkdown>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  @override
  void initState() {
    super.initState();
    if (widget.animate && widget.text.length > 16) {
      final ms = (widget.text.length * 3).clamp(260, 620);
      _ctrl = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: ms),
      )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            widget.onComplete?.call();
          }
        });
      _ctrl!.forward();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    if (ctrl == null) {
      return _RichMarkdownText(text: widget.text, baseStyle: widget.baseStyle);
    }
    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final count = (widget.text.length * ctrl.value).round().clamp(
              1,
              widget.text.length,
            );
        final visible = widget.text.substring(0, count);
        return _RichMarkdownText(text: visible, baseStyle: widget.baseStyle);
      },
    );
  }
}

/// Renders lightweight Markdown (`### heading`, `**bold**`, `*italic*`,
/// `` `code` ``, bullet/numbered lines) cleanly inside AI responses.
class _RichMarkdownText extends StatelessWidget {
  const _RichMarkdownText({required this.text, this.baseStyle});

  final String text;
  final TextStyle? baseStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = text.split('\n');
    final widgets = <Widget>[];

    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i];
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 6));
        continue;
      }

      // Headings: #, ##, ###
      if (trimmed.startsWith('### ') ||
          trimmed.startsWith('## ') ||
          trimmed.startsWith('# ')) {
        final headingText = trimmed.replaceFirst(RegExp(r'^#{1,3}\s+'), '');
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: RichText(
              text: TextSpan(
                style: baseStyle?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: (baseStyle?.fontSize ?? 14) + 0.5,
                  color: AppColors.primary,
                ),
                children: _parseInline(headingText, baseStyle, theme),
              ),
            ),
          ),
        );
        continue;
      }

      // Bullet lines: "- ", "* ", "• "
      if (trimmed.startsWith('- ') ||
          trimmed.startsWith('* ') ||
          trimmed.startsWith('• ')) {
        final body = trimmed.substring(2).trim();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '• ',
                  style: baseStyle?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: baseStyle,
                      children: _parseInline(body, baseStyle, theme),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: RichText(
            text: TextSpan(
              style: baseStyle,
              children: _parseInline(raw, baseStyle, theme),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  List<TextSpan> _parseInline(
    String line,
    TextStyle? style,
    ThemeData theme,
  ) {
    final spans = <TextSpan>[];
    final tokenPattern = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
    var cursor = 0;

    for (final m in tokenPattern.allMatches(line)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: line.substring(cursor, m.start)));
      }
      final token = m.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: style?.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: style?.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: style?.copyWith(
              fontFamily: 'monospace',
              fontSize: (style.fontSize ?? 14) - 1,
              backgroundColor:
                  theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
            ),
          ),
        );
      }
      cursor = m.end;
    }

    if (cursor < line.length) {
      spans.add(TextSpan(text: line.substring(cursor)));
    }
    return spans;
  }
}

/// Animated pulsing 3-dot wave bubble while AI Coach is thinking.
class CoachThinkingBubble extends StatefulWidget {
  const CoachThinkingBubble({
    super.key,
    required this.mode,
    this.label,
  });

  final CoachMode mode;
  final String? label;

  @override
  State<CoachThinkingBubble> createState() => _CoachThinkingBubbleState();
}

class _CoachThinkingBubbleState extends State<CoachThinkingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = coachModeAccent(widget.mode);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.14),
            ),
            child: Icon(coachModeIcon(widget.mode), size: 15, color: accent),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: accent.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _ctrl,
                    builder: (context, _) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (idx) {
                          final phase = (_ctrl.value * 3 - idx) % 3;
                          final scale = phase >= 0 && phase < 1
                              ? 0.65 + 0.55 * (1 - (phase - 0.5).abs() * 2)
                              : 0.65;
                          return Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Transform.scale(
                              scale: scale,
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent,
                                ),
                              ),
                            ),
                          );
                        }),
                      );
                    },
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      widget.label ??
                          '${widget.mode.label} AI đang phân tích dữ liệu của bạn...',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
