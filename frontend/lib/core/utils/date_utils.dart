import 'package:intl/intl.dart';

class EvolioDateUtils {
  EvolioDateUtils._();

  static String toIsoDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime calculateInclusiveEndDate(DateTime startDate, int durationDays) {
    return DateTime(startDate.year, startDate.month, startDate.day)
        .add(Duration(days: durationDays - 1));
  }

  static String formatShortDate(String isoDate) {
    try {
      final dt = DateTime.parse(isoDate);
      return DateFormat('MMM d, yyyy').format(dt);
    } catch (_) {
      return isoDate;
    }
  }

  static String formatCompactDate(DateTime dt) {
    return DateFormat('MMM d, yyyy').format(dt);
  }

  static String formatMonthYear(int year, int month) {
    return DateFormat('MMMM yyyy').format(DateTime(year, month, 1));
  }

  static String formatDisplayTime(String? hhmm) {
    if (hhmm == null || hhmm.isEmpty) return 'Set time';
    final parts = hhmm.split(':');
    if (parts.length != 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final dt = DateTime(2026, 1, 1, h, m);
    return DateFormat('hh:mm a').format(dt);
  }

  static String greetingForHour(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}
