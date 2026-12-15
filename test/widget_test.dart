import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';

void main() {
  test('AppDateUtils generates 7 consecutive DST-safe days ending at anchor', () {
    final anchor = DateTime(2026, 12, 15, 14, 30);
    final days = AppDateUtils.lastNDays(7, anchor: anchor);
    expect(days.length, 7);
    expect(AppDateUtils.dayKey(days.first), '2026-12-09');
    expect(AppDateUtils.dayKey(days.last), '2026-12-15');
  });
}
