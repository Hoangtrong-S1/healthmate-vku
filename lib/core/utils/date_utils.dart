import 'package:intl/intl.dart';

class AppDateUtils {
  const AppDateUtils._();

  static final DateFormat _dayKeyFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _shortDayFormat = DateFormat('dd/MM');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  static String dayKey(DateTime date) => _dayKeyFormat.format(date);

  static String shortDayLabel(DateTime date) => _shortDayFormat.format(date);

  static String timeLabel(DateTime date) => _timeFormat.format(date);

  static DateTime startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime endOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

  /// Generates [days] consecutive local calendar dates ending on [anchor]
  /// (DST-safe by constructing local year/month/day dates).
  static List<DateTime> lastNDays(int days, {DateTime? anchor}) {
    final today = startOfDay(anchor ?? DateTime.now());
    return List.generate(
      days,
      (index) => DateTime(
        today.year,
        today.month,
        today.day - (days - 1 - index),
      ),
    );
  }
}
