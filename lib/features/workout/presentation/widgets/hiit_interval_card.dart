import 'dart:async';

import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class HiitIntervalCard extends StatefulWidget {
  const HiitIntervalCard({
    super.key,
    required this.onFinishSession,
  });

  final Future<void> Function({
    required int totalSeconds,
    required int roundsCompleted,
  }) onFinishSession;

  @override
  State<HiitIntervalCard> createState() => _HiitIntervalCardState();
}

class _HiitIntervalCardState extends State<HiitIntervalCard> {
  IntervalConfig _config = const IntervalConfig(
    workSeconds: 30,
    restSeconds: 15,
    rounds: 6,
  );

  Timer? _timer;
  bool _running = false;
  bool _started = false;
  bool _isWorkPhase = true;
  int _currentRound = 1;
  int _remainingSeconds = 30;
  int _totalElapsed = 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateConfig(IntervalConfig next) {
    if (_started) return;
    setState(() {
      _config = next;
      _remainingSeconds = next.workSeconds;
    });
  }

  void _startOrPause() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }

    setState(() {
      if (!_started) {
        _started = true;
        _isWorkPhase = true;
        _currentRound = 1;
        _remainingSeconds = _config.workSeconds;
        _totalElapsed = 0;
      }
      _running = true;
    });

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      var shouldFinish = false;
      setState(() {
        _totalElapsed++;
        if (_remainingSeconds > 1) {
          _remainingSeconds--;
        } else {
          // Phase transition
          if (_isWorkPhase) {
            if (_currentRound >= _config.rounds) {
              shouldFinish = true;
              return;
            }
            _isWorkPhase = false;
            _remainingSeconds = _config.restSeconds;
          } else {
            _isWorkPhase = true;
            _currentRound++;
            _remainingSeconds = _config.workSeconds;
          }
        }
      });
      if (shouldFinish) {
        _completeNow();
      }
    });
  }

  Future<void> _completeNow() async {
    _timer?.cancel();
    final elapsed = _totalElapsed;
    final roundsDone = _currentRound;
    if (!mounted) return;
    setState(() {
      _running = false;
      _started = false;
      _isWorkPhase = true;
      _currentRound = 1;
      _remainingSeconds = _config.workSeconds;
      _totalElapsed = 0;
    });
    if (elapsed > 0) {
      await widget.onFinishSession(
        totalSeconds: elapsed,
        roundsCompleted: roundsDone,
      );
    }
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _started = false;
      _isWorkPhase = true;
      _currentRound = 1;
      _remainingSeconds = _config.workSeconds;
      _totalElapsed = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phaseColor = _isWorkPhase ? AppColors.calories : AppColors.water;
    final phaseTotal =
        _isWorkPhase ? _config.workSeconds : _config.restSeconds;
    final progress =
        phaseTotal > 0 ? (_remainingSeconds / phaseTotal).clamp(0.0, 1.0) : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'HIIT / Tabata đếm vòng',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Chip(
                  backgroundColor: phaseColor.withValues(alpha: 0.14),
                  label: Text(
                    _started
                        ? 'Vòng $_currentRound/${_config.rounds} · ${_isWorkPhase ? "TẬP" : "NGHỈ"}'
                        : 'Tổng ~${(_config.totalPlannedSeconds / 60).ceil()} phút',
                    style: TextStyle(
                      color: phaseColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 176,
              height: 176,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 12,
                      backgroundColor: phaseColor.withValues(alpha: 0.15),
                      color: phaseColor,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _started
                            ? (_isWorkPhase ? 'TẬP HẾT SỨC' : 'NGHỈ THỞ')
                            : 'SẴN SÀNG',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: phaseColor,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_remainingSeconds}s',
                        style: theme.textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (_started)
                        Text(
                          'Vòng $_currentRound / ${_config.rounds}',
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (!_started) ...[
              _StepperRow(
                label: 'Thời gian TẬP',
                valueText: '${_config.workSeconds} giây',
                onDec: _config.workSeconds > 10
                    ? () => _updateConfig(
                          _config.copyWith(
                            workSeconds: _config.workSeconds - 5,
                          ),
                        )
                    : null,
                onInc: _config.workSeconds < 120
                    ? () => _updateConfig(
                          _config.copyWith(
                            workSeconds: _config.workSeconds + 5,
                          ),
                        )
                    : null,
              ),
              _StepperRow(
                label: 'Thời gian NGHỈ',
                valueText: '${_config.restSeconds} giây',
                onDec: _config.restSeconds > 5
                    ? () => _updateConfig(
                          _config.copyWith(
                            restSeconds: _config.restSeconds - 5,
                          ),
                        )
                    : null,
                onInc: _config.restSeconds < 90
                    ? () => _updateConfig(
                          _config.copyWith(
                            restSeconds: _config.restSeconds + 5,
                          ),
                        )
                    : null,
              ),
              _StepperRow(
                label: 'Số vòng (Rounds)',
                valueText: '${_config.rounds} vòng',
                onDec: _config.rounds > 2
                    ? () => _updateConfig(
                          _config.copyWith(rounds: _config.rounds - 1),
                        )
                    : null,
                onInc: _config.rounds < 20
                    ? () => _updateConfig(
                          _config.copyWith(rounds: _config.rounds + 1),
                        )
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _startOrPause,
                    style: FilledButton.styleFrom(backgroundColor: phaseColor),
                    icon: Icon(
                      _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      _running
                          ? 'Tạm dừng'
                          : (_started ? 'Tiếp tục' : 'Bắt đầu HIIT'),
                    ),
                  ),
                ),
                if (_started) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _reset,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Icon(Icons.refresh_rounded),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _completeNow,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Lưu'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.valueText,
    required this.onDec,
    required this.onInc,
  });

  final String label;
  final String valueText;
  final VoidCallback? onDec;
  final VoidCallback? onInc;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          IconButton(
            onPressed: onDec,
            icon: const Icon(Icons.remove_circle_outline),
            visualDensity: VisualDensity.compact,
          ),
          SizedBox(
            width: 72,
            child: Text(
              valueText,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            onPressed: onInc,
            icon: const Icon(Icons.add_circle_outline),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
