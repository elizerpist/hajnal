package hu.elizerpist.hajnal

import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Rect
import android.os.SystemClock
import android.os.Trace
import android.util.Log
import android.view.InputDevice
import android.view.MotionEvent
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.UiDevice
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

@RunWith(AndroidJUnit4::class)
class V6BaselineTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val device = UiDevice.getInstance(instrumentation)

    private fun find(label: String): androidx.test.uiautomator.UiObject2 {
        val deadline = SystemClock.uptimeMillis() + 20000
        while (SystemClock.uptimeMillis() < deadline) {
            val result = device.findObject(By.textContains(label)) ?: device.findObject(By.descContains(label))
            if (result != null) return result
            Thread.sleep(100)
        }
        throw AssertionError("Missing $label")
    }

    // Semantics may be ahead of the image presented by the emulator. Require
    // both the expected semantic cells and their visible pixels, twice, before
    // sending any measurement input.
    private fun ready(scene: String, label: String): Pair<Rect, Rect> {
        val directory = context.getExternalFilesDir(null)!!
        val screenshot = File(directory, "v6-$label-before.png")
        val deadline = SystemClock.uptimeMillis() + 45000
        var previous: Pair<Rect, Rect>? = null
        var stable = 0
        while (SystemClock.uptimeMillis() < deadline) {
            val left = device.findObject(By.descContains("Nézet balra"))?.visibleBounds
            val right = device.findObject(By.descContains("Nézet jobbra"))?.visibleBounds
            val cells = mutableListOf<Pair<String, Boolean>>()
            if (scene == "empty") cells.add("7. sor, 5. oszlop, üres" to false)
            else cells.add("7. sor, 5. oszlop, kilátó" to true)
            if (scene in listOf("one", "three", "fifty")) cells.add("7. sor, 6. oszlop, foglalt" to true)
            if (scene in listOf("three", "fifty")) cells.add("7. sor, 8. oszlop, foglalt" to true)
            if (scene == "fifty") cells.add("4. sor, 7. oszlop, fényszövő" to true)
            val bounds = cells.map { (label, _) -> device.findObject(By.descContains(label))?.visibleBounds }
            val valid = left != null && right != null && left.width() > 0 && right.width() > 0 &&
                bounds.all { it != null && it.width() >= 30 && it.height() >= 30 } &&
                device.takeScreenshot(screenshot) && screenshotLooksReady(screenshot, bounds.filterNotNull(), cells.map { it.second })
            if (valid) {
                val current = Pair(Rect(left!!), Rect(right!!))
                stable = if (current == previous) stable + 1 else 1
                previous = current
                if (stable >= 2) {
                    device.dumpWindowHierarchy(File(directory, "v6-$label-before.xml"))
                    Log.i("V6Baseline", "READY scene=$label cells=${cells.map { it.first }} left=$left right=$right stable=$stable")
                    return current
                }
            } else {
                stable = 0
                previous = null
            }
            Thread.sleep(250)
        }
        throw AssertionError("Scene $scene never had stable arrows, expected semantic cells and matching rendered pixels")
    }

    private fun screenshotLooksReady(file: File, bounds: List<Rect>, occupied: List<Boolean>): Boolean {
        val image = BitmapFactory.decodeFile(file.path) ?: return false
        try {
            // These fixed points are open water in all five Basic/2D fixtures
            // at the explicitly configured 412x892 viewport. Light loading
            // backgrounds otherwise satisfy the occupied-cell art threshold.
            if (image.width != 412 || image.height != 892) return false
            val waterSamples = listOf(32 to 196, 60 to 196, 96 to 196, 32 to 235, 60 to 235, 96 to 235)
            if (waterSamples.any { (x, y) ->
                    val pixel = image.getPixel(x, y)
                    Color.green(pixel) - Color.red(pixel) <= 15 || Color.blue(pixel) <= 170
                }) return false
            return bounds.zip(occupied).all { (rect, hasArt) ->
                if (rect.left < 0 || rect.top < 0 || rect.right > image.width || rect.bottom > image.height) return@all false
                var artPixels = 0
                var waterPixels = 0
                for (y in rect.top until rect.bottom step 2) for (x in rect.left until rect.right step 2) {
                    val pixel = image.getPixel(x, y)
                    if (Color.red(pixel) >= Color.green(pixel) - 2) artPixels++
                    if (Color.green(pixel) - Color.red(pixel) > 15 && Color.blue(pixel) > 170) waterPixels++
                }
                if (hasArt) artPixels >= 40 else waterPixels >= 300
            }
        } finally { image.recycle() }
    }

    @Test fun measure() {
        val args = InstrumentationRegistry.getArguments()
        val scene = args.getString("scene") ?: throw AssertionError("Missing scene")
        val engine = args.getString("engine") ?: "basic"
        val perspective = args.getString("perspective") ?: "2d"
        val cards = args.getString("cards") ?: "shown"
        val shell = args.getString("shell") ?: "compact"
        require(engine in listOf("basic", "extended"))
        require(perspective in listOf("2d", "3d"))
        require(cards in listOf("shown", "hidden"))
        require(shell in listOf("compact", "fullscreen"))
        val label = if (args.getString("matrix") == "true") "$scene-$shell-$perspective-$engine-$cards" else scene
        val dbFile = File(context.filesDir, "hajnal.sqlite")
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.beginTransaction()
            try {
                db.execSQL("DELETE FROM water_tiles")
                db.execSQL("DELETE FROM water_milestones")
                if (scene == "fifty") {
                    val fixture = instrumentation.context.assets.open("v4_load_fixture.json").bufferedReader().use { JSONObject(it.readText()) }
                    val stations = fixture.getJSONArray("stations")
                    for (i in 0 until stations.length()) {
                        val station = stations.getJSONObject(i)
                        db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES (?,?,?,?,?)", arrayOf(station.getString("key"), station.getInt("column"), station.getInt("row"), station.getInt("size"), if (station.getString("key") == "lookout") 1 else 0))
                    }
                    val tiles = fixture.getJSONArray("tiles")
                    assertEquals(50, tiles.length())
                    for (i in 0 until tiles.length()) {
                        val tile = tiles.getJSONObject(i)
                        val variant = when (tile.getString("type")) {
                            "straight" -> "straight_meadow"
                            "curve" -> "curve_meadow"
                            "tee" -> "tee_glade"
                            else -> throw AssertionError("Unknown tile")
                        }
                        db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (?,?,?,?,?,?,1)", arrayOf(tile.getInt("column"), tile.getInt("row"), tile.getString("type"), tile.getInt("turns"), variant, i))
                    }
                } else if (scene != "empty") {
                    db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES ('lookout',4,6,1,1)")
                    val count = when (scene) { "root" -> 0; "one" -> 1; "three" -> 3; else -> throw AssertionError("Unknown scene $scene") }
                    repeat(count) { i ->
                        db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (?,6,'straight',0,'straight_meadow',?,1)", arrayOf(5 + i, i))
                    }
                }
                db.execSQL("UPDATE water_game SET revision=revision+1, tile_engine=?, perspective=?, show_station_cards=? WHERE id=1", arrayOf(engine, if (perspective == "3d") 1 else 0, if (cards == "shown") 1 else 0))
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK)
        intent.putExtra("trace-systrace", true)
        context.startActivity(intent)
        find("Mérföldkövek").click()
        repeat(4) {
            device.swipe(device.displayWidth / 2, device.displayHeight / 3, device.displayWidth / 2, device.displayHeight * 4 / 5, 15)
            device.waitForIdle()
        }
        if (shell == "fullscreen") {
            find("Teljes képernyős térkép").click()
            device.waitForIdle()
        }
        val (left, right) = ready(scene, label)
        Log.i("V6Baseline", "SCENE scene=$label left=$left right=$right clock=elapsedRealtimeNanos")
        repeat(61) { index ->
            val bounds = if (index % 2 == 0) right else left
            val x = bounds.centerX().toFloat()
            val y = bounds.centerY().toFloat()
            val downAt = SystemClock.uptimeMillis()
            val down = MotionEvent.obtain(downAt, downAt, MotionEvent.ACTION_DOWN, x, y, 0).apply { source = InputDevice.SOURCE_TOUCHSCREEN }
            Trace.beginSection("V6_DOWN_${label}_$index")
            Log.i("V6Baseline", "DOWN scene=$label id=$index ns=${SystemClock.elapsedRealtimeNanos()} uptimeMs=$downAt x=$x y=$y")
            assertTrue(instrumentation.uiAutomation.injectInputEvent(down, true))
            Trace.endSection()
            down.recycle()
            Thread.sleep(80)
            val upAt = SystemClock.uptimeMillis()
            val up = MotionEvent.obtain(downAt, upAt, MotionEvent.ACTION_UP, x, y, 0).apply { source = InputDevice.SOURCE_TOUCHSCREEN }
            Trace.beginSection("V6_UP_${label}_$index")
            Log.i("V6Baseline", "UP scene=$label id=$index ns=${SystemClock.elapsedRealtimeNanos()} uptimeMs=$upAt x=$x y=$y")
            assertTrue(instrumentation.uiAutomation.injectInputEvent(up, true))
            Trace.endSection()
            up.recycle()
            Thread.sleep(350)
        }
        device.waitForIdle()
        device.takeScreenshot(File(context.getExternalFilesDir(null), "v6-$label-before-fast.png"))
        repeat(16) { index ->
            val bounds = if (index % 2 == 0) left else right
            val x = bounds.centerX().toFloat()
            val y = bounds.centerY().toFloat()
            val downAt = SystemClock.uptimeMillis()
            val down = MotionEvent.obtain(downAt, downAt, MotionEvent.ACTION_DOWN, x, y, 0).apply { source = InputDevice.SOURCE_TOUCHSCREEN }
            Log.i("V6Baseline", "FAST_DOWN scene=$label id=$index ns=${SystemClock.elapsedRealtimeNanos()} uptimeMs=$downAt x=$x y=$y")
            assertTrue(instrumentation.uiAutomation.injectInputEvent(down, true))
            down.recycle()
            val upAt = SystemClock.uptimeMillis()
            val up = MotionEvent.obtain(downAt, upAt, MotionEvent.ACTION_UP, x, y, 0).apply { source = InputDevice.SOURCE_TOUCHSCREEN }
            Log.i("V6Baseline", "FAST_UP scene=$label id=$index ns=${SystemClock.elapsedRealtimeNanos()} uptimeMs=$upAt x=$x y=$y")
            assertTrue(instrumentation.uiAutomation.injectInputEvent(up, true))
            up.recycle()
        }
        device.waitForIdle()
        device.takeScreenshot(File(context.getExternalFilesDir(null), "v6-$label-after.png"))
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "v6-$label-after.xml"))
    }
}
