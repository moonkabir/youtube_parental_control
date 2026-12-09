package com.parentalcontrol.youtube

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.ZonedDateTime

enum class NativeBlockReason {
    DAILY_LIMIT_REACHED,
    SLEEP_HOURS,
    SESSION_BREAK
}

sealed class NativeRestrictionStatus {
    data object Allowed : NativeRestrictionStatus()
    data class TemporaryUnlockActive(val remainingSeconds: Long) : NativeRestrictionStatus()
    data class Blocked(
        val reason: NativeBlockReason,
        val usedSeconds: Long,
        val limitSeconds: Long,
        val isDailyLimitEnabled: Boolean,
        val nextAvailableEpochMs: Long
    ) : NativeRestrictionStatus()
}

class NativeControlStore(context: Context) {

    private val prefs: SharedPreferences = context.applicationContext.getSharedPreferences(
        "yt_parental_native_store",
        Context.MODE_PRIVATE
    )

    @Synchronized
    fun syncPolicyFromFlutter(args: Map<String, Any?>) {
        prefs.edit()
            .putBoolean(KEY_DAILY_LIMIT_ENABLED, args["isDailyLimitEnabled"] as? Boolean ?: true)
            .putInt(KEY_DEFAULT_LIMIT_MINUTES, (args["defaultDailyLimitMinutes"] as? Number)?.toInt() ?: 360)
            .putString(KEY_PER_DAY_LIMITS, args["perDayLimitsSerialized"] as? String ?: "")
            .putBoolean(KEY_SLEEP_POLICY_ENABLED, args["isSleepScheduleEnabled"] as? Boolean ?: true)
            .putBoolean(KEY_PIN_ENABLED, args["isPinEnabled"] as? Boolean ?: false)
            .putBoolean(KEY_STEALTH_MODE_ENABLED, args["stealthModeEnabled"] as? Boolean ?: true)
            .putBoolean(KEY_SESSION_LIMIT_ENABLED, args["isSessionLimitEnabled"] as? Boolean ?: true)
            .putInt(KEY_MAX_SESSION_MINUTES, ((args["maxSessionMinutes"] as? Number)?.toInt() ?: 120).coerceIn(15, 240))
            .putInt(KEY_BREAK_DURATION_MINUTES, ((args["breakDurationMinutes"] as? Number)?.toInt() ?: 15).coerceIn(5, 60))
            .putInt(KEY_SLEEP_START_H, (args["sleepStartHour"] as? Number)?.toInt() ?: 23)
            .putInt(KEY_SLEEP_START_M, (args["sleepStartMinute"] as? Number)?.toInt() ?: 0)
            .putInt(KEY_SLEEP_END_H, (args["sleepEndHour"] as? Number)?.toInt() ?: 7)
            .putInt(KEY_SLEEP_END_M, (args["sleepEndMinute"] as? Number)?.toInt() ?: 0)
            .putBoolean(KEY_SLEEP_ENABLED, args["sleepEnabled"] as? Boolean ?: true)
            .putLong(KEY_TEMP_GRANTED_MS, (args["tempUnlockGrantedAtMs"] as? Number)?.toLong() ?: 0L)
            .putLong(KEY_TEMP_EXPIRES_MS, (args["tempUnlockExpiresAtMs"] as? Number)?.toLong() ?: 0L)
            .putBoolean(KEY_TEMP_REVOKED, args["tempUnlockRevoked"] as? Boolean ?: true)
            .apply()
    }

    @Synchronized
    fun setPinEnabledFlag(enabled: Boolean) {
        prefs.edit().putBoolean(KEY_PIN_ENABLED, enabled).apply()
    }

    @Synchronized
    fun isStealthModeEnabled(): Boolean {
        return prefs.getBoolean(KEY_STEALTH_MODE_ENABLED, true)
    }

    @Synchronized
    fun getTodayUsedSeconds(dateIso: String = LocalDate.now().toString()): Long {
        val totals = readDailyTotalsJson()
        return totals.optLong(dateIso, 0L)
    }

    @Synchronized
    fun getLastAccountedEpochMs(dateIso: String): Long {
        return prefs.getLong("${KEY_LAST_ACCOUNTED_PREFIX}$dateIso", 0L)
    }

    @Synchronized
    fun addForegroundUsage(
        dateIso: String,
        deltaSeconds: Long,
        sessionStartEpochMs: Long,
        sessionEndEpochMs: Long,
        source: String
    ) {
        if (deltaSeconds <= 0L) return
        val lastAccounted = getLastAccountedEpochMs(dateIso)
        if (sessionEndEpochMs <= lastAccounted) return

        val totals = readDailyTotalsJson()
        val updatedTotal = totals.optLong(dateIso, 0L) + deltaSeconds
        totals.put(dateIso, updatedTotal)

        val sessions = readSessionsJson(dateIso)
        sessions.put(
            JSONObject().apply {
                put("dateIso", dateIso)
                put("startEpochMs", sessionStartEpochMs)
                put("endEpochMs", sessionEndEpochMs)
                put("durationSeconds", deltaSeconds)
                put("source", source)
            }
        )

        val editor = prefs.edit()
            .putString(KEY_DAILY_TOTALS_JSON, totals.toString())
            .putString("${KEY_SESSIONS_PREFIX}$dateIso", sessions.toString())
            .putLong("${KEY_LAST_ACCOUNTED_PREFIX}$dateIso", sessionEndEpochMs)

        val breakActive = prefs.getLong(KEY_BREAK_ENDS_EPOCH_MS, 0L) > sessionEndEpochMs
        if (!breakActive && source == "ACCESSIBILITY_SESSION" && prefs.getBoolean(KEY_SESSION_LIMIT_ENABLED, true)) {
            val updatedContinuous = prefs.getLong(KEY_CONTINUOUS_WATCH_SEC, 0L) + deltaSeconds
            editor.putLong(KEY_CONTINUOUS_WATCH_SEC, updatedContinuous)
        }
        editor.apply()
    }

    @Synchronized
    fun onYouTubeSessionStarted(nowEpochMs: Long = System.currentTimeMillis()) {
        val breakEnds = prefs.getLong(KEY_BREAK_ENDS_EPOCH_MS, 0L)
        if (breakEnds > 0L && nowEpochMs >= breakEnds) {
            prefs.edit()
                .putLong(KEY_BREAK_ENDS_EPOCH_MS, 0L)
                .putLong(KEY_CONTINUOUS_WATCH_SEC, 0L)
                .putLong(KEY_LAST_WATCH_ENDED_MS, 0L)
                .apply()
            return
        }

        val lastEnded = prefs.getLong(KEY_LAST_WATCH_ENDED_MS, 0L)
        val breakMs = prefs.getInt(KEY_BREAK_DURATION_MINUTES, 15).coerceIn(5, 60) * 60_000L
        if (lastEnded > 0L && (nowEpochMs - lastEnded) >= breakMs) {
            prefs.edit()
                .putLong(KEY_CONTINUOUS_WATCH_SEC, 0L)
                .putLong(KEY_LAST_WATCH_ENDED_MS, 0L)
                .apply()
        }
    }

    @Synchronized
    fun onYouTubeSessionStopped(nowEpochMs: Long = System.currentTimeMillis()) {
        prefs.edit().putLong(KEY_LAST_WATCH_ENDED_MS, nowEpochMs).apply()
    }

    @Synchronized
    fun ensureDateInitialized(dateIso: String) {
        val totals = readDailyTotalsJson()
        if (!totals.has(dateIso)) {
            totals.put(dateIso, 0L)
            prefs.edit().putString(KEY_DAILY_TOTALS_JSON, totals.toString()).apply()
        }
    }

    @Synchronized
    fun resetTodayUsage(dateIso: String = LocalDate.now().toString()) {
        val totals = readDailyTotalsJson()
        totals.put(dateIso, 0L)
        prefs.edit()
            .putString(KEY_DAILY_TOTALS_JSON, totals.toString())
            .remove("${KEY_SESSIONS_PREFIX}$dateIso")
            .putLong("${KEY_LAST_ACCOUNTED_PREFIX}$dateIso", System.currentTimeMillis())
            .putLong(KEY_CONTINUOUS_WATCH_SEC, 0L)
            .putLong(KEY_LAST_WATCH_ENDED_MS, 0L)
            .putLong(KEY_BREAK_ENDS_EPOCH_MS, 0L)
            .apply()
    }

    @Synchronized
    fun resetAllUsage() {
        val editor = prefs.edit()
        prefs.all.keys
            .filter { it.startsWith(KEY_SESSIONS_PREFIX) || it.startsWith(KEY_LAST_ACCOUNTED_PREFIX) }
            .forEach { editor.remove(it) }
        editor.remove(KEY_DAILY_TOTALS_JSON)
            .putLong(KEY_CONTINUOUS_WATCH_SEC, 0L)
            .putLong(KEY_LAST_WATCH_ENDED_MS, 0L)
            .putLong(KEY_BREAK_ENDS_EPOCH_MS, 0L)
            .apply()
    }

    @Synchronized
    fun exportUsageSnapshotForFlutter(): Map<String, Any> {
        val todayIso = LocalDate.now().toString()
        val totalsObj = readDailyTotalsJson()
        val totalsMap = mutableMapOf<String, Long>()
        totalsObj.keys().forEach { k -> totalsMap[k] = totalsObj.optLong(k, 0L) }

        val sessionsArr = readSessionsJson(todayIso)
        val sessionsList = mutableListOf<Map<String, Any>>()
        for (i in 0 until sessionsArr.length()) {
            val item = sessionsArr.optJSONObject(i) ?: continue
            sessionsList.add(
                mapOf(
                    "dateIso" to item.optString("dateIso", todayIso),
                    "startEpochMs" to item.optLong("startEpochMs", 0L),
                    "endEpochMs" to item.optLong("endEpochMs", 0L),
                    "durationSeconds" to item.optLong("durationSeconds", 0L),
                    "source" to item.optString("source", "NATIVE")
                )
            )
        }

        val nowMs = System.currentTimeMillis()
        val effectiveContinuous = getEffectiveContinuousWatchSeconds(nowMs)
        val rawBreakEnds = prefs.getLong(KEY_BREAK_ENDS_EPOCH_MS, 0L)
        val activeBreakEnds = if (rawBreakEnds > nowMs) rawBreakEnds else 0L

        return mapOf(
            "todayUsedSeconds" to totalsObj.optLong(todayIso, 0L),
            "dailyTotals" to totalsMap,
            "todaySessions" to sessionsList,
            "continuousWatchSeconds" to effectiveContinuous,
            "breakEndsAtEpochMs" to activeBreakEnds
        )
    }

    @Synchronized
    fun evaluateRestriction(
        now: ZonedDateTime = ZonedDateTime.now(),
        pendingSeconds: Long = 0L
    ): NativeRestrictionStatus {
        val nowEpochMs = now.toInstant().toEpochMilli()

        // 1. Temporary unlock check
        val tempRevoked = prefs.getBoolean(KEY_TEMP_REVOKED, true)
        val tempGranted = prefs.getLong(KEY_TEMP_GRANTED_MS, 0L)
        val tempExpires = prefs.getLong(KEY_TEMP_EXPIRES_MS, 0L)
        if (!tempRevoked && nowEpochMs in tempGranted until tempExpires) {
            return NativeRestrictionStatus.TemporaryUnlockActive((tempExpires - nowEpochMs) / 1000L)
        }

        val todayIso = now.toLocalDate().toString()
        val usedSeconds = getTodayUsedSeconds(todayIso) + pendingSeconds
        val isLimitEnabled = prefs.getBoolean(KEY_DAILY_LIMIT_ENABLED, true)
        val limitMinutes = limitMinutesForWeekday(now.dayOfWeek.value)
        val limitSeconds = limitMinutes * 60L

        val sessionLimitEnabled = prefs.getBoolean(KEY_SESSION_LIMIT_ENABLED, true)
        val maxSessionSec = prefs.getInt(KEY_MAX_SESSION_MINUTES, 120).coerceIn(15, 240) * 60L
        val breakDurationMs = prefs.getInt(KEY_BREAK_DURATION_MINUTES, 15).coerceIn(5, 60) * 60_000L

        var breakEndsAtMs = prefs.getLong(KEY_BREAK_ENDS_EPOCH_MS, 0L)
        if (breakEndsAtMs > 0L && nowEpochMs >= breakEndsAtMs) {
            breakEndsAtMs = 0L
            prefs.edit()
                .putLong(KEY_BREAK_ENDS_EPOCH_MS, 0L)
                .putLong(KEY_CONTINUOUS_WATCH_SEC, 0L)
                .apply()
        }

        val effectiveContinuous = getEffectiveContinuousWatchSeconds(nowEpochMs) + pendingSeconds
        if (sessionLimitEnabled && breakEndsAtMs == 0L && effectiveContinuous >= maxSessionSec) {
            breakEndsAtMs = nowEpochMs + breakDurationMs
            prefs.edit()
                .putLong(KEY_BREAK_ENDS_EPOCH_MS, breakEndsAtMs)
                .putLong(KEY_CONTINUOUS_WATCH_SEC, 0L)
                .apply()
        }

        val sleepPolicyEnabled = prefs.getBoolean(KEY_SLEEP_POLICY_ENABLED, true) &&
            prefs.getBoolean(KEY_SLEEP_ENABLED, true)
        val sleepStart = LocalTime.of(
            prefs.getInt(KEY_SLEEP_START_H, 23).coerceIn(0, 23),
            prefs.getInt(KEY_SLEEP_START_M, 0).coerceIn(0, 59)
        )
        val sleepEnd = LocalTime.of(
            prefs.getInt(KEY_SLEEP_END_H, 7).coerceIn(0, 23),
            prefs.getInt(KEY_SLEEP_END_M, 0).coerceIn(0, 59)
        )

        val sleepActive = sleepPolicyEnabled && isWithinWindow(now.toLocalTime(), sleepStart, sleepEnd)
        val limitReached = isLimitEnabled && usedSeconds >= limitSeconds
        val breakActive = sessionLimitEnabled && breakEndsAtMs > nowEpochMs

        if (!sleepActive && !limitReached && !breakActive) {
            return NativeRestrictionStatus.Allowed
        }

        val nextMidnight = now.toLocalDate().plusDays(1).atStartOfDay(now.zone)
        var candidate = when {
            sleepActive && limitReached -> {
                val sleepEndDt = nextEndDateTime(now, sleepEnd)
                if (sleepEndDt.isAfter(nextMidnight)) sleepEndDt else nextMidnight
            }
            sleepActive -> nextEndDateTime(now, sleepEnd)
            limitReached -> nextMidnight
            else -> ZonedDateTime.ofInstant(Instant.ofEpochMilli(breakEndsAtMs), now.zone)
        }
        if (breakActive) {
            val breakEndDt = ZonedDateTime.ofInstant(Instant.ofEpochMilli(breakEndsAtMs), now.zone)
            if (breakEndDt.isAfter(candidate)) {
                candidate = breakEndDt
            }
        }
        if (sleepPolicyEnabled && isWithinWindow(candidate.toLocalTime(), sleepStart, sleepEnd)) {
            candidate = nextEndDateTime(candidate, sleepEnd)
        }

        val reason = when {
            sleepActive -> NativeBlockReason.SLEEP_HOURS
            limitReached -> NativeBlockReason.DAILY_LIMIT_REACHED
            else -> NativeBlockReason.SESSION_BREAK
        }

        return NativeRestrictionStatus.Blocked(
            reason = reason,
            usedSeconds = usedSeconds,
            limitSeconds = limitSeconds,
            isDailyLimitEnabled = isLimitEnabled,
            nextAvailableEpochMs = candidate.toInstant().toEpochMilli()
        )
    }

    private fun getEffectiveContinuousWatchSeconds(nowEpochMs: Long): Long {
        val lastEnded = prefs.getLong(KEY_LAST_WATCH_ENDED_MS, 0L)
        val breakMs = prefs.getInt(KEY_BREAK_DURATION_MINUTES, 15).coerceIn(5, 60) * 60_000L
        if (lastEnded > 0L && (nowEpochMs - lastEnded) >= breakMs) {
            return 0L
        }
        return prefs.getLong(KEY_CONTINUOUS_WATCH_SEC, 0L)
    }

    private fun limitMinutesForWeekday(weekday: Int): Int {
        val defaultMins = prefs.getInt(KEY_DEFAULT_LIMIT_MINUTES, 360).coerceIn(15, 720)
        val serialized = prefs.getString(KEY_PER_DAY_LIMITS, "") ?: ""
        if (serialized.isBlank()) return defaultMins
        serialized.split(",").forEach { token ->
            val parts = token.split("=")
            if (parts.size == 2 && parts[0].trim().toIntOrNull() == weekday) {
                return parts[1].trim().toIntOrNull()?.coerceIn(15, 720) ?: defaultMins
            }
        }
        return defaultMins
    }

    private fun isWithinWindow(time: LocalTime, start: LocalTime, end: LocalTime): Boolean {
        if (start == end) return false
        return if (start < end) {
            !time.isBefore(start) && time.isBefore(end)
        } else {
            !time.isBefore(start) || time.isBefore(end)
        }
    }

    private fun nextEndDateTime(now: ZonedDateTime, end: LocalTime): ZonedDateTime {
        val todayEnd = now.toLocalDate().atTime(end).atZone(now.zone)
        return if (now.toLocalTime().isBefore(end)) todayEnd else todayEnd.plusDays(1)
    }

    private fun readDailyTotalsJson(): JSONObject {
        val raw = prefs.getString(KEY_DAILY_TOTALS_JSON, null) ?: return JSONObject()
        return runCatching { JSONObject(raw) }.getOrElse { JSONObject() }
    }

    private fun readSessionsJson(dateIso: String): JSONArray {
        val raw = prefs.getString("${KEY_SESSIONS_PREFIX}$dateIso", null) ?: return JSONArray()
        return runCatching { JSONArray(raw) }.getOrElse { JSONArray() }
    }

    companion object {
        private const val KEY_DAILY_LIMIT_ENABLED = "daily_limit_enabled"
        private const val KEY_DEFAULT_LIMIT_MINUTES = "default_limit_minutes"
        private const val KEY_PER_DAY_LIMITS = "per_day_limits"
        private const val KEY_SLEEP_POLICY_ENABLED = "sleep_policy_enabled"
        private const val KEY_PIN_ENABLED = "pin_enabled"
        private const val KEY_STEALTH_MODE_ENABLED = "stealth_mode_enabled"
        private const val KEY_SESSION_LIMIT_ENABLED = "session_limit_enabled"
        private const val KEY_MAX_SESSION_MINUTES = "max_session_minutes"
        private const val KEY_BREAK_DURATION_MINUTES = "break_duration_minutes"
        private const val KEY_CONTINUOUS_WATCH_SEC = "continuous_watch_sec"
        private const val KEY_LAST_WATCH_ENDED_MS = "last_watch_ended_ms"
        private const val KEY_BREAK_ENDS_EPOCH_MS = "break_ends_epoch_ms"
        private const val KEY_SLEEP_START_H = "sleep_start_h"
        private const val KEY_SLEEP_START_M = "sleep_start_m"
        private const val KEY_SLEEP_END_H = "sleep_end_h"
        private const val KEY_SLEEP_END_M = "sleep_end_m"
        private const val KEY_SLEEP_ENABLED = "sleep_enabled"
        private const val KEY_TEMP_GRANTED_MS = "temp_granted_ms"
        private const val KEY_TEMP_EXPIRES_MS = "temp_expires_ms"
        private const val KEY_TEMP_REVOKED = "temp_revoked"
        private const val KEY_DAILY_TOTALS_JSON = "daily_totals_json"
        private const val KEY_SESSIONS_PREFIX = "sessions_"
        private const val KEY_LAST_ACCOUNTED_PREFIX = "last_accounted_"

        fun formatDuration(totalSeconds: Long): String {
            val safe = totalSeconds.coerceAtLeast(0L)
            val h = safe / 3600L
            val m = (safe % 3600L) / 60L
            val s = safe % 60L
            return when {
                h > 0 && m > 0 -> "${h}h ${m}m"
                h > 0 -> "${h}h"
                m > 0 -> "${m}m"
                else -> "${s}s"
            }
        }

        fun formatNextAvailable(epochMs: Long): String {
            val zone = ZoneId.systemDefault()
            val target = ZonedDateTime.ofInstant(Instant.ofEpochMilli(epochMs), zone)
            val today = LocalDate.now(zone)
            val fmt = java.time.format.DateTimeFormatter.ofPattern("h:mm a")
            val timeStr = target.toLocalTime().format(fmt)
            return when (target.toLocalDate()) {
                today -> "Today at $timeStr"
                today.plusDays(1) -> "Tomorrow at $timeStr"
                else -> "${target.toLocalDate()} at $timeStr"
            }
        }
    }
}
