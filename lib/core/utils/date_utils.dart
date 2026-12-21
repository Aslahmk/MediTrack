import 'package:intl/intl.dart';

class AppDateUtils {
  AppDateUtils._();

  static final DateFormat _dateKeyFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _displayDateFormat = DateFormat('EEE, MMM d, yyyy');
  static final DateFormat _shortDateFormat = DateFormat('MMM d, yyyy');
  static final DateFormat _monthDayFormat = DateFormat('MMM d');
  static final DateFormat _timeFormat = DateFormat('h:mm a');
  static final DateFormat _dateTimeFormat = DateFormat('MMM d, yyyy • h:mm a');
  static final DateFormat _weekdayShortFormat = DateFormat('EEE');

  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static String toDateKey(DateTime date) => _dateKeyFormat.format(date);

  static DateTime fromDateKey(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static String formatDisplayDate(DateTime date) =>
      _displayDateFormat.format(date);

  static String formatShortDate(DateTime date) => _shortDateFormat.format(date);

  static String formatMonthDay(DateTime date) => _monthDayFormat.format(date);

  static String formatTime(DateTime date) => _timeFormat.format(date);

  static String formatTimeOfDay(int hour, int minute) {
    final dt = DateTime(2000, 1, 1, hour, minute);
    return _timeFormat.format(dt);
  }

  static String formatTimeHHmm(int hour, int minute) {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static (int, int) parseTimeHHmm(String value) {
    final parts = value.split(':');
    return (int.parse(parts[0]), int.parse(parts[1]));
  }

  static String formatDateTime(DateTime date) => _dateTimeFormat.format(date);

  static String formatWeekdayShort(DateTime date) =>
      _weekdayShortFormat.format(date);

  static String toUtcIso(DateTime dateTime) =>
      dateTime.toUtc().toIso8601String();

  static DateTime fromUtcIsoToLocal(String iso) =>
      DateTime.parse(iso).toLocal();

  static String weekdayLabel(int weekday) {
    const labels = {
      DateTime.monday: 'Mon',
      DateTime.tuesday: 'Tue',
      DateTime.wednesday: 'Wed',
      DateTime.thursday: 'Thu',
      DateTime.friday: 'Fri',
      DateTime.saturday: 'Sat',
      DateTime.sunday: 'Sun',
    };
    return labels[weekday] ?? '';
  }

  static String greetingForHour(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String formatStock(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }
}
