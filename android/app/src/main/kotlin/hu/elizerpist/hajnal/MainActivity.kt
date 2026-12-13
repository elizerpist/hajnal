package hu.elizerpist.hajnal

import android.app.DatePickerDialog
import android.app.TimePickerDialog
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.ContactsContract
import android.os.Bundle
import android.os.Build
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.File
import java.nio.ByteBuffer
import android.os.SystemClock
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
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
import java.io.FileOutputStream

class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private var picker: DatePickerDialog? = null
    private var pendingTime: MethodChannel.Result? = null
    private var timePicker: TimePickerDialog? = null
    private var pendingContact: MethodChannel.Result? = null
    private val contactRequestCode = 49278
    private var privacyResumed = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hu.elizerpist.hajnal/reset_marker")
            .setMethodCallHandler { call, result ->
                try {
                    val directory = noBackupFilesDir
                    val marker = File(directory, "application_reset_pending")
                    when (call.method) {
                        "exists" -> {
                            val exists = try { Os.stat(marker.path); true } catch (error: ErrnoException) {
                                if (error.errno != OsConstants.ENOENT) throw error
                                false
                            }
                            result.success(exists)
                        }
                        "create" -> {
                            FileOutputStream(marker, true).use { it.fd.sync() }
                            syncResetDirectory(directory)
                            result.success(null)
                        }
                        "clear" -> {
                            try { Os.remove(marker.path) } catch (error: ErrnoException) {
                                if (error.errno != OsConstants.ENOENT) throw error
                            }
                            syncResetDirectory(directory)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("reset_marker", error.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hu.elizerpist.hajnal/voice_diagnostics")
            .setMethodCallHandler { call, result ->
                if (call.method == "hasSamples") {
                    val path = call.argument<String>("path")
                    val root = applicationInfo.dataDir
                    val extractor = MediaExtractor()
                    try {
                        val file = File(path ?: "").canonicalFile
                        if (!file.path.startsWith(File(root).canonicalPath + File.separator)) {
                            result.success(false); return@setMethodCallHandler
                        }
                        extractor.setDataSource(file.path)
                        val audioTrack = (0 until extractor.trackCount).firstOrNull {
                            extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
                        }
                        if (audioTrack == null) result.success(false)
                        else {
                            extractor.selectTrack(audioTrack)
                            result.success(extractor.readSampleData(ByteBuffer.allocate(65536), 0) > 0)
                        }
                    } catch (_: Exception) { result.success(false) }
                    finally { extractor.release() }
                    return@setMethodCallHandler
                }
                if (call.method != "metadata") { result.notImplemented(); return@setMethodCallHandler }
                val info = packageManager.getPackageInfo(packageName, 0)
                @Suppress("DEPRECATION")
                val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                result.success(mapOf("platform" to "Android", "model" to Build.MODEL,
                    "os" to "API ${Build.VERSION.SDK_INT}", "version" to "${info.versionName}+$code"))
            }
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
                    "reveal" -> {
                        if (privacyResumed) window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        result.success(null)
                    }
                    "privacyColors" -> result.success(null)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hu.elizerpist.hajnal/contact_picker")
            .setMethodCallHandler { call, result ->
                if (call.method != "pick") { result.notImplemented(); return@setMethodCallHandler }
                if (pendingContact != null) { result.error("busy", "Contact picker is already open", null); return@setMethodCallHandler }
                val intent = Intent(Intent.ACTION_PICK).setType(ContactsContract.CommonDataKinds.Phone.CONTENT_TYPE)
                pendingContact = result
                try {
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, contactRequestCode)
                } catch (_: ActivityNotFoundException) {
                    pendingContact = null
                    result.error("unavailable", "Contact picker is unavailable", null)
                } catch (_: SecurityException) {
                    pendingContact = null
                    result.error("unavailable", "Contact picker is unavailable", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hu.elizerpist.hajnal/time_picker")
            .setMethodCallHandler { call, result ->
                if (call.method != "pick") { result.notImplemented(); return@setMethodCallHandler }
                if (pendingTime != null) { result.error("busy", "Időválasztás folyamatban", null); return@setMethodCallHandler }
                val hour = call.argument<Int>("hour")
                val minute = call.argument<Int>("minute")
                if (hour == null || minute == null || hour !in 0..23 || minute !in 0..59) {
                    result.error("arguments", "Érvénytelen időpont", null); return@setMethodCallHandler
                }
                try {
                    pendingTime = result
                    timePicker = TimePickerDialog(this, { _, h, m ->
                        finishTimePicker(mapOf("hour" to h, "minute" to m))
                    }, hour, minute, android.text.format.DateFormat.is24HourFormat(this)).also { dialog ->
                        dialog.setOnCancelListener { finishTimePicker(null) }
                        dialog.show()
                    }
                } catch (_: Exception) {
                    pendingTime = null
                    timePicker = null
                    result.error("unavailable", "Az időválasztó nem érhető el", null)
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

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != contactRequestCode) return
        val result = pendingContact ?: return
        pendingContact = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) { result.success(null); return }
        try {
            val columns = arrayOf(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME, ContactsContract.CommonDataKinds.Phone.NUMBER)
            val contact = contentResolver.query(data.data!!, columns, null, null, null)?.use { cursor ->
                if (!cursor.moveToFirst()) null else mapOf(
                    "name" to (cursor.getString(0) ?: ""),
                    "phone" to (cursor.getString(1) ?: "")
                )
            }
            if (contact == null || contact["phone"].isNullOrBlank()) result.error("invalid_contact", "Selected phone is unavailable", null)
            else result.success(contact)
        } catch (_: Exception) {
            result.error("unavailable", "Selected contact is unavailable", null)
        }
    }

    override fun onResume() {
        super.onResume()
        privacyResumed = true
    }

    override fun onPause() {
        privacyResumed = false
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onPause()
    }

    private fun finishTimePicker(value: Map<String, Int>?) {
        val result = pendingTime ?: return
        pendingTime = null
        timePicker = null
        result.success(value)
    }

    private fun finishPicker(value: Map<String, Int>?) {
        val result = pending ?: return
        pending = null
        picker = null
        result.success(value)
    }

    private fun syncResetDirectory(directory: File) {
        val fd = Os.open(directory.path, OsConstants.O_RDONLY, 0)
        try { Os.fsync(fd) } finally { Os.close(fd) }
    }

    override fun onDestroy() {
        picker?.dismiss()
        finishPicker(null)
        timePicker?.dismiss()
        finishTimePicker(null)
        pendingContact?.success(null)
        pendingContact = null
        super.onDestroy()
    }
}
