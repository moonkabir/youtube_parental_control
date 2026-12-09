class ParentalSettings {
  static const int minLimitMinutes = 15;
  static const int maxLimitMinutes = 720;
  static const int defaultLimitMinutes = 360;
  static const int minSessionMinutes = 15;
  static const int maxSessionMinutesLimit = 240;
  static const int defaultMaxSessionMinutes = 120;
  static const int minBreakMinutes = 5;
  static const int maxBreakMinutes = 60;
  static const int defaultBreakMinutes = 15;

  final bool isDailyLimitEnabled;
  final int defaultDailyLimitMinutes;
  /// Map of ISO weekday (1 = Monday .. 7 = Sunday) -> custom minutes.
  final Map<int, int> perDayLimits;
  final bool isSleepScheduleEnabled;
  final bool isPinEnabled;
  final bool stealthModeEnabled;
  final bool isSessionLimitEnabled;
  final int maxSessionMinutes;
  final int breakDurationMinutes;

  const ParentalSettings({
    this.isDailyLimitEnabled = true,
    this.defaultDailyLimitMinutes = defaultLimitMinutes,
    this.perDayLimits = const {},
    this.isSleepScheduleEnabled = true,
    this.isPinEnabled = false,
    this.stealthModeEnabled = true,
    this.isSessionLimitEnabled = true,
    this.maxSessionMinutes = defaultMaxSessionMinutes,
    this.breakDurationMinutes = defaultBreakMinutes,
  });

  int limitMinutesForWeekday(int weekday) {
    final raw = perDayLimits[weekday] ?? defaultDailyLimitMinutes;
    return raw.clamp(minLimitMinutes, maxLimitMinutes);
  }

  int limitSecondsForWeekday(int weekday) => limitMinutesForWeekday(weekday) * 60;

  ParentalSettings copyWith({
    bool? isDailyLimitEnabled,
    int? defaultDailyLimitMinutes,
    Map<int, int>? perDayLimits,
    bool? isSleepScheduleEnabled,
    bool? isPinEnabled,
    bool? stealthModeEnabled,
    bool? isSessionLimitEnabled,
    int? maxSessionMinutes,
    int? breakDurationMinutes,
  }) {
    return ParentalSettings(
      isDailyLimitEnabled: isDailyLimitEnabled ?? this.isDailyLimitEnabled,
      defaultDailyLimitMinutes: defaultDailyLimitMinutes ?? this.defaultDailyLimitMinutes,
      perDayLimits: perDayLimits ?? this.perDayLimits,
      isSleepScheduleEnabled: isSleepScheduleEnabled ?? this.isSleepScheduleEnabled,
      isPinEnabled: isPinEnabled ?? this.isPinEnabled,
      stealthModeEnabled: stealthModeEnabled ?? this.stealthModeEnabled,
      isSessionLimitEnabled: isSessionLimitEnabled ?? this.isSessionLimitEnabled,
      maxSessionMinutes: maxSessionMinutes ?? this.maxSessionMinutes,
      breakDurationMinutes: breakDurationMinutes ?? this.breakDurationMinutes,
    );
  }

  static String serializePerDayLimits(Map<int, int> limits) {
    final entries = limits.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return entries
        .where((e) => e.key >= 1 && e.key <= 7)
        .map((e) => '${e.key}=${e.value.clamp(minLimitMinutes, maxLimitMinutes)}')
        .join(',');
  }

  static Map<int, int> deserializePerDayLimits(String serialized) {
    if (serialized.trim().isEmpty) return {};
    final map = <int, int>{};
    for (final token in serialized.split(',')) {
      final parts = token.split('=');
      if (parts.length == 2) {
        final day = int.tryParse(parts[0].trim());
        final mins = int.tryParse(parts[1].trim());
        if (day != null && day >= 1 && day <= 7 && mins != null) {
          map[day] = mins.clamp(minLimitMinutes, maxLimitMinutes);
        }
      }
    }
    return map;
  }
}
