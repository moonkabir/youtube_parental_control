enum UnlockDuration {
  fiveMinutes(5, '5 minutes'),
  fifteenMinutes(15, '15 minutes'),
  thirtyMinutes(30, '30 minutes'),
  oneHour(60, '1 hour');

  final int minutes;
  final String label;
  const UnlockDuration(this.minutes, this.label);
}

class TemporaryUnlock {
  final int id;
  final int grantedAtEpochMs;
  final int durationMinutes;
  final int expiresAtEpochMs;
  final bool isRevoked;

  const TemporaryUnlock({
    this.id = 0,
    required this.grantedAtEpochMs,
    required this.durationMinutes,
    required this.expiresAtEpochMs,
    this.isRevoked = false,
  });

  bool isActiveAt(int nowEpochMs) {
    if (isRevoked) return false;
    return nowEpochMs >= grantedAtEpochMs && nowEpochMs < expiresAtEpochMs;
  }

  int remainingSecondsAt(int nowEpochMs) {
    if (!isActiveAt(nowEpochMs)) return 0;
    return ((expiresAtEpochMs - nowEpochMs) ~/ 1000).clamp(0, 86400);
  }
}
