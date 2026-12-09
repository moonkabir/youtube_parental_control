import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_parental_control/core/utils/time_formatter.dart';
import 'package:youtube_parental_control/data/local/app_database.dart';
import 'package:youtube_parental_control/data/platform/native_control_bridge.dart';
import 'package:youtube_parental_control/data/security/pin_security_service.dart';
import 'package:youtube_parental_control/domain/models/parental_settings.dart';
import 'package:youtube_parental_control/domain/models/restriction_status.dart';
import 'package:youtube_parental_control/domain/models/sleep_schedule.dart';
import 'package:youtube_parental_control/domain/models/temporary_unlock.dart';
import 'package:youtube_parental_control/domain/models/usage_models.dart';
import 'package:youtube_parental_control/domain/usecases/evaluate_restriction_usecase.dart';

class AppController extends ChangeNotifier {
  static const _keyOnboardingDone = 'onboarding_completed';
  static const _keyThemeMode = 'theme_mode';
  static const _keyStealthMode = 'stealth_mode_enabled';
  static const _keySessionLimitEnabled = 'session_limit_enabled';
  static const _keyMaxSessionMinutes = 'max_session_minutes';
  static const _keyBreakDurationMinutes = 'break_duration_minutes';

  final AppDatabase _db;
  final PinSecurityService _pinService;
  final NativeControlBridge _bridge;
  final EvaluateRestrictionUseCase _evaluator;

  bool _isInitialized = false;
  bool _onboardingCompleted = false;
  ThemeMode _themeMode = ThemeMode.system;

  ParentalSettings _settings = const ParentalSettings();
  SleepSchedule _sleepSchedule = const SleepSchedule();
  TemporaryUnlock? _activeUnlock;
  PermissionStatus _permissionStatus = const PermissionStatus();

  DailyUsageSummary _todaySummary = DailyUsageSummary(
    dateIso: TimeFormatter.formatDateIso(DateTime.now()),
    usedSeconds: 0,
    limitSeconds: 360 * 60,
    isLimitEnabled: true,
  );
  List<DailyUsageSummary> _weeklyUsage = const [];
  List<DailyUsageSummary> _monthlyUsage = const [];
  List<DailyUsageSummary> _topUsedDays = const [];
  List<UsageSession> _todaySessions = const [];
  RestrictionStatus _restrictionStatus = const RestrictionAllowed();
  int _continuousWatchSeconds = 0;
  int _breakEndsAtEpochMs = 0;

  StreamSubscription<int>? _usageSub;
  Timer? _refreshTimer;

  AppController({
    AppDatabase? database,
    PinSecurityService? pinService,
    NativeControlBridge? bridge,
    EvaluateRestrictionUseCase? evaluator,
  })  : _db = database ?? AppDatabase(),
        _pinService = pinService ?? PinSecurityService(),
        _bridge = bridge ?? NativeControlBridge(),
        _evaluator = evaluator ?? const EvaluateRestrictionUseCase();

  bool get isInitialized => _isInitialized;
  bool get onboardingCompleted => _onboardingCompleted;
  ThemeMode get themeMode => _themeMode;
  ParentalSettings get settings => _settings;
  SleepSchedule get sleepSchedule => _sleepSchedule;
  TemporaryUnlock? get activeUnlock => _activeUnlock;
  PermissionStatus get permissionStatus => _permissionStatus;
  DailyUsageSummary get todaySummary => _todaySummary;
  List<DailyUsageSummary> get weeklyUsage => _weeklyUsage;
  List<DailyUsageSummary> get monthlyUsage => _monthlyUsage;
  List<DailyUsageSummary> get topUsedDays => _topUsedDays;
  List<UsageSession> get todaySessions => _todaySessions;
  RestrictionStatus get restrictionStatus => _restrictionStatus;
  int get continuousWatchSeconds => _continuousWatchSeconds;
  int get breakEndsAtEpochMs => _breakEndsAtEpochMs;
  NativeControlBridge get bridge => _bridge;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _onboardingCompleted = prefs.getBool(_keyOnboardingDone) ?? false;
    final themeStr = prefs.getString(_keyThemeMode) ?? 'system';
    _themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeStr,
      orElse: () => ThemeMode.system,
    );

    await reloadAll();

    _usageSub?.cancel();
    _usageSub = _bridge.liveUsageEvents.listen((_) {
      reloadAll();
    });

    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      reloadAll();
    });

    _isInitialized = true;
    notifyListeners();
  }

  Future<void> reloadAll() async {
    final now = DateTime.now();
    final todayIso = TimeFormatter.formatDateIso(now);

    final prefs = await SharedPreferences.getInstance();
    final stealthEnabled = prefs.getBool(_keyStealthMode) ?? true;
    final sessionLimitEnabled = prefs.getBool(_keySessionLimitEnabled) ?? true;
    final maxSessionMinutes = (prefs.getInt(_keyMaxSessionMinutes) ??
            ParentalSettings.defaultMaxSessionMinutes)
        .clamp(
      ParentalSettings.minSessionMinutes,
      ParentalSettings.maxSessionMinutesLimit,
    );
    final breakMinutes = (prefs.getInt(_keyBreakDurationMinutes) ??
            ParentalSettings.defaultBreakMinutes)
        .clamp(
      ParentalSettings.minBreakMinutes,
      ParentalSettings.maxBreakMinutes,
    );
    final pinConfigured = await _pinService.hasPinConfigured();
    var loadedSettings = await _db.getParentalSettings();
    loadedSettings = loadedSettings.copyWith(
      stealthModeEnabled: stealthEnabled,
      isSessionLimitEnabled: sessionLimitEnabled,
      maxSessionMinutes: maxSessionMinutes,
      breakDurationMinutes: breakMinutes,
    );
    if (loadedSettings.isPinEnabled != pinConfigured) {
      loadedSettings = loadedSettings.copyWith(isPinEnabled: pinConfigured);
      await _db.saveParentalSettings(loadedSettings);
    }

    _settings = loadedSettings;
    _sleepSchedule = await _db.getSleepSchedule();
    _activeUnlock = await _db.getActiveTemporaryUnlock();
    _permissionStatus = await _bridge.getPermissionStatus();

    // Pull authoritative native usage if available (Android Background/Accessibility)
    final nativeSnap = await _bridge.fetchUsageSnapshot();
    if (nativeSnap != null) {
      _continuousWatchSeconds = nativeSnap.continuousWatchSeconds;
      _breakEndsAtEpochMs = nativeSnap.breakEndsAtEpochMs;
      for (final entry in nativeSnap.dailyTotalsByDateIso.entries) {
        final dt = DateTime.tryParse(entry.key) ?? now;
        await _db.upsertDailyUsage(
          dateIso: entry.key,
          usedSeconds: entry.value,
          limitSecondsSnapshot: _settings.limitSecondsForWeekday(dt.weekday),
          lastAccountedEpochMs: now.millisecondsSinceEpoch,
        );
      }
      if (nativeSnap.todaySessions.isNotEmpty) {
        await _db.replaceSessionsForDate(todayIso, nativeSnap.todaySessions);
      }
    }

    _todaySummary = await _db.getDailyUsage(todayIso, _settings);
    _weeklyUsage = await _db.getUsageRange(
      start: now.subtract(const Duration(days: 6)),
      end: now,
      settings: _settings,
    );
    _monthlyUsage = await _db.getUsageRange(
      start: now.subtract(const Duration(days: 29)),
      end: now,
      settings: _settings,
    );
    _topUsedDays = await _db.getTopUsedDays(5, _settings);
    _todaySessions = await _db.getSessionsForDate(todayIso);

    _restrictionStatus = _evaluator.evaluate(
      nowLocal: now,
      todayUsedSeconds: _todaySummary.usedSeconds,
      settings: _settings,
      sleepSchedule: _sleepSchedule,
      temporaryUnlock: _activeUnlock,
      breakEndsAtEpochMs: _breakEndsAtEpochMs,
    );

    await _bridge.syncPolicy(
      settings: _settings,
      sleepSchedule: _sleepSchedule,
      temporaryUnlock: _activeUnlock,
    );

    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyOnboardingDone, true);
    _onboardingCompleted = true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, mode.name);
    _themeMode = mode;
    notifyListeners();
  }

  Future<void> setStealthModeEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyStealthMode, enabled);
    _settings = _settings.copyWith(stealthModeEnabled: enabled);
    await reloadAll();
  }

  Future<void> setSessionLimitEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySessionLimitEnabled, enabled);
    _settings = _settings.copyWith(isSessionLimitEnabled: enabled);
    await reloadAll();
  }

  Future<void> setMaxSessionMinutes(int minutes) async {
    final clamped = minutes.clamp(
      ParentalSettings.minSessionMinutes,
      ParentalSettings.maxSessionMinutesLimit,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyMaxSessionMinutes, clamped);
    _settings = _settings.copyWith(maxSessionMinutes: clamped);
    await reloadAll();
  }

  Future<void> setBreakDurationMinutes(int minutes) async {
    final clamped = minutes.clamp(
      ParentalSettings.minBreakMinutes,
      ParentalSettings.maxBreakMinutes,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyBreakDurationMinutes, clamped);
    _settings = _settings.copyWith(breakDurationMinutes: clamped);
    await reloadAll();
  }

  Future<void> setDailyLimitEnabled(bool enabled) async {
    _settings = _settings.copyWith(isDailyLimitEnabled: enabled);
    await _db.saveParentalSettings(_settings);
    await reloadAll();
  }

  Future<void> setDefaultDailyLimitMinutes(int minutes) async {
    final clamped = minutes.clamp(
      ParentalSettings.minLimitMinutes,
      ParentalSettings.maxLimitMinutes,
    );
    _settings = _settings.copyWith(defaultDailyLimitMinutes: clamped);
    await _db.saveParentalSettings(_settings);
    await reloadAll();
  }

  Future<void> setDayCustomLimit(int weekday, int? minutes) async {
    final updatedMap = Map<int, int>.from(_settings.perDayLimits);
    if (minutes == null) {
      updatedMap.remove(weekday);
    } else {
      updatedMap[weekday] = minutes.clamp(
        ParentalSettings.minLimitMinutes,
        ParentalSettings.maxLimitMinutes,
      );
    }
    _settings = _settings.copyWith(perDayLimits: updatedMap);
    await _db.saveParentalSettings(_settings);
    await reloadAll();
  }

  Future<void> setSleepEnabled(bool enabled) async {
    _sleepSchedule = _sleepSchedule.copyWith(isEnabled: enabled);
    _settings = _settings.copyWith(isSleepScheduleEnabled: enabled);
    await _db.saveSleepSchedule(_sleepSchedule);
    await _db.saveParentalSettings(_settings);
    await reloadAll();
  }

  Future<void> updateSleepTimes({
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
  }) async {
    _sleepSchedule = _sleepSchedule.copyWith(
      startHour: startHour,
      startMinute: startMinute,
      endHour: endHour,
      endMinute: endMinute,
    );
    await _db.saveSleepSchedule(_sleepSchedule);
    await reloadAll();
  }

  Future<void> grantTemporaryUnlock(UnlockDuration duration) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final unlock = TemporaryUnlock(
      grantedAtEpochMs: nowMs,
      durationMinutes: duration.minutes,
      expiresAtEpochMs: nowMs + duration.minutes * 60000,
    );
    _activeUnlock = await _db.insertTemporaryUnlock(unlock);
    await reloadAll();
  }

  Future<void> revokeTemporaryUnlock() async {
    await _db.revokeAllTemporaryUnlocks();
    _activeUnlock = null;
    await reloadAll();
  }

  Future<void> resetTodayUsage() async {
    final todayIso = TimeFormatter.formatDateIso(DateTime.now());
    await _db.resetTodayUsage(todayIso);
    await _bridge.resetNativeTodayUsage();
    await reloadAll();
  }

  Future<void> resetAllUsage() async {
    await _db.resetAllUsage();
    await _bridge.resetNativeAllUsage();
    await reloadAll();
  }

  Future<PinVerificationResult> verifyPin(String pin) async {
    return _pinService.verifyPin(pin);
  }

  Future<String?> saveOrChangePin({
    required String currentPin,
    required String newPin,
    required String confirmPin,
  }) async {
    if (!PinSecurityService.isValidPinFormat(newPin)) {
      return 'New PIN must be 4 to 6 digits.';
    }
    if (newPin != confirmPin) {
      return 'New PINs do not match.';
    }
    if (await _pinService.hasPinConfigured()) {
      final check = await _pinService.verifyPin(currentPin);
      if (check is PinIncorrect) {
        return 'Current PIN is incorrect (${check.remainingAttempts} attempts left).';
      }
      if (check is PinLockedOut) {
        return 'Too many attempts. Try again in ${check.remainingSeconds}s.';
      }
    }
    await _pinService.setPin(newPin);
    _settings = _settings.copyWith(isPinEnabled: true);
    await _db.saveParentalSettings(_settings);
    await _bridge.syncPinStatusToNative(true);
    await reloadAll();
    return null;
  }

  Future<String?> disablePin(String currentPin) async {
    final res = await _pinService.clearPin(currentPin);
    if (res is PinIncorrect) {
      return 'Incorrect PIN (${res.remainingAttempts} attempts left).';
    }
    if (res is PinLockedOut) {
      return 'Locked out for ${res.remainingSeconds}s.';
    }
    _settings = _settings.copyWith(isPinEnabled: false);
    await _db.saveParentalSettings(_settings);
    await _bridge.syncPinStatusToNative(false);
    await reloadAll();
    return null;
  }

  @override
  void dispose() {
    _usageSub?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }
}
