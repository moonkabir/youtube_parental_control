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
    int breakEndsAtEpochMs = 0,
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
    final breakActive =
        settings.isSessionLimitEnabled && breakEndsAtEpochMs > nowEpochMs;

    if (!sleepActive && !limitReached && !breakActive) {
      return const RestrictionAllowed();
    }

    final nextAvailable = _computeNextAvailable(
      nowLocal: nowLocal,
      sleepActive: sleepActive,
      limitReached: limitReached,
      breakActive: breakActive,
      breakEndsAtEpochMs: breakEndsAtEpochMs,
      sleepSchedule: effectiveSleep,
    );

    final reason = sleepActive
        ? BlockReason.sleepHours
        : (limitReached ? BlockReason.dailyLimitReached : BlockReason.sessionBreak);

    return RestrictionBlocked(
      reason: reason,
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
    required bool breakActive,
    required int breakEndsAtEpochMs,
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
    } else if (limitReached) {
      candidate = nextMidnight;
    } else {
      candidate = DateTime.fromMillisecondsSinceEpoch(breakEndsAtEpochMs);
    }

    if (breakActive) {
      final breakEnd = DateTime.fromMillisecondsSinceEpoch(breakEndsAtEpochMs);
      if (breakEnd.isAfter(candidate)) {
        candidate = breakEnd;
      }
    }

    if (sleepSchedule.isEnabled && sleepSchedule.isWithinSleepHours(candidate)) {
      candidate = sleepSchedule.nextEndDateTime(candidate);
    }
    return candidate;
  }
}
