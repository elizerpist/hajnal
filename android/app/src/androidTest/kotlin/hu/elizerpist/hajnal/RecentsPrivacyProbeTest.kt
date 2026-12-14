package hu.elizerpist.hajnal

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.Until
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import kotlin.math.abs
import javax.xml.parsers.DocumentBuilderFactory

@RunWith(AndroidJUnit4::class)
class RecentsPrivacyProbeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val device = UiDevice.getInstance(instrumentation)
    private val directory get() = File(context.getExternalFilesDir(null), "privacy-v6").apply { mkdirs() }

    private fun hasOverview(file: File): Boolean {
        val nodes = DocumentBuilderFactory.newInstance().newDocumentBuilder()
            .parse(file).getElementsByTagName("node")
        return (0 until nodes.length).any {
            val attributes = nodes.item(it).attributes
            attributes.getNamedItem("resource-id")?.nodeValue?.endsWith(":id/overview_panel") == true &&
                attributes.getNamedItem("visible-to-user")?.nodeValue == "true"
        }
    }

    private fun openRecents(name: String) {
        assertTrue("Recents input must be accepted", device.pressRecentApps())
        val hierarchy = File(directory, "$name-ui.xml")
        val deadline = SystemClock.uptimeMillis() + 10000
        var entered: Boolean
        do {
            device.dumpWindowHierarchy(hierarchy)
            entered = hasOverview(hierarchy)
        } while (!entered && SystemClock.uptimeMillis() < deadline)
        if (!entered) device.takeScreenshot(File(directory, "$name-not-entered.png"))
        assertTrue("Launcher overview must be visible before sampling", entered)
    }

    // Normalized chroma survives the launcher's brightness/scrim filter.
    private fun matches(pixel: Int, expected: Int): Boolean {
        val r = pixel ushr 16 and 255
        val g = pixel ushr 8 and 255
        val b = pixel and 255
        val low = minOf(r, g, b)
        val high = maxOf(r, g, b)
        val span = high - low
        val er = expected ushr 16 and 255
        val eg = expected ushr 8 and 255
        val eb = expected and 255
        val referenceLow = minOf(er, eg, eb)
        val referenceSpan = maxOf(er, eg, eb) - referenceLow
        if (span < 20 || span * 4 < high || referenceSpan == 0) return false
        val tolerance = .08 * span * referenceSpan
        return abs((r - low) * referenceSpan - (er - referenceLow) * span) < tolerance &&
            abs((g - low) * referenceSpan - (eg - referenceLow) * span) < tolerance &&
            abs((b - low) * referenceSpan - (eb - referenceLow) * span) < tolerance
    }

    private fun verifyClassifier() {
        for (color in intArrayOf(0x00c8e8, 0xffcc00, 0x6d52ae, 0xff00b8, 0x44ee22)) {
            for (scale in doubleArrayOf(1.0, .8, .6)) {
                val dimmed = ((color ushr 16 and 255) * scale).toInt().shl(16) or
                    ((color ushr 8 and 255) * scale).toInt().shl(8) or
                    ((color and 255) * scale).toInt()
                assertTrue("Dimmed synthetic color must remain detectable", matches(dimmed, color))
            }
        }
        assertFalse(matches(0x999999, 0x44ee22))
        assertFalse(matches(0, 0x44ee22))
    }

    private fun capture(name: String): JSONObject {
        val file = File(directory, "$name.png")
        assertTrue(device.takeScreenshot(file))
        return classify(file)
    }

    private fun classify(file: File): JSONObject {
        val bitmap = BitmapFactory.decodeFile(file.path) ?: throw AssertionError("Missing ${file.name}")
        try {
            val pixels = IntArray(bitmap.width * bitmap.height)
            bitmap.getPixels(pixels, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)
            fun count(rgb: Int) = pixels.count { matches(it, rgb) }
            val a = count(0x00c8e8)
            val b = count(0xffcc00)
            val eye = count(0x6d52ae)
            val c = count(0xff00b8)
            val protectedPixels = count(0x44ee22)
            val minimumBackground = bitmap.width * bitmap.height / 100
            assertEquals("Protected synthetic content leaked in ${file.name}", 0, protectedPixels)
            return JSONObject().put("file", file.name).put("A_background_pixels", a)
                .put("B_drawable_pixels", b).put("B_eye_pixels", eye)
                .put("C_live_pixels", c).put("D_protected_pixels", protectedPixels)
                .put("source", when {
                    b > minimumBackground && eye > 8 -> "B_static_drawable_with_eye"
                    a > minimumBackground -> "A_task_background_only"
                    c > minimumBackground -> "C_live_cover"
                    else -> "safe_system_card_or_task_not_visible"
                })
        } finally { bitmap.recycle() }
    }

    @Test fun twoRoutesAndLockedReturn() {
        verifyClassifier()
        assertTrue("Probe needs Android 33+", Build.VERSION.SDK_INT >= 33)
        context.startActivity(Intent().setClassName(context.packageName,
            "${context.packageName}.RecentsPrivacyProbeActivity")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_MULTIPLE_TASK))
        assertTrue(device.wait(Until.hasObject(By.text("SYNTHETIC ONLY: protected content D")), 10000))
        val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val task = manager.appTasks.first { it.taskInfo.baseActivity?.className?.endsWith(".RecentsPrivacyProbeActivity") == true }
        val description = requireNotNull(task.taskInfo.taskDescription) { "Missing effective task metadata" }
        assertEquals(0xff00c8e8.toInt(), description.backgroundColor)
        assertEquals(context.applicationInfo.loadLabel(context.packageManager).toString(), description.label)
        val report = JSONObject().put("api", Build.VERSION.SDK_INT).put("model", Build.MODEL)
            .put("fingerprint", Build.FINGERPRINT).put("task_id", task.taskInfo.taskId)
            .put("effective_background", Integer.toHexString(description.backgroundColor))
            .put("effective_label", description.label)
            .put("expected_manifest_icon_resource", context.applicationInfo.icon)
        openRecents("direct-normal")
        val normalFrames = org.json.JSONArray()
        repeat(8) { normalFrames.put(capture("direct-normal-$it")) }
        report.put("direct_frames", normalFrames)
        // A fresh task permits a keyboard control without removing a cover or touching app data.
        context.startActivity(Intent().setClassName(context.packageName,
            "${context.packageName}.RecentsPrivacyProbeActivity")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_MULTIPLE_TASK))
        assertTrue(device.wait(Until.hasObject(By.text("SYNTHETIC ONLY: protected content D")), 10000))
        device.findObject(By.clazz("android.widget.EditText")).click()
        val imePackage = requireNotNull(Settings.Secure.getString(context.contentResolver,
            Settings.Secure.DEFAULT_INPUT_METHOD)).substringBefore('/')
        assertTrue("Real IME must be visible", device.wait(Until.hasObject(By.pkg(imePackage)), 10000))
        report.put("keyboard_package", imePackage)
        openRecents("direct-keyboard")
        val frames = org.json.JSONArray()
        repeat(8) { frames.put(capture("direct-keyboard-$it")) }
        report.put("keyboard_frames", frames)
        device.pressHome()
        context.startActivity(Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        assertTrue(device.wait(Until.hasObject(By.pkg("com.android.settings")), 10000))
        openRecents("from-other-app")
        // The Settings card is newest; expose the preceding synthetic task.
        device.swipe(device.displayWidth / 5, device.displayHeight / 2,
            device.displayWidth * 4 / 5, device.displayHeight / 2, 30)
        device.waitForIdle(1000)
        report.put("from_other_app", capture("from-other-app"))
        File(directory, "routes.json").writeText(report.toString(2))
        context.startActivity(Intent().setClassName(context.packageName,
            "${context.packageName}.RecentsPrivacyProbeActivity")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT))
        assertTrue(device.wait(Until.hasObject(By.text("C: LIVE SYNTHETIC COVER")), 10000))
        val locked = capture("locked-return")
        report.put("locked_cover_semantics_visible", true)
        report.put("locked_return", locked)
        File(directory, "routes.json").writeText(report.toString(2))
        device.pressHome()
    }

    @Test fun inspectProcessGoneCapture() {
        verifyClassifier()
        val file = File(directory, "process-gone.png")
        val result = classify(file)
        result.put("process_was_absent", File(directory, "process-gone.pid").readText().trim().isEmpty())
        assertTrue(result.getBoolean("process_was_absent"))
        File(directory, "process-gone.json").writeText(result.toString(2))
    }
}
