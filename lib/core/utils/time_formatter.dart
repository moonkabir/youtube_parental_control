import 'package:intl/intl.dart';

class TimeFormatter {
  static final DateFormat _clockFormat = DateFormat('h:mm a');
  static final DateFormat _shortDateFormat = DateFormat('MMM d');
  static final DateFormat _weekdayFormat = DateFormat('EEE');

  static String formatDuration(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    if (hours > 0 && minutes > 0) return '${hours}h ${minutes}m';
    if (hours > 0) return '${hours}h';
    if (minutes > 0) return '${minutes}m';
    return '${seconds}s';
  }

  static String formatMinutes(int totalMinutes) {
    final safe = totalMinutes < 0 ? 0 : totalMinutes;
    final hours = safe ~/ 60;
    final minutes = safe % 60;
    if (hours > 0 && minutes > 0) return '${hours}h ${minutes}m';
    if (hours > 0) return '${hours}h';
    return '${minutes}m';
  }

  static String formatClockTime(int hour, int minute) {
    final dt = DateTime(2026, 1, 1, hour.clamp(0, 23), minute.clamp(0, 59));
    return _clockFormat.format(dt);
  }

  static String formatNextAvailable(int epochMs, {DateTime? nowOverride}) {
    final target = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
    final now = (nowOverride ?? DateTime.now()).toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final targetDate = DateTime(target.year, target.month, target.day);
    final timeStr = _clockFormat.format(target);

    if (targetDate == today) return 'Today at $timeStr';
    if (targetDate == tomorrow) return 'Tomorrow at $timeStr';
    return '${_shortDateFormat.format(target)} at $timeStr';
  }

  static String formatDateIso(DateTime dt) {
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '${local.year}-$m-$d';
  }

  static String formatDayLabel(String dateIso) {
    final parsed = DateTime.tryParse(dateIso);
    if (parsed == null) return dateIso;
    return _weekdayFormat.format(parsed);
  }

  static String formatShortDate(String dateIso) {
    final parsed = DateTime.tryParse(dateIso);
    if (parsed == null) return dateIso;
    return _shortDateFormat.format(parsed);
  }
}
