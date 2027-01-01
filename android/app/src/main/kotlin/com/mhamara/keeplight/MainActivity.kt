package com.mhamara.keeplight

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.ContactsContract.CommonDataKinds.Phone
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** The channel `keeplight/native`; see ios/Runner/NativeBridge.swift. */
class MainActivity : FlutterFragmentActivity() { // fragment: needed by local_auth
    private var channel: MethodChannel? = null
    private var contact: MethodChannel.Result? = null
    private var target: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        read(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "keeplight/native").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "lowPower" -> result.success(getSystemService(PowerManager::class.java).isPowerSaveMode)
                    "swell" -> result.success(
                        swell(call.argument<Int>("ms") ?: 0, call.argument<Double>("from") ?: 0.0, call.argument<Double>("to") ?: 0.0)
                    )
                    "stopSwell" -> { vibrator().cancel(); result.success(null) }
                    "launch" -> { result.success(target); target = null }
                    "pickContact" -> pickContact(result)
                    "widget" -> result.success(SosWidget.store(this@MainActivity, call.argument<String>("json")))
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun read(intent: Intent?) {
        if (intent?.data?.scheme == "keeplight" && intent.data?.host == "sos") target = "sos"
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        read(intent)
        if (target != null) channel?.invokeMethod("open", null)
    }

    private fun vibrator(): Vibrator =
        if (Build.VERSION.SDK_INT >= 31) getSystemService(VibratorManager::class.java).defaultVibrator
        else @Suppress("DEPRECATION") (getSystemService(VIBRATOR_SERVICE) as Vibrator)

    private fun swell(ms: Int, from: Double, to: Double): Boolean {
        // Strength needs Android 8. Before that, false gives one soft tap instead.
        if (Build.VERSION.SDK_INT < 26) return false
        val v = vibrator()
        if (ms <= 0 || !v.hasVibrator() || !v.hasAmplitudeControl()) return false
        val steps = 16
        val times = LongArray(steps) { (ms / steps).toLong() }
        val levels = IntArray(steps) { i -> (120 * (from + (to - from) * i / (steps - 1))).toInt().coerceIn(1, 255) }
        v.vibrate(VibrationEffect.createWaveform(times, levels, -1))
        return true
    }

    private fun pickContact(result: MethodChannel.Result) {
        contact?.success(null)
        contact = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(Intent(Intent.ACTION_PICK, Phone.CONTENT_URI), PICK)
        } catch (_: Exception) {
            contact?.success(null)
            contact = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK) return
        val uri = data?.data
        var found: Map<String, String>? = null
        if (resultCode == Activity.RESULT_OK && uri != null) {
            contentResolver.query(uri, arrayOf(Phone.DISPLAY_NAME, Phone.NUMBER), null, null, null)?.use {
                if (it.moveToFirst()) found = mapOf("name" to (it.getString(0) ?: ""), "phone" to (it.getString(1) ?: ""))
            }
        }
        contact?.success(found)
        contact = null
    }

    private companion object { const val PICK = 7001 }
}
