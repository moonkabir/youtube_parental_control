package com.parentalcontrol.youtube

import android.Manifest
import android.os.Build
import android.os.Bundle
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var eventSink: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        NativeWorkScheduler.scheduleAll(applicationContext)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val store = NativeControlStore(applicationContext)
        val permHelper = NativePermissionHelper(applicationContext)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getPermissionStatus" -> result.success(permHelper.getPermissionStatusMap())
                "openUsageAccessSettings" -> {
                    permHelper.openUsageAccessSettings()
                    result.success(null)
                }
                "openAccessibilitySettings" -> {
                    permHelper.openAccessibilitySettings()
                    result.success(null)
                }
                "openAppDetailsSettings" -> {
                    permHelper.openAppDetailsSettings()
                    result.success(null)
                }
                "openBatteryOptimizationSettings" -> {
                    permHelper.openBatteryOptimizationSettings()
                    result.success(null)
                }
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            2001
                        )
                    }
                    result.success(null)
                }
                "syncPolicy" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                    store.syncPolicyFromFlutter(args)
                    result.success(null)
                }
                "setPinEnabledFlag" -> {
                    val enabled = call.argument<Boolean>("isPinEnabled") ?: false
                    store.setPinEnabledFlag(enabled)
                    result.success(null)
                }
                "fetchUsageSnapshot" -> {
                    result.success(store.exportUsageSnapshotForFlutter())
                }
                "resetTodayUsage" -> {
                    store.resetTodayUsage()
                    result.success(null)
                }
                "resetAllUsage" -> {
                    store.resetAllUsage()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
                UsageTrackerSingleton.onLiveUsageChanged = { totalSeconds ->
                    eventSink?.success(totalSeconds)
                }
            }

            override fun onCancel(arguments: Any?) {
                UsageTrackerSingleton.onLiveUsageChanged = null
                eventSink = null
            }
        })
    }

    override fun onDestroy() {
        UsageTrackerSingleton.onLiveUsageChanged = null
        eventSink = null
        super.onDestroy()
    }

    companion object {
        private const val METHOD_CHANNEL = "com.parentalcontrol.youtube/control"
        private const val EVENT_CHANNEL = "com.parentalcontrol.youtube/usage_events"
    }
}
