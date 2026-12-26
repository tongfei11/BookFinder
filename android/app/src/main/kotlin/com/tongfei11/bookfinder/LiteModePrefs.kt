package com.tongfei11.bookfinder

import android.app.ActivityManager
import android.content.Context
import android.os.Build

/**
 * Decides whether the device should boot into the pure-native E-Ink Lite UI
 * ([LiteActivity]) or the full Flutter UI ([MainActivity]).
 *
 * Covers low-RAM (<1.5 GiB), Android Go / low-RAM ROMs (`isLowRamDevice`), and
 * GPU-less / SwiftShader E-Ink Android devices (KPW3/4/5, Kobo on Android,
 * 1 GB Nook GlowLight, etc.).
 */
object LiteModePrefs {
    private const val PREFS_NAME = "bookfinder_lite_prefs"
    private const val KEY_UI_MODE = "ui_mode"
    private const val KEY_LITE_ONBOARDING_DONE = "lite_onboarding_done"
    private const val ULTRA_LOW_RAM_BYTES = 1536L * 1024L * 1024L

    const val MODE_AUTO = "auto"
    const val MODE_LITE = "lite"
    const val MODE_FULL = "full"

    fun isLiteOnboardingDone(context: Context): Boolean {
        return context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_LITE_ONBOARDING_DONE, false)
    }

    fun setLiteOnboardingDone(context: Context, done: Boolean) {
        context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_LITE_ONBOARDING_DONE, done)
            .apply()
    }

    fun getUiMode(context: Context): String {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(KEY_UI_MODE, MODE_AUTO) ?: MODE_AUTO
    }

    fun setUiMode(context: Context, mode: String) {
        val normalized = when (mode) {
            MODE_LITE, MODE_FULL -> mode
            else -> MODE_AUTO
        }
        context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_UI_MODE, normalized)
            .apply()
    }

    fun readSystemProperty(key: String): String {
        return runCatching {
            val clazz = Class.forName("android.os.SystemProperties")
            val method = clazz.getMethod("get", String::class.java)
            (method.invoke(null, key) as? String)?.trim() ?: ""
        }.getOrDefault("")
    }

    fun getTotalRamBytes(context: Context): Long {
        return runCatching {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val memInfo = ActivityManager.MemoryInfo()
            am.getMemoryInfo(memInfo)
            memInfo.totalMem
        }.getOrDefault(0L)
    }

    fun isLowRamSystemFlag(context: Context): Boolean {
        return runCatching {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            am.isLowRamDevice
        }.getOrDefault(false)
    }

    fun isSoftwareGpuDevice(): Boolean {
        val egl = readSystemProperty("ro.hardware.egl").lowercase()
        if (egl.contains("swiftshader") || egl.contains("software") || egl == "emulation") {
            return true
        }
        val platform = readSystemProperty("ro.board.platform").lowercase()
        if (platform == "imx6sl" || platform == "imx6sll" || platform == "imx7d") {
            return true
        }
        return false
    }

    fun isLowSpecHardware(context: Context): Boolean {
        val ram = getTotalRamBytes(context)
        if (ram in 1 until ULTRA_LOW_RAM_BYTES) return true
        if (isLowRamSystemFlag(context)) return true
        if (isSoftwareGpuDevice()) return true
        return false
    }

    fun shouldLaunchLite(context: Context): Boolean {
        return when (getUiMode(context)) {
            MODE_LITE -> true
            MODE_FULL -> false
            else -> isLowSpecHardware(context)
        }
    }

    fun describeDevice(context: Context): String {
        val ramMb = getTotalRamBytes(context) / (1024L * 1024L)
        val egl = readSystemProperty("ro.hardware.egl").ifEmpty { "default" }
        val platform = readSystemProperty("ro.board.platform").ifEmpty { Build.HARDWARE }
        return "${ramMb}MB RAM · $egl · $platform · Android ${Build.VERSION.RELEASE}"
    }
}
