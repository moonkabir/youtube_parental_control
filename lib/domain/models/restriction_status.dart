enum BlockReason {
  dailyLimitReached,
  sleepHours,
  sessionBreak,
}

sealed class RestrictionStatus {
  const RestrictionStatus();
}

class RestrictionAllowed extends RestrictionStatus {
  const RestrictionAllowed();
}

class RestrictionTemporaryUnlockActive extends RestrictionStatus {
  final int remainingSeconds;
  final int expiresAtEpochMs;

  const RestrictionTemporaryUnlockActive({
    required this.remainingSeconds,
    required this.expiresAtEpochMs,
  });
}

class RestrictionBlocked extends RestrictionStatus {
  final BlockReason reason;
  final int usedSeconds;
  final int limitSeconds;
  final bool isDailyLimitEnabled;
  final int nextAvailableEpochMs;

  const RestrictionBlocked({
    required this.reason,
    required this.usedSeconds,
    required this.limitSeconds,
    required this.isDailyLimitEnabled,
    required this.nextAvailableEpochMs,
  });
}
