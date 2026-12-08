class SleepSchedule {
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final bool isEnabled;

  const SleepSchedule({
    this.startHour = 23,
    this.startMinute = 0,
    this.endHour = 7,
    this.endMinute = 0,
    this.isEnabled = true,
  });

  int get _startTotalMinutes => startHour.clamp(0, 23) * 60 + startMinute.clamp(0, 59);
  int get _endTotalMinutes => endHour.clamp(0, 23) * 60 + endMinute.clamp(0, 59);

  bool get crossesMidnight => _startTotalMinutes > _endTotalMinutes;

  bool isWithinSleepHours(DateTime localTime) {
    if (!isEnabled) return false;
    final start = _startTotalMinutes;
    final end = _endTotalMinutes;
    if (start == end) return false;

    final current = localTime.hour * 60 + localTime.minute;
    if (start < end) {
      return current >= start && current < end;
    } else {
      return current >= start || current < end;
    }
  }

  DateTime nextEndDateTime(DateTime nowLocal) {
    final todayEnd = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
      endHour.clamp(0, 23),
      endMinute.clamp(0, 59),
    );
    final currentMins = nowLocal.hour * 60 + nowLocal.minute;
    if (currentMins < _endTotalMinutes) {
      return todayEnd;
    }
    return todayEnd.add(const Duration(days: 1));
  }

  SleepSchedule copyWith({
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    bool? isEnabled,
  }) {
    return SleepSchedule(
      startHour: startHour ?? this.startHour,
      startMinute: startMinute ?? this.startMinute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}
