package com.parentalcontrol.youtube

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.window.OnBackInvokedDispatcher

class BlockingActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val reasonName = intent.getStringExtra(EXTRA_REASON) ?: NativeBlockReason.DAILY_LIMIT_REACHED.name
        val reason = runCatching { NativeBlockReason.valueOf(reasonName) }
            .getOrDefault(NativeBlockReason.DAILY_LIMIT_REACHED)
        val usedSeconds = intent.getLongExtra(EXTRA_USED_SECONDS, 0L)
        val limitSeconds = intent.getLongExtra(EXTRA_LIMIT_SECONDS, 0L)
        val isDailyLimitEnabled = intent.getBooleanExtra(EXTRA_IS_LIMIT_ENABLED, true)
        val nextAvailableEpochMs = intent.getLongExtra(
            EXTRA_NEXT_AVAILABLE_EPOCH_MS,
            System.currentTimeMillis() + 3600_000L
        )

        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT
            ) {
                navigateHome()
            }
        }

        setContentView(
            buildBlockingLayout(
                reason = reason,
                usedSeconds = usedSeconds,
                limitSeconds = limitSeconds,
                isDailyLimitEnabled = isDailyLimitEnabled,
                nextAvailableEpochMs = nextAvailableEpochMs
            )
        )
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        navigateHome()
    }

    private fun buildBlockingLayout(
        reason: NativeBlockReason,
        usedSeconds: Long,
        limitSeconds: Long,
        isDailyLimitEnabled: Boolean,
        nextAvailableEpochMs: Long
    ): LinearLayout {
        val density = resources.displayMetrics.density
        fun dp(v: Int): Int = (v * density).toInt()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#F5F8FC"))
            setPadding(dp(24), dp(48), dp(24), dp(36))
        }

        val title = TextView(this).apply {
            text = "Time to take a break!"
            textSize = 28f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#132238"))
            gravity = Gravity.CENTER
        }

        val subtitle = TextView(this).apply {
            text = "YouTube is currently unavailable."
            textSize = 17f
            setTextColor(Color.parseColor("#52637A"))
            gravity = Gravity.CENTER
            setPadding(0, dp(8), 0, dp(16))
        }

        val reasonBadge = TextView(this).apply {
            text = when (reason) {
                NativeBlockReason.SLEEP_HOURS -> "YouTube is restricted during sleeping hours."
                NativeBlockReason.DAILY_LIMIT_REACHED -> "Daily screen-time limit reached."
                NativeBlockReason.SESSION_BREAK -> "Time for a break after continuous watching."
            }
            textSize = 14f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#7F1D1D"))
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#FEE2E2"))
                cornerRadius = dp(12).toFloat()
            }
            setPadding(dp(16), dp(10), dp(16), dp(10))
        }

        val infoCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                setColor(Color.WHITE)
                cornerRadius = dp(20).toFloat()
            }
            setPadding(dp(20), dp(20), dp(20), dp(20))
            val lp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(24)
                bottomMargin = dp(28)
            }
            layoutParams = lp
        }

        fun addInfoRow(label: String, value: String) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, dp(6), 0, dp(6))
            }
            val labelTv = TextView(this).apply {
                text = label
                textSize = 15f
                setTextColor(Color.parseColor("#52637A"))
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            }
            val valueTv = TextView(this).apply {
                text = value
                textSize = 15f
                setTypeface(null, Typeface.BOLD)
                setTextColor(Color.parseColor("#132238"))
            }
            row.addView(labelTv)
            row.addView(valueTv)
            infoCard.addView(row)
        }

        addInfoRow("Daily usage", NativeControlStore.formatDuration(usedSeconds))
        addInfoRow(
            "Daily allowance",
            if (isDailyLimitEnabled) NativeControlStore.formatDuration(limitSeconds) else "No limit"
        )
        addInfoRow("Next available", NativeControlStore.formatNextAvailable(nextAvailableEpochMs))

        val homeBtn = Button(this).apply {
            text = "Return to Home Screen"
            isAllCaps = false
            textSize = 16f
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#2B6CB0"))
                cornerRadius = dp(16).toFloat()
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(52)
            )
            setOnClickListener { navigateHome() }
        }

        val parentBtn = Button(this).apply {
            text = "Parent Unlock"
            isAllCaps = false
            textSize = 15f
            setTextColor(Color.parseColor("#2B6CB0"))
            setBackgroundColor(Color.TRANSPARENT)
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(46)
            ).apply {
                topMargin = dp(8)
            }
            setOnClickListener {
                startActivity(
                    Intent(this@BlockingActivity, MainActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    }
                )
                finish()
            }
        }

        root.addView(title)
        root.addView(subtitle)
        root.addView(reasonBadge)
        root.addView(infoCard)
        root.addView(homeBtn)
        root.addView(parentBtn)
        return root
    }

    private fun navigateHome() {
        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(homeIntent)
        finish()
    }

    companion object {
        private const val EXTRA_REASON = "extra_reason"
        private const val EXTRA_USED_SECONDS = "extra_used_seconds"
        private const val EXTRA_LIMIT_SECONDS = "extra_limit_seconds"
        private const val EXTRA_IS_LIMIT_ENABLED = "extra_is_limit_enabled"
        private const val EXTRA_NEXT_AVAILABLE_EPOCH_MS = "extra_next_available_epoch_ms"

        fun createIntent(
            context: Context,
            reason: NativeBlockReason,
            usedSeconds: Long,
            limitSeconds: Long,
            isDailyLimitEnabled: Boolean,
            nextAvailableEpochMs: Long
        ): Intent {
            return Intent(context, BlockingActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
                putExtra(EXTRA_REASON, reason.name)
                putExtra(EXTRA_USED_SECONDS, usedSeconds)
                putExtra(EXTRA_LIMIT_SECONDS, limitSeconds)
                putExtra(EXTRA_IS_LIMIT_ENABLED, isDailyLimitEnabled)
                putExtra(EXTRA_NEXT_AVAILABLE_EPOCH_MS, nextAvailableEpochMs)
            }
        }
    }
}
