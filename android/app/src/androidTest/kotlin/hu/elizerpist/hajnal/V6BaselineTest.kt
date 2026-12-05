package hu.elizerpist.hajnal

import android.content.Intent
import android.database.sqlite.SQLiteDatabase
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

    @Test fun measure() {
        val scene = InstrumentationRegistry.getArguments().getString("scene") ?: throw AssertionError("Missing scene")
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
                db.execSQL("UPDATE water_game SET revision=revision+1, tile_engine='basic', perspective=0, show_station_cards=1 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK)
        context.startActivity(intent)
        find("Mérföldkövek").click()
        repeat(4) {
            device.swipe(device.displayWidth / 2, device.displayHeight / 3, device.displayWidth / 2, device.displayHeight * 4 / 5, 15)
            device.waitForIdle()
        }
        val left = find("Nézet balra").visibleBounds
        val right = find("Nézet jobbra").visibleBounds
        assertTrue("left/right must be visible", left.width() > 0 && right.width() > 0)
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "v6-$scene-before.xml"))
        device.takeScreenshot(File(context.getExternalFilesDir(null), "v6-$scene-before.png"))
        Log.i("V6Baseline", "SCENE scene=$scene left=$left right=$right clock=elapsedRealtimeNanos")
        repeat(61) { index ->
            val bounds = if (index % 2 == 0) right else left
            val x = bounds.centerX().toFloat()
            val y = bounds.centerY().toFloat()
            val downAt = SystemClock.uptimeMillis()
            val down = MotionEvent.obtain(downAt, downAt, MotionEvent.ACTION_DOWN, x, y, 0).apply { source = InputDevice.SOURCE_TOUCHSCREEN }
            Trace.beginSection("V6_DOWN_${scene}_$index")
            Log.i("V6Baseline", "DOWN scene=$scene id=$index ns=${SystemClock.elapsedRealtimeNanos()} uptimeMs=$downAt x=$x y=$y")
            assertTrue(instrumentation.uiAutomation.injectInputEvent(down, true))
            Trace.endSection()
            down.recycle()
            Thread.sleep(80)
            val upAt = SystemClock.uptimeMillis()
            val up = MotionEvent.obtain(downAt, upAt, MotionEvent.ACTION_UP, x, y, 0).apply { source = InputDevice.SOURCE_TOUCHSCREEN }
            Trace.beginSection("V6_UP_${scene}_$index")
            Log.i("V6Baseline", "UP scene=$scene id=$index ns=${SystemClock.elapsedRealtimeNanos()} uptimeMs=$upAt x=$x y=$y")
            assertTrue(instrumentation.uiAutomation.injectInputEvent(up, true))
            Trace.endSection()
            up.recycle()
            Thread.sleep(350)
        }
        device.waitForIdle()
        device.takeScreenshot(File(context.getExternalFilesDir(null), "v6-$scene-after.png"))
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "v6-$scene-after.xml"))
    }
}
