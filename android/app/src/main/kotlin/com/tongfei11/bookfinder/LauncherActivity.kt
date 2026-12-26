package com.tongfei11.bookfinder

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Lightweight zero-UI router Activity that dispatches immediately to either
 * pure-native [LiteActivity] (on <1.5 GiB RAM / low-RAM / SwiftShader E-Ink
 * devices) or full Flutter [MainActivity] before any FlutterView/EGL context
 * is ever allocated.
 */
class LauncherActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val target = if (LiteModePrefs.shouldLaunchLite(this)) {
            LiteActivity::class.java
        } else {
            MainActivity::class.java
        }
        val next = Intent(this, target).apply {
            addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION)
            if (intent?.extras != null) {
                putExtras(intent.extras!!)
            }
        }
        startActivity(next)
        overridePendingTransition(0, 0)
        finish()
    }
}
