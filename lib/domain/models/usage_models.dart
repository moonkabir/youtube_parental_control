class DailyUsageSummary {
  final String dateIso;
  final int usedSeconds;
  final int limitSeconds;
  final bool isLimitEnabled;

  const DailyUsageSummary({
    required this.dateIso,
    required this.usedSeconds,
    required this.limitSeconds,
    required this.isLimitEnabled,
  });

  int get remainingSeconds {
    if (!isLimitEnabled) return 0;
    final rem = limitSeconds - usedSeconds;
    return rem < 0 ? 0 : rem;
  }

  double get usageFraction {
    if (!isLimitEnabled || limitSeconds <= 0) return 0.0;
    return (usedSeconds / limitSeconds).clamp(0.0, 1.0);
  }

  int get usagePercentage {
    if (!isLimitEnabled || limitSeconds <= 0) return 0;
    return ((usedSeconds / limitSeconds) * 100).floor().clamp(0, 100);
  }
}

class UsageSession {
  final int id;
  final String dateIso;
  final int startEpochMs;
  final int endEpochMs;
  final int durationSeconds;
  final String source;

  const UsageSession({
    required this.id,
    required this.dateIso,
    required this.startEpochMs,
    required this.endEpochMs,
    required this.durationSeconds,
    required this.source,
  });
}

class PermissionStatus {
  final bool usageAccessGranted;
  final bool accessibilityEnabled;
  final bool notificationsGranted;
  final bool batteryOptimizationIgnored;
  final bool familyControlsAuthorized;
  final bool youtubeAppSelectedOnIos;
  final bool isIos;

  const PermissionStatus({
    this.usageAccessGranted = false,
    this.accessibilityEnabled = false,
    this.notificationsGranted = false,
    this.batteryOptimizationIgnored = false,
    this.familyControlsAuthorized = false,
    this.youtubeAppSelectedOnIos = false,
    this.isIos = false,
  });

  bool get allRequiredGranted => isIos
      ? (familyControlsAuthorized && youtubeAppSelectedOnIos)
      : (usageAccessGranted && accessibilityEnabled);
}
