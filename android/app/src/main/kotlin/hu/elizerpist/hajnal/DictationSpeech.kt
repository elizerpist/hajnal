package hu.elizerpist.hajnal

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class DictationSpeech(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "hu.elizerpist.hajnal/dictation_speech")
    private val main = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var attempt: Int? = null
    private var startResult: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "availability" -> availability(result)
                "start" -> {
                    val id = call.argument<Int>("attempt")
                    if (id == null) result.error("arguments", "Invalid attempt", null)
                    else start(id, result)
                }
                "finish" -> {
                    if (attempt != call.argument<Int>("attempt") || recognizer == null) {
                        result.error("inactive", "Recognition is not active", null)
                    } else {
                        recognizer?.stopListening()
                        result.success(null)
                    }
                }
                "cancel" -> {
                    if (attempt == call.argument<Int>("attempt")) close()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun intent() = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, "hu-HU")
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
    }

    private fun availability(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 31 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(context)) {
            result.success("unavailable")
            return
        }
        if (Build.VERSION.SDK_INT < 33) {
            result.success("unknown")
            return
        }
        var completed = false
        val probe = SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        fun complete(value: String) {
            if (completed) return
            completed = true
            probe.destroy()
            result.success(value)
        }
        main.postDelayed({ complete("unknown") }, 4000)
        try {
            probe.checkRecognitionSupport(intent(), context.mainExecutor, object : RecognitionSupportCallback {
                override fun onSupportResult(support: RecognitionSupport) {
                    val installed = support.installedOnDeviceLanguages.any {
                        it.equals("hu-HU", ignoreCase = true)
                    }
                    complete(if (installed) "available" else "unavailable")
                }
                override fun onError(error: Int) = complete("unknown")
            })
        } catch (_: Exception) { complete("unknown") }
    }

    private fun start(id: Int, result: MethodChannel.Result) {
        if (attempt != null) { result.error("busy", "Recognizer is busy", null); return }
        if (Build.VERSION.SDK_INT < 31 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(context)) {
            result.error("unavailable", "On-device recognizer unavailable", null); return
        }
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            result.error("permission", "Microphone permission denied", null); return
        }
        attempt = id
        startResult = result
        try {
            val speech = SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
            recognizer = speech
            speech.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    if (attempt != id) return
                    startResult?.success(null)
                    startResult = null
                }
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onError(error: Int) {
                    if (attempt != id) return
                    startResult?.error("recognition", "On-device recognizer failed", null)
                    startResult = null
                    channel.invokeMethod("event", mapOf("attempt" to id, "type" to "error", "code" to error))
                    close()
                }
                override fun onResults(results: Bundle?) {
                    if (attempt != id) return
                    val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull() ?: ""
                    channel.invokeMethod("event", mapOf("attempt" to id, "type" to "result", "text" to text))
                    close()
                }
                override fun onPartialResults(partialResults: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
            speech.startListening(intent())
            main.postDelayed({
                if (attempt == id && startResult != null) {
                    startResult?.error("timeout", "Recognizer did not start", null)
                    startResult = null
                    close()
                }
            }, 10000)
        } catch (_: Exception) {
            startResult?.error("recognition", "On-device recognizer failed", null)
            startResult = null
            close()
        }
    }

    fun close() {
        startResult?.error("cancelled", "Recognition cancelled", null)
        startResult = null
        attempt = null
        recognizer?.cancel()
        recognizer?.destroy()
        recognizer = null
    }
}
