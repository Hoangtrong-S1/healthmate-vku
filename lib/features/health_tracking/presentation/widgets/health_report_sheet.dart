import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:healthmate_vku/features/health_tracking/domain/services/health_report_exporter.dart';

/// Bottom sheet xem trước & sao chép báo cáo sức khỏe 7 ngày (JSON/CSV/Văn bản).
class HealthReportSheet extends StatefulWidget {
  const HealthReportSheet({super.key, required this.report});

  final WeeklyHealthReport report;

  static Future<void> show(BuildContext context, WeeklyHealthReport report) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => HealthReportSheet(report: report),
    );
  }

  @override
  State<HealthReportSheet> createState() => _HealthReportSheetState();
}

class _HealthReportSheetState extends State<HealthReportSheet> {
  HealthReportFormat _format = HealthReportFormat.text;

  String get _content => HealthReportExporter.export(widget.report, _format);

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _content));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
              Text('Đã sao chép báo cáo (${_format.label}) vào bộ nhớ tạm'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = MediaQuery.sizeOf(context).height;

    // ScaffoldMessenger riêng để SnackBar hiện phía trên bottom sheet.
    return SizedBox(
      height: height * 0.8,
      child: ScaffoldMessenger(
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: Colors.transparent,
            body: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Báo cáo sức khỏe 7 ngày',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sao chép để sao lưu hoặc gửi cho chuyên gia tư vấn.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<HealthReportFormat>(
                    key: const ValueKey('report-format-selector'),
                    showSelectedIcon: false,
                    segments: [
                      for (final f in HealthReportFormat.values)
                        ButtonSegment(value: f, label: Text(f.label)),
                    ],
                    selected: {_format},
                    onSelectionChanged: (s) =>
                        setState(() => _format = s.first),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: SelectableText(
                          _content,
                          key: const ValueKey('report-preview'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            height: 1.45,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('report-copy-button'),
                    onPressed: _copy,
                    icon: const Icon(Icons.copy_rounded),
                    label: Text('Sao chép ${_format.label}'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
