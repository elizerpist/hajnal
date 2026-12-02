package hu.elizerpist.hajnal

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import org.json.JSONObject

/** Install-time asset packs and APK assets both use Android's AssetManager. */
class DictationModels(private val context: Context, messenger: BinaryMessenger) {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val pending = ConcurrentHashMap<Int, AtomicBoolean>()
    private val channel = MethodChannel(messenger, "hu.elizerpist.hajnal/dictation_models")

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "cancel") {
                call.argument<Int>("attempt")?.let { pending[it]?.set(true) }
                result.success(null)
                return@setMethodCallHandler
            }
            if (call.method != "available" && call.method != "prepare") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val engine = call.argument<String>("engine")
            if (engine !in setOf("whisper_base", "whisper_small", "parakeet_v3")) {
                result.error("engine", "Invalid model identifier", null)
                return@setMethodCallHandler
            }
            val id = call.argument<Int>("attempt")
            if (call.method == "prepare" && id == null) {
                result.error("arguments", "Invalid attempt", null)
                return@setMethodCallHandler
            }
            val cancelled = AtomicBoolean(false)
            if (id != null && call.method == "prepare") pending[id] = cancelled
            worker.execute {
                try {
                    val files = entries(engine!!)
                    val value: Any = if (call.method == "available") {
                        files.all { item ->
                            context.assets.open(assetName(engine, item)).use {
                                it.available().toLong() == item.getLong("size") && it.read() >= 0
                            }
                        }
                    } else {
                        files.associate { item -> item.getString("name") to prepare(engine, item, cancelled).path }
                    }
                    main.post { result.success(value) }
                } catch (_: Exception) {
                    main.post { result.error("model", "Model unavailable or invalid", null) }
                } finally {
                    if (id != null) pending.remove(id, cancelled)
                }
            }
        }
    }

    private fun entries(engine: String): List<JSONObject> {
        val manifest = context.assets.open("dictation/manifest.json").bufferedReader().use { it.readText() }
        val json = JSONObject(manifest)
        require(json.getInt("version") == 1)
        val all = json.getJSONArray("files")
        val items = (0 until all.length()).map { all.getJSONObject(it) }
            .filter { it.getString("engine") == engine }
        require(items.size == if (engine == "parakeet_v3") 4 else 1)
        return items
    }

    private fun assetName(engine: String, item: JSONObject): String {
        val name = item.getString("name")
        require(name != "." && name != "..")
        require(name.matches(Regex("[A-Za-z0-9._-]+")))
        return "dictation/$engine/$name"
    }

    private fun digest(file: File, cancelled: AtomicBoolean): String {
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buffer = ByteArray(1024 * 1024)
            while (true) {
                check(!cancelled.get())
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun prepare(engine: String, item: JSONObject, cancelled: AtomicBoolean): File {
        val expected = item.getString("sha256")
        require(expected.matches(Regex("[a-f0-9]{64}")))
        val name = item.getString("name")
        val asset = assetName(engine, item)
        val directory = File(context.cacheDir, "dictation/$engine/$expected")
        check(directory.mkdirs() || directory.isDirectory)
        val target = File(directory, name)
        val size = item.getLong("size")
        if (target.isFile && target.length() == size && digest(target, cancelled) == expected) return target
        val temporary = File(directory, "$name.part")
        try {
            val hash = MessageDigest.getInstance("SHA-256")
            context.assets.open(asset).use { source ->
                temporary.outputStream().use { output ->
                    val buffer = ByteArray(1024 * 1024)
                    while (true) {
                        check(!cancelled.get())
                        val count = source.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                        hash.update(buffer, 0, count)
                    }
                    output.fd.sync()
                }
            }
            val actual = hash.digest().joinToString("") { "%02x".format(it) }
            check(!cancelled.get() && temporary.length() == size && actual == expected)
            check(temporary.renameTo(target))
            return target
        } finally {
            temporary.delete()
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        pending.values.forEach { it.set(true) }
        worker.shutdown()
    }
}
