package com.parentalcontrol.youtube

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.time.LocalDate
import java.time.ZonedDateTime

object UsageTrackerSingleton {

    private val mutex = Mutex()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val mainHandler = Handler(Looper.getMainLooper())

    private var tickerJob: Job? = null
    private var isTracking = false
    private var activeDateIso: String = LocalDate.now().toString()
    private var segmentStartEpochMs: Long = 0L
    private var lastTickElapsedMs: Long = 0L
    private var unpersistedSeconds: Long = 0L

    var onLiveUsageChanged: ((Long) -> Unit)? = null
    var onBlockTriggered: ((NativeRestrictionStatus.Blocked) -> Unit)? = null

    fun evaluateRestriction(context: Context): NativeRestrictionStatus {
        val store = NativeControlStore(context)
        val pending = if (isTracking && activeDateIso == LocalDate.now().toString()) {
            unpersistedSeconds
        } else {
            0L
        }
        return store.evaluateRestriction(ZonedDateTime.now(), pending)
    }

    fun onYouTubeForegroundChanged(context: Context, visible: Boolean) {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val effectiveVisible = visible && (pm?.isInteractive != false)
        scope.launch {
            mutex.withLock {
                if (effectiveVisible && !isTracking) {
                    startSessionLocked(context.applicationContext)
                } else if (!effectiveVisible && isTracking) {
                    stopAndFlushLocked(context.applicationContext)
                }
            }
        }
    }

    fun handleClockOrDateChange(context: Context) {
        scope.launch {
            mutex.withLock {
                val appCtx = context.applicationContext
                val store = NativeControlStore(appCtx)
                val todayIso = LocalDate.now().toString()
                if (isTracking) {
                    flushUnpersistedLocked(store)
                    activeDateIso = todayIso
                    segmentStartEpochMs = System.currentTimeMillis()
                    lastTickElapsedMs = SystemClock.elapsedRealtime()
                }
                store.ensureDateInitialized(todayIso)
            }
        }
    }

    private fun startSessionLocked(appCtx: Context) {
        val store = NativeControlStore(appCtx)
        val todayIso = LocalDate.now().toString()
        store.ensureDateInitialized(todayIso)
        store.onYouTubeSessionStarted()

        isTracking = true
        activeDateIso = todayIso
        segmentStartEpochMs = System.currentTimeMillis()
        lastTickElapsedMs = SystemClock.elapsedRealtime()
        unpersistedSeconds = 0L

        tickerJob?.cancel()
        tickerJob = scope.launch {
            while (isActive) {
                delay(1_000L)
                tick(appCtx)
            }
        }
    }

    private suspend fun tick(appCtx: Context) {
        val pm = appCtx.getSystemService(Context.POWER_SERVICE) as? PowerManager
        if (pm?.isInteractive == false) {
            mutex.withLock {
                if (isTracking) stopAndFlushLocked(appCtx)
            }
            return
        }

        val store = NativeControlStore(appCtx)
        var blockToTrigger: NativeRestrictionStatus.Blocked? = null
        var liveTotal: Long? = null

        mutex.withLock {
            if (!isTracking) return@withLock

            val now = ZonedDateTime.now()
            val nowElapsed = SystemClock.elapsedRealtime()
            val currentDateIso = now.toLocalDate().toString()
            val delta = ((nowElapsed - lastTickElapsedMs) / 1000L).coerceIn(0L, 60L)
            if (delta > 0L) {
                lastTickElapsedMs += delta * 1000L
                unpersistedSeconds += delta
            }

            if (currentDateIso != activeDateIso) {
                flushUnpersistedLocked(store)
                activeDateIso = currentDateIso
                segmentStartEpochMs = System.currentTimeMillis()
                store.ensureDateInitialized(currentDateIso)
            } else if (unpersistedSeconds >= 10L) {
                flushUnpersistedLocked(store)
            }

            liveTotal = store.getTodayUsedSeconds(activeDateIso) + unpersistedSeconds
            val decision = store.evaluateRestriction(now, unpersistedSeconds)
            if (decision is NativeRestrictionStatus.Blocked) {
                flushUnpersistedLocked(store)
                stopTickerOnlyLocked()
                blockToTrigger = decision
            }
        }

        liveTotal?.let { total ->
            mainHandler.post { onLiveUsageChanged?.invoke(total) }
        }
        blockToTrigger?.let { blocked ->
            mainHandler.post { onBlockTriggered?.invoke(blocked) }
        }
    }

    private fun stopAndFlushLocked(appCtx: Context) {
        val store = NativeControlStore(appCtx)
        val nowElapsed = SystemClock.elapsedRealtime()
        val trailing = ((nowElapsed - lastTickElapsedMs) / 1000L).coerceIn(0L, 60L)
        if (trailing > 0L) {
            unpersistedSeconds += trailing
        }
        flushUnpersistedLocked(store)
        store.onYouTubeSessionStopped()
        stopTickerOnlyLocked()
        val total = store.getTodayUsedSeconds(LocalDate.now().toString())
        mainHandler.post { onLiveUsageChanged?.invoke(total) }
    }

    private fun stopTickerOnlyLocked() {
        isTracking = false
        tickerJob?.cancel()
        tickerJob = null
    }

    private fun flushUnpersistedLocked(store: NativeControlStore) {
        val sec = unpersistedSeconds
        if (sec > 0L) {
            val endMs = System.currentTimeMillis().coerceAtLeast(segmentStartEpochMs + sec * 1000L)
            store.addForegroundUsage(
                dateIso = activeDateIso,
                deltaSeconds = sec,
                sessionStartEpochMs = segmentStartEpochMs,
                sessionEndEpochMs = endMs,
                source = "ACCESSIBILITY_SESSION"
            )
            unpersistedSeconds = 0L
            segmentStartEpochMs = endMs
        }
    }
}
