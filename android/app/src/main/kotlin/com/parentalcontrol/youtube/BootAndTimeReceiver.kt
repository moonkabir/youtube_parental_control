package com.parentalcontrol.youtube

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.time.LocalDate

class BootAndTimeReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        when (action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                NativeControlStore(context).ensureDateInitialized(LocalDate.now().toString())
                NativeWorkScheduler.scheduleAll(context)
            }
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED -> {
                UsageTrackerSingleton.handleClockOrDateChange(context)
                NativeWorkScheduler.scheduleNextMidnight(context)
            }
        }
    }
}
