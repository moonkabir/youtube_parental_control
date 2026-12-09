import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_parental_control/domain/models/parental_settings.dart';
import 'package:youtube_parental_control/domain/models/restriction_status.dart';
import 'package:youtube_parental_control/domain/models/sleep_schedule.dart';
import 'package:youtube_parental_control/domain/models/temporary_unlock.dart';
import 'package:youtube_parental_control/domain/usecases/evaluate_restriction_usecase.dart';

void main() {
  const useCase = EvaluateRestrictionUseCase();

  test('allows access when under daily limit and outside sleep hours', () {
    final now = DateTime(2026, 12, 7, 15, 0);
    final result = useCase.evaluate(
      nowLocal: now,
      todayUsedSeconds: 4 * 3600 + 30 * 60,
      settings: const ParentalSettings(defaultDailyLimitMinutes: 360),
      sleepSchedule: const SleepSchedule(startHour: 23, endHour: 7),
    );
    expect(result, isA<RestrictionAllowed>());
  });

  test('blocks when daily limit reached and advances next available past sleep hours', () {
    final now = DateTime(2026, 12, 7, 18, 0);
    final result = useCase.evaluate(
      nowLocal: now,
      todayUsedSeconds: 6 * 3600,
      settings: const ParentalSettings(defaultDailyLimitMinutes: 360),
      sleepSchedule: const SleepSchedule(startHour: 23, endHour: 7),
    );

    expect(result, isA<RestrictionBlocked>());
    final blocked = result as RestrictionBlocked;
    expect(blocked.reason, BlockReason.dailyLimitReached);
    final expectedNext = DateTime(2026, 12, 8, 7, 0).millisecondsSinceEpoch;
    expect(blocked.nextAvailableEpochMs, expectedNext);
  });

  test('respects per-day-of-week custom limit', () {
    // 2026-12-07 is Monday (weekday == 1)
    final now = DateTime(2026, 12, 7, 14, 0);
    final result = useCase.evaluate(
      nowLocal: now,
      todayUsedSeconds: 3600,
      settings: const ParentalSettings(
        defaultDailyLimitMinutes: 360,
        perDayLimits: {1: 60},
      ),
      sleepSchedule: const SleepSchedule(isEnabled: false),
    );

    expect(result, isA<RestrictionBlocked>());
    expect((result as RestrictionBlocked).reason, BlockReason.dailyLimitReached);
  });

  test('blocks during cross-midnight sleep hours before and after midnight', () {
    const schedule = SleepSchedule(startHour: 23, endHour: 7, isEnabled: true);
    final night = useCase.evaluate(
      nowLocal: DateTime(2026, 12, 7, 23, 15),
      todayUsedSeconds: 0,
      settings: const ParentalSettings(),
      sleepSchedule: schedule,
    );
    final morning = useCase.evaluate(
      nowLocal: DateTime(2026, 12, 8, 2, 30),
      todayUsedSeconds: 0,
      settings: const ParentalSettings(),
      sleepSchedule: schedule,
    );
    final wakeExact = useCase.evaluate(
      nowLocal: DateTime(2026, 12, 8, 7, 0),
      todayUsedSeconds: 0,
      settings: const ParentalSettings(),
      sleepSchedule: schedule,
    );

    expect(night, isA<RestrictionBlocked>());
    expect((night as RestrictionBlocked).reason, BlockReason.sleepHours);
    expect(morning, isA<RestrictionBlocked>());
    expect((morning as RestrictionBlocked).reason, BlockReason.sleepHours);
    expect(wakeExact, isA<RestrictionAllowed>());
  });

  test('temporary unlock overrides restrictions while active', () {
    final now = DateTime(2026, 12, 7, 23, 30);
    final nowMs = now.millisecondsSinceEpoch;
    final unlock = TemporaryUnlock(
      grantedAtEpochMs: nowMs - 5 * 60000,
      durationMinutes: 15,
      expiresAtEpochMs: nowMs + 10 * 60000,
    );

    final result = useCase.evaluate(
      nowLocal: now,
      todayUsedSeconds: 8 * 3600,
      settings: const ParentalSettings(),
      sleepSchedule: const SleepSchedule(startHour: 23, endHour: 7),
      temporaryUnlock: unlock,
    );

    expect(result, isA<RestrictionTemporaryUnlockActive>());
    expect((result as RestrictionTemporaryUnlockActive).remainingSeconds, 600);
  });

  test('blocks during mandatory continuous-watch break and unblocks after break ends', () {
    final now = DateTime(2026, 12, 7, 16, 0);
    final breakEndsMs = now.add(const Duration(minutes: 15)).millisecondsSinceEpoch;

    final duringBreak = useCase.evaluate(
      nowLocal: now,
      todayUsedSeconds: 2 * 3600,
      settings: const ParentalSettings(
        defaultDailyLimitMinutes: 360,
        isSessionLimitEnabled: true,
        maxSessionMinutes: 120,
        breakDurationMinutes: 15,
      ),
      sleepSchedule: const SleepSchedule(isEnabled: false),
      breakEndsAtEpochMs: breakEndsMs,
    );

    expect(duringBreak, isA<RestrictionBlocked>());
    final blocked = duringBreak as RestrictionBlocked;
    expect(blocked.reason, BlockReason.sessionBreak);
    expect(blocked.nextAvailableEpochMs, breakEndsMs);

    final afterBreak = useCase.evaluate(
      nowLocal: now.add(const Duration(minutes: 16)),
      todayUsedSeconds: 2 * 3600,
      settings: const ParentalSettings(
        defaultDailyLimitMinutes: 360,
        isSessionLimitEnabled: true,
        maxSessionMinutes: 120,
        breakDurationMinutes: 15,
      ),
      sleepSchedule: const SleepSchedule(isEnabled: false),
      breakEndsAtEpochMs: breakEndsMs,
    );

    expect(afterBreak, isA<RestrictionAllowed>());
  });
}
