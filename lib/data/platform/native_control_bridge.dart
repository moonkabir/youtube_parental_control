import 'dart:io';
import 'package:flutter/services.dart';
import 'package:youtube_parental_control/domain/models/parental_settings.dart';
import 'package:youtube_parental_control/domain/models/sleep_schedule.dart';
import 'package:youtube_parental_control/domain/models/temporary_unlock.dart';
import 'package:youtube_parental_control/domain/models/usage_models.dart';

class NativeUsageSnapshot {
  final int todayUsedSeconds;
  final Map<String, int> dailyTotalsByDateIso;
  final List<UsageSession> todaySessions;
  final int continuousWatchSeconds;
  final int breakEndsAtEpochMs;

  const NativeUsageSnapshot({
    required this.todayUsedSeconds,
    required this.dailyTotalsByDateIso,
    required this.todaySessions,
    this.continuousWatchSeconds = 0,
    this.breakEndsAtEpochMs = 0,
  });
}

class NativeControlBridge {
  static const _methodChannel = MethodChannel('com.parentalcontrol.youtube/control');
  static const _eventChannel = EventChannel('com.parentalcontrol.youtube/usage_events');

  Stream<int> get liveUsageEvents {
    return _eventChannel.receiveBroadcastStream().map((event) {
      if (event is int) return event;
      if (event is num) return event.toInt();
      return 0;
    });
  }

  Future<PermissionStatus> getPermissionStatus() async {
    try {
      final map = await _methodChannel.invokeMapMethod<String, dynamic>('getPermissionStatus');
      if (map == null) return PermissionStatus(isIos: Platform.isIOS);
      return PermissionStatus(
        usageAccessGranted: map['usageAccessGranted'] == true,
        accessibilityEnabled: map['accessibilityEnabled'] == true,
        notificationsGranted: map['notificationsGranted'] == true,
        batteryOptimizationIgnored: map['batteryOptimizationIgnored'] == true,
        familyControlsAuthorized: map['familyControlsAuthorized'] == true,
        youtubeAppSelectedOnIos: map['youtubeAppSelectedOnIos'] == true,
        isIos: map['isIos'] == true || Platform.isIOS,
      );
    } on PlatformException {
      return PermissionStatus(isIos: Platform.isIOS);
    } on MissingPluginException {
      return PermissionStatus(isIos: Platform.isIOS);
    }
  }

  Future<void> openUsageAccessSettings() async {
    await _invokeSafe('openUsageAccessSettings');
  }

  Future<void> openAccessibilitySettings() async {
    await _invokeSafe('openAccessibilitySettings');
  }

  Future<void> openAppDetailsSettings() async {
    await _invokeSafe('openAppDetailsSettings');
  }

  Future<void> requestNotificationPermission() async {
    await _invokeSafe('requestNotificationPermission');
  }

  Future<void> openBatteryOptimizationSettings() async {
    await _invokeSafe('openBatteryOptimizationSettings');
  }

  Future<bool> requestIosFamilyControlsAuth() async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('requestIosFamilyControlsAuth');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> presentIosYouTubePicker() async {
    try {
      final res = await _methodChannel.invokeMethod<bool>('presentIosYouTubePicker');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncPolicy({
    required ParentalSettings settings,
    required SleepSchedule sleepSchedule,
    TemporaryUnlock? temporaryUnlock,
  }) async {
    await _invokeSafe('syncPolicy', {
      'isDailyLimitEnabled': settings.isDailyLimitEnabled,
      'defaultDailyLimitMinutes': settings.defaultDailyLimitMinutes,
      'perDayLimitsSerialized':
          ParentalSettings.serializePerDayLimits(settings.perDayLimits),
      'isSleepScheduleEnabled': settings.isSleepScheduleEnabled,
      'isPinEnabled': settings.isPinEnabled,
      'stealthModeEnabled': settings.stealthModeEnabled,
      'isSessionLimitEnabled': settings.isSessionLimitEnabled,
      'maxSessionMinutes': settings.maxSessionMinutes,
      'breakDurationMinutes': settings.breakDurationMinutes,
      'sleepStartHour': sleepSchedule.startHour,
      'sleepStartMinute': sleepSchedule.startMinute,
      'sleepEndHour': sleepSchedule.endHour,
      'sleepEndMinute': sleepSchedule.endMinute,
      'sleepEnabled': sleepSchedule.isEnabled,
      'tempUnlockGrantedAtMs': temporaryUnlock?.grantedAtEpochMs ?? 0,
      'tempUnlockExpiresAtMs': temporaryUnlock?.expiresAtEpochMs ?? 0,
      'tempUnlockDurationMinutes': temporaryUnlock?.durationMinutes ?? 0,
      'tempUnlockRevoked': temporaryUnlock?.isRevoked ?? true,
    });
  }

  Future<NativeUsageSnapshot?> fetchUsageSnapshot() async {
    try {
      final map = await _methodChannel.invokeMapMethod<String, dynamic>('fetchUsageSnapshot');
      if (map == null) return null;

      final rawDaily = (map['dailyTotals'] as Map?) ?? {};
      final dailyTotals = <String, int>{};
      rawDaily.forEach((key, value) {
        if (key is String && value is num) {
          dailyTotals[key] = value.toInt();
        }
      });

      final rawSessions = (map['todaySessions'] as List?) ?? [];
      final sessions = <UsageSession>[];
      var idx = 0;
      for (final item in rawSessions) {
        if (item is Map) {
          sessions.add(
            UsageSession(
              id: ++idx,
              dateIso: item['dateIso']?.toString() ?? '',
              startEpochMs: (item['startEpochMs'] as num?)?.toInt() ?? 0,
              endEpochMs: (item['endEpochMs'] as num?)?.toInt() ?? 0,
              durationSeconds: (item['durationSeconds'] as num?)?.toInt() ?? 0,
              source: item['source']?.toString() ?? 'NATIVE',
            ),
          );
        }
      }

      return NativeUsageSnapshot(
        todayUsedSeconds: (map['todayUsedSeconds'] as num?)?.toInt() ?? 0,
        dailyTotalsByDateIso: dailyTotals,
        todaySessions: sessions,
        continuousWatchSeconds:
            (map['continuousWatchSeconds'] as num?)?.toInt() ?? 0,
        breakEndsAtEpochMs:
            (map['breakEndsAtEpochMs'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> resetNativeTodayUsage() async {
    await _invokeSafe('resetTodayUsage');
  }

  Future<void> resetNativeAllUsage() async {
    await _invokeSafe('resetAllUsage');
  }

  Future<void> syncPinStatusToNative(bool isPinEnabled) async {
    await _invokeSafe('setPinEnabledFlag', {'isPinEnabled': isPinEnabled});
  }

  Future<void> _invokeSafe(String method, [dynamic args]) async {
    try {
      await _methodChannel.invokeMethod(method, args);
    } on PlatformException {
      // Handled gracefully when running in environments without native hook
    } on MissingPluginException {
      // Handled gracefully in unit/widget tests
    }
  }
}
