package com.parentalcontrol.youtube

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Path
import android.graphics.Rect
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityWindowInfo

class YouTubeMonitorAccessibilityService : AccessibilityService() {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var screenReceiver: BroadcastReceiver? = null
    private var lastBlockActionElapsedMs: Long = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        UsageTrackerSingleton.onBlockTriggered = { blocked ->
            enforceBlock(blocked)
        }
        registerScreenReceiver()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val eventType = event?.eventType ?: return
        if (eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
            eventType != AccessibilityEvent.TYPE_WINDOWS_CHANGED
        ) {
            return
        }

        val eventPkg = event.packageName?.toString()
        if (eventPkg == packageName) {
            UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
            return
        }

        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        if (pm?.isInteractive == false) {
            UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
            return
        }

        val youtubeVisible = eventPkg == YOUTUBE_PACKAGE || isYouTubeWindowPresent()
        if (eventPkg == SYSTEM_UI_PACKAGE && !youtubeVisible && isYouTubeWindowPresent()) {
            return
        }

        if (youtubeVisible) {
            when (val status = UsageTrackerSingleton.evaluateRestriction(applicationContext)) {
                is NativeRestrictionStatus.Blocked -> {
                    UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
                    enforceBlock(status)
                }
                else -> {
                    UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, true)
                }
            }
        } else {
            UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
        }
    }

    override fun onInterrupt() {
        UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
    }

    override fun onUnbind(intent: Intent?): Boolean {
        UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
        UsageTrackerSingleton.onBlockTriggered = null
        mainHandler.removeCallbacksAndMessages(null)
        unregisterScreenReceiver()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        UsageTrackerSingleton.onBlockTriggered = null
        mainHandler.removeCallbacksAndMessages(null)
        unregisterScreenReceiver()
        super.onDestroy()
    }

    private fun isYouTubeWindowPresent(): Boolean {
        return runCatching {
            windows?.any { win ->
                win.type == AccessibilityWindowInfo.TYPE_APPLICATION &&
                    win.root?.packageName?.toString() == YOUTUBE_PACKAGE
            } == true
        }.getOrDefault(false)
    }

    private fun findYouTubePipBounds(): Rect? {
        val metrics = resources.displayMetrics
        val screenW = metrics.widthPixels
        val screenH = metrics.heightPixels
        return runCatching {
            windows?.firstOrNull { win ->
                if (win.type != AccessibilityWindowInfo.TYPE_APPLICATION) return@firstOrNull false
                if (win.root?.packageName?.toString() != YOUTUBE_PACKAGE) return@firstOrNull false
                val rect = Rect()
                win.getBoundsInScreen(rect)
                rect.width() in 1 until (screenW * 85 / 100) ||
                    rect.height() in 1 until (screenH * 60 / 100)
            }?.let { win ->
                Rect().also { win.getBoundsInScreen(it) }
            }
        }.getOrNull()
    }

    private fun isFullYouTubeWindowPresent(): Boolean {
        val metrics = resources.displayMetrics
        val screenW = metrics.widthPixels
        val screenH = metrics.heightPixels
        return runCatching {
            windows?.any { win ->
                if (win.type != AccessibilityWindowInfo.TYPE_APPLICATION) return@any false
                if (win.root?.packageName?.toString() != YOUTUBE_PACKAGE) return@any false
                val rect = Rect()
                win.getBoundsInScreen(rect)
                rect.width() >= (screenW * 85 / 100) && rect.height() >= (screenH * 60 / 100)
            } == true
        }.getOrDefault(false)
    }

    private fun enforceBlock(status: NativeRestrictionStatus.Blocked) {
        val nowElapsed = SystemClock.elapsedRealtime()
        if (nowElapsed - lastBlockActionElapsedMs < 450L) return
        lastBlockActionElapsedMs = nowElapsed

        // 1. Pause YouTube playback before leaving so YouTube avoids entering PiP
        pauseYouTubeMedia()

        val stealth = NativeControlStore(applicationContext).isStealthModeEnabled()
        val onlyPip = !isFullYouTubeWindowPresent() && findYouTubePipBounds() != null

        if (onlyPip) {
            findYouTubePipBounds()?.let { dismissPipWindow(it) }
            return
        }

        mainHandler.postDelayed({
            if (stealth) {
                // Silent parental control: return straight to Home Screen with no parental UI
                performGlobalAction(GLOBAL_ACTION_HOME)
            } else {
                startActivity(
                    BlockingActivity.createIntent(
                        context = applicationContext,
                        reason = status.reason,
                        usedSeconds = status.usedSeconds,
                        limitSeconds = status.limitSeconds,
                        isDailyLimitEnabled = status.isDailyLimitEnabled,
                        nextAvailableEpochMs = status.nextAvailableEpochMs
                    )
                )
            }
        }, 160L)

        // 2. Fallback cleanup if YouTube still shrank into a floating PiP window
        mainHandler.postDelayed({
            val pipBounds = findYouTubePipBounds()
            if (pipBounds != null) {
                pauseYouTubeMedia()
                dismissPipWindow(pipBounds)
            }
        }, 520L)
    }

    private fun pauseYouTubeMedia() {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        runCatching {
            val downPause = KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PAUSE)
            val upPause = KeyEvent(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_MEDIA_PAUSE)
            audioManager.dispatchMediaKeyEvent(downPause)
            audioManager.dispatchMediaKeyEvent(upPause)

            val focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MOVIE)
                        .build()
                )
                .setOnAudioFocusChangeListener { }
                .build()

            audioManager.requestAudioFocus(focusRequest)
            mainHandler.postDelayed({
                runCatching { audioManager.abandonAudioFocusRequest(focusRequest) }
            }, 900L)
        }
    }

    private fun dismissPipWindow(pipBounds: Rect) {
        val metrics = resources.displayMetrics
        val startX = pipBounds.centerX().toFloat()
        val startY = pipBounds.centerY().toFloat()
        val endX = metrics.widthPixels / 2f
        val endY = metrics.heightPixels * 0.90f

        val path = Path().apply {
            moveTo(startX, startY)
            lineTo(endX, endY)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0L, 260L))
            .build()
        dispatchGesture(gesture, null, null)
    }

    private fun registerScreenReceiver() {
        if (screenReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                when (intent?.action) {
                    Intent.ACTION_SCREEN_OFF -> {
                        UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
                    }
                    Intent.ACTION_SCREEN_ON, Intent.ACTION_USER_PRESENT -> {
                        if (isYouTubeWindowPresent()) {
                            when (val status = UsageTrackerSingleton.evaluateRestriction(applicationContext)) {
                                is NativeRestrictionStatus.Blocked -> {
                                    UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, false)
                                    enforceBlock(status)
                                }
                                else -> {
                                    UsageTrackerSingleton.onYouTubeForegroundChanged(applicationContext, true)
                                }
                            }
                        }
                    }
                }
            }
        }
        registerReceiver(
            receiver,
            IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_USER_PRESENT)
            }
        )
        screenReceiver = receiver
    }

    private fun unregisterScreenReceiver() {
        runCatching { screenReceiver?.let { unregisterReceiver(it) } }
        screenReceiver = null
    }

    companion object {
        const val YOUTUBE_PACKAGE = "com.google.android.youtube"
        private const val SYSTEM_UI_PACKAGE = "com.android.systemui"
    }
}
