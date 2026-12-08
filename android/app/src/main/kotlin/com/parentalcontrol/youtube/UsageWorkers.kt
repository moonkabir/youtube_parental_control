package com.parentalcontrol.youtube

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.concurrent.TimeUnit

object NativeWorkScheduler {
    private const val UNIQUE_MIDNIGHT = "yt_native_midnight_reset"
    private const val UNIQUE_SYNC = "yt_native_usage_sync"

    fun scheduleAll(context: Context) {
        scheduleNextMidnight(context)
        schedulePeriodicSync(context)
    }

    fun scheduleNextMidnight(context: Context) {
        val now = ZonedDateTime.now()
        val nextMidnight = now.toLocalDate().plusDays(1).atStartOfDay(now.zone).plusSeconds(5)
        val delayMs = Duration.between(now, nextMidnight).toMillis().coerceAtLeast(10_000L)

        val request = OneTimeWorkRequestBuilder<MidnightResetWorker>()
            .setInitialDelay(delayMs, TimeUnit.MILLISECONDS)
            .build()

        WorkManager.getInstance(context).enqueueUniqueWork(
            UNIQUE_MIDNIGHT,
            ExistingWorkPolicy.REPLACE,
            request
        )
    }

    fun schedulePeriodicSync(context: Context) {
        val request = PeriodicWorkRequestBuilder<UsageSyncWorker>(15, TimeUnit.MINUTES).build()
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
            UNIQUE_SYNC,
            ExistingPeriodicWorkPolicy.UPDATE,
            request
        )
    }
}

class MidnightResetWorker(
    appContext: Context,
    params: WorkerParameters
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result {
        val store = NativeControlStore(applicationContext)
        UsageTrackerSingleton.handleClockOrDateChange(applicationContext)
        store.ensureDateInitialized(LocalDate.now().toString())
        NativeWorkScheduler.scheduleNextMidnight(applicationContext)
        return Result.success()
    }
}

class UsageSyncWorker(
    appContext: Context,
    params: WorkerParameters
) : CoroutineWorker(appContext, params) {

    override suspend fun doWork(): Result {
        val store = NativeControlStore(applicationContext)
        val permHelper = NativePermissionHelper(applicationContext)
        val todayIso = LocalDate.now().toString()
        store.ensureDateInitialized(todayIso)

        // Backfill closed UsageEvents only if Accessibility wasn't active
        if (!permHelper.isAccessibilityServiceEnabled() && permHelper.hasUsageAccess()) {
            val usm = applicationContext.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            if (usm != null) {
                val zone = ZoneId.systemDefault()
                val startOfTodayMs = LocalDate.now(zone).atStartOfDay(zone).toInstant().toEpochMilli()
                val afterMs = maxOf(store.getLastAccountedEpochMs(todayIso), startOfTodayMs)
                val nowMs = System.currentTimeMillis()
                if (nowMs > afterMs) {
                    val events = usm.queryEvents((afterMs - 60_000L).coerceAtLeast(0L), nowMs)
                    val ev = UsageEvents.Event()
                    var activeStart: Long? = null
                    while (events != null && events.hasNextEvent()) {
                        events.getNextEvent(ev)
                        if (ev.packageName != YouTubeMonitorAccessibilityService.YOUTUBE_PACKAGE) continue
                        when (ev.eventType) {
                            UsageEvents.Event.ACTIVITY_RESUMED -> if (activeStart == null) activeStart = ev.timeStamp
                            UsageEvents.Event.ACTIVITY_PAUSED,
                            UsageEvents.Event.ACTIVITY_STOPPED -> {
                                val start = activeStart
                                if (start != null && ev.timeStamp > start) {
                                    val s = maxOf(start, afterMs)
                                    val e = minOf(ev.timeStamp, nowMs)
                                    val dur = (e - s) / 1000L
                                    if (dur > 0L) {
                                        val segDate = Instant.ofEpochMilli(s).atZone(zone).toLocalDate().toString()
                                        store.addForegroundUsage(segDate, dur, s, e, "USAGE_STATS_SYNC")
                                    }
                                    activeStart = null
                                }
                            }
                        }
                    }
                }
            }
        }
        return Result.success()
    }
}
