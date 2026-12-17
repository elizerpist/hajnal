package hu.elizerpist.hajnal

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.DocumentsContract
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.Executors

/** Only this adapter crosses the system document boundary. Never receives plaintext. */
class BackupFiles(private val activity: Activity) {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null
    private var exportSource: File? = null
    @Volatile private var closed = false
    private var channel: MethodChannel? = null

    fun register(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "hu.elizerpist.hajnal/backup").also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (closed) { result.error("storage", "File operation unavailable", null); return@setMethodCallHandler }
                if (pending != null) { result.error("busy", "File operation in progress", null); return@setMethodCallHandler }
                when (call.method) {
                    "privateRoot" -> run(result) { root().path }
                    "availableBytes" -> run(result) { StatFs(root().path).availableBytes }
                    "syncPath" -> run(result) {
                        val file = privatePath(call.argument<String>("path"), backupOnly = false)
                        val directory = call.argument<Boolean>("directory") ?: false
                        sync(file, directory)
                        null
                    }
                    "pickBackup" -> {
                        pending = result
                        launch(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/octet-stream"
                        }, IMPORT)
                    }
                    "saveBackup" -> {
                        pending = result
                        worker.execute {
                            try {
                                val file = privatePath(call.argument<String>("path"), backupOnly = true)
                                require(file.name.endsWith(".hajnalbak") && file.length() in 1..LIMIT)
                                require(OsConstants.S_ISREG(Os.lstat(file.path).st_mode))
                                main.post {
                                    if (!closed) {
                                        exportSource = file
                                        launch(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                            addCategory(Intent.CATEGORY_OPENABLE)
                                            type = "application/octet-stream"
                                            val date = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ROOT).format(java.util.Date())
                                            putExtra(Intent.EXTRA_TITLE, "hajnal-$date.hajnalbak")
                                        }, EXPORT)
                                    }
                                }
                            } catch (error: Exception) { fail(error) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun root(): File {
        val directory = File(activity.noBackupFilesDir, "hajnal_backup")
        check(directory.isDirectory || directory.mkdirs())
        return privatePath(directory.path, backupOnly = false).also {
            check(OsConstants.S_ISDIR(Os.lstat(it.path).st_mode))
        }
    }

    private fun privatePath(path: String?, backupOnly: Boolean): File {
        require(!path.isNullOrEmpty())
        val requested = File(path).absoluteFile
        val file = requested.canonicalFile
        val sandbox = File(activity.applicationInfo.dataDir).absoluteFile
        val sandboxCanonical = sandbox.canonicalFile
        val lexicalRoot = if (requested.path.startsWith(sandbox.path + File.separator) || requested == sandbox) sandbox else sandboxCanonical
        require(requested == lexicalRoot || requested.path.startsWith(lexicalRoot.path + File.separator))
        require(requested.path.split(File.separatorChar).none { it == "." || it == ".." })
        // Inspect every component too: a symlink resolving back inside is still forbidden.
        var current: File? = requested
        while (current != null && current != lexicalRoot) {
            require(!OsConstants.S_ISLNK(Os.lstat(current.path).st_mode))
            current = current.parentFile
        }
        val allowed = if (backupOnly) root() else sandboxCanonical
        require(file == allowed || file.path.startsWith(allowed.path + File.separator))
        return file
    }

    private fun launch(intent: Intent, request: Int) {
        try { activity.startActivityForResult(intent, request) }
        catch (error: Exception) { fail(error) }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != IMPORT && requestCode != EXPORT) return false
        if (pending == null) return true
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            if (requestCode == EXPORT && uri != null) {
                worker.execute {
                    try { DocumentsContract.deleteDocument(activity.contentResolver, uri) } catch (_: Exception) { }
                    finish(false)
                }
                return true
            }
            finish(if (requestCode == EXPORT) false else null)
            return true
        }
        worker.execute {
            if (requestCode == IMPORT) importBackup(uri) else exportBackup(uri)
        }
        return true
    }

    private fun importBackup(uri: Uri) {
        var target: File? = null
        try {
            val directory = root()
            target = File(directory, "import-${UUID.randomUUID().toString().replace("-", "")}.hajnalbak")
            check(target.createNewFile())
            activity.contentResolver.openInputStream(uri).use { input ->
                requireNotNull(input)
                FileOutputStream(target).use { output ->
                    copy(input, output, directory)
                    output.fd.sync()
                }
            }
            sync(directory, true)
            if (closed) { target.delete(); return }
            finish(target.path)
        } catch (error: Exception) {
            target?.delete()
            fail(error)
        }
    }

    private fun exportBackup(uri: Uri) {
        try {
            val file = privatePath(exportSource?.path, backupOnly = true)
            val fd = Os.open(file.path, OsConstants.O_RDONLY or OsConstants.O_NOFOLLOW, 0)
            FileInputStream(fd).use { input ->
                val info = Os.fstat(fd)
                require(OsConstants.S_ISREG(info.st_mode) && info.st_size in 1..LIMIT)
                activity.contentResolver.openFileDescriptor(uri, "wt").use { destination ->
                    requireNotNull(destination)
                    android.os.ParcelFileDescriptor.AutoCloseOutputStream(destination).use { output ->
                        check(copy(input, output, null) == info.st_size)
                        output.flush()
                        // Remote providers may expose pipes rather than a regular file.
                        if (OsConstants.S_ISREG(Os.fstat(output.fd).st_mode)) output.fd.sync()
                    }
                }
            }
            finish(true)
        } catch (error: Exception) {
            try { DocumentsContract.deleteDocument(activity.contentResolver, uri) } catch (_: Exception) { }
            fail(error)
        }
    }

    private fun copy(input: InputStream, output: OutputStream, localDirectory: File?): Long {
        val buffer = ByteArray(64 * 1024)
        var total = 0L
        while (true) {
            check(!closed)
            val count = input.read(buffer)
            if (count < 0) break
            if (count == 0) continue
            total += count
            require(total <= LIMIT)
            if (localDirectory != null && StatFs(localDirectory.path).availableBytes < count) throw NoSpace()
            output.write(buffer, 0, count)
        }
        require(total > 0)
        return total
    }

    private fun sync(file: File, directory: Boolean) {
        val fd = Os.open(file.path, OsConstants.O_RDONLY or OsConstants.O_NOFOLLOW or OsConstants.O_NONBLOCK, 0)
        try {
            val mode = Os.fstat(fd).st_mode
            require(if (directory) OsConstants.S_ISDIR(mode) else OsConstants.S_ISREG(mode))
            Os.fsync(fd)
        } finally { Os.close(fd) }
        val parent = file.parentFile ?: return
        val parentFd = Os.open(parent.path, OsConstants.O_RDONLY or OsConstants.O_NOFOLLOW or OsConstants.O_NONBLOCK, 0)
        try {
            require(OsConstants.S_ISDIR(Os.fstat(parentFd).st_mode))
            Os.fsync(parentFd)
        } finally { Os.close(parentFd) }
    }

    private fun run(result: MethodChannel.Result, action: () -> Any?) {
        pending = result
        worker.execute { try { finish(action()) } catch (error: Exception) { fail(error) } }
    }

    private fun fail(error: Exception) {
        var cause: Throwable? = error
        var space = error is NoSpace
        while (cause != null) {
            if (cause is ErrnoException && cause.errno == OsConstants.ENOSPC) space = true
            cause = cause.cause
        }
        main.post {
            val result = pending
            pending = null
            exportSource = null
            result?.error(if (space) "space" else "storage", "File operation failed", null)
        }
    }

    private fun finish(value: Any?) {
        main.post {
            val result = pending
            pending = null
            exportSource = null
            result?.success(value)
        }
    }

    fun dispose() {
        closed = true
        channel?.setMethodCallHandler(null)
        pending?.error("storage", "File operation interrupted", null)
        pending = null
        worker.shutdown()
    }

    private class NoSpace : Exception()
    companion object {
        private const val LIMIT = 4294967296L
        private const val IMPORT = 49281
        private const val EXPORT = 49282
    }
}
