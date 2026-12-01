package hu.elizerpist.hajnal

import android.app.DatePickerDialog
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsAnimationCompat
import androidx.core.view.WindowInsetsCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel
import java.util.Calendar

class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private var picker: DatePickerDialog? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "hu.elizerpist.hajnal/ime_insets")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    ViewCompat.setWindowInsetsAnimationCallback(window.decorView,
                        object : WindowInsetsAnimationCompat.Callback(WindowInsetsAnimationCompat.Callback.DISPATCH_MODE_CONTINUE_ON_SUBTREE) {
                            override fun onProgress(insets: WindowInsetsCompat, runningAnimations: MutableList<WindowInsetsAnimationCompat>): WindowInsetsCompat {
                                if (runningAnimations.any { it.typeMask and WindowInsetsCompat.Type.ime() != 0 }) {
                                    events.success(insets.getInsets(WindowInsetsCompat.Type.ime()).bottom)
                                }
                                return insets
                            }
                            override fun onEnd(animation: WindowInsetsAnimationCompat) {
                                if (animation.typeMask and WindowInsetsCompat.Type.ime() != 0) events.success(null)
                            }
                        })
                }
                override fun onCancel(arguments: Any?) {
                    ViewCompat.setWindowInsetsAnimationCallback(window.decorView, null)
                }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hu.elizerpist.hajnal/lock_guard")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "time" -> {
                        val boot = Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT, -1)
                        if (boot < 0) result.error("clock", "Boot identifier unavailable", null)
                        else result.success(mapOf("uptime" to SystemClock.elapsedRealtime() / 1000, "boot" to boot.toString()))
                    }
                    "reveal" -> { window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE); result.success(null) }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hu.elizerpist.hajnal/date_picker")
            .setMethodCallHandler { call, result ->
                if (call.method != "pick") { result.notImplemented(); return@setMethodCallHandler }
                if (pending != null) { result.error("busy", "Dátumválasztás folyamatban", null); return@setMethodCallHandler }
                val year = call.argument<Int>("year")
                val month = call.argument<Int>("month")
                val day = call.argument<Int>("day")
                val maxYear = call.argument<Int>("maxYear")
                val maxMonth = call.argument<Int>("maxMonth")
                val maxDay = call.argument<Int>("maxDay")
                if (year == null || month == null || day == null || maxYear == null || maxMonth == null || maxDay == null) {
                    result.error("arguments", "Hiányzó dátum", null); return@setMethodCallHandler
                }
                pending = result
                picker = DatePickerDialog(this, { _, y, m, d ->
                    finishPicker(mapOf("year" to y, "month" to m + 1, "day" to d))
                }, year, month - 1, day).also { dialog ->
                    val max = Calendar.getInstance().apply { set(maxYear, maxMonth - 1, maxDay, 23, 59, 59); set(Calendar.MILLISECOND, 999) }
                    val min = Calendar.getInstance().apply { clear(); set(1, Calendar.JANUARY, 1, 0, 0, 0) }
                    dialog.datePicker.minDate = min.timeInMillis
                    dialog.datePicker.maxDate = max.timeInMillis
                    dialog.setOnCancelListener { finishPicker(null) }
                    dialog.show()
                }
            }
    }

    override fun onPause() {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onPause()
    }

    private fun finishPicker(value: Map<String, Int>?) {
        val result = pending ?: return
        pending = null
        picker = null
        result.success(value)
    }

    override fun onDestroy() {
        picker?.dismiss()
        finishPicker(null)
        super.onDestroy()
    }
}
