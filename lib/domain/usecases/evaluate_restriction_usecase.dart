import 'package:youtube_parental_control/domain/models/parental_settings.dart';
import 'package:youtube_parental_control/domain/models/restriction_status.dart';
import 'package:youtube_parental_control/domain/models/sleep_schedule.dart';
import 'package:youtube_parental_control/domain/models/temporary_unlock.dart';

class EvaluateRestrictionUseCase {
  const EvaluateRestrictionUseCase();

  RestrictionStatus evaluate({
    required DateTime nowLocal,
    required int todayUsedSeconds,
    required ParentalSettings settings,
    required SleepSchedule sleepSchedule,
    TemporaryUnlock? temporaryUnlock,
  }) {
    final nowEpochMs = nowLocal.millisecondsSinceEpoch;

    if (temporaryUnlock != null && temporaryUnlock.isActiveAt(nowEpochMs)) {
      return RestrictionTemporaryUnlockActive(
        remainingSeconds: temporaryUnlock.remainingSecondsAt(nowEpochMs),
        expiresAtEpochMs: temporaryUnlock.expiresAtEpochMs,
      );
    }

    final todayLimitSeconds = settings.limitSecondsForWeekday(nowLocal.weekday);
    final effectiveSleep = sleepSchedule.copyWith(
      isEnabled: settings.isSleepScheduleEnabled && sleepSchedule.isEnabled,
    );
    final sleepActive = effectiveSleep.isWithinSleepHours(nowLocal);
    final limitReached =
        settings.isDailyLimitEnabled && todayUsedSeconds >= todayLimitSeconds;

    if (!sleepActive && !limitReached) {
      return const RestrictionAllowed();
    }

    final nextAvailable = _computeNextAvailable(
      nowLocal: nowLocal,
      sleepActive: sleepActive,
      limitReached: limitReached,
      sleepSchedule: effectiveSleep,
    );

    return RestrictionBlocked(
      reason: sleepActive ? BlockReason.sleepHours : BlockReason.dailyLimitReached,
      usedSeconds: todayUsedSeconds,
      limitSeconds: todayLimitSeconds,
      isDailyLimitEnabled: settings.isDailyLimitEnabled,
      nextAvailableEpochMs: nextAvailable.millisecondsSinceEpoch,
    );
  }

  DateTime _computeNextAvailable({
    required DateTime nowLocal,
    required bool sleepActive,
    required bool limitReached,
    required SleepSchedule sleepSchedule,
  }) {
    final nextMidnight = DateTime(nowLocal.year, nowLocal.month, nowLocal.day)
        .add(const Duration(days: 1));

    DateTime candidate;
    if (sleepActive && limitReached) {
      final sleepEnd = sleepSchedule.nextEndDateTime(nowLocal);
      candidate = sleepEnd.isAfter(nextMidnight) ? sleepEnd : nextMidnight;
    } else if (sleepActive) {
      candidate = sleepSchedule.nextEndDateTime(nowLocal);
    } else {
      candidate = nextMidnight;
    }

    if (sleepSchedule.isEnabled && sleepSchedule.isWithinSleepHours(candidate)) {
      candidate = sleepSchedule.nextEndDateTime(candidate);
    }
    return candidate;
  }
}
