package hu.elizerpist.hajnal

import android.app.Activity
import android.content.Intent
import android.content.ClipboardManager
import android.content.Context
import android.content.res.Configuration
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteException
import android.graphics.BitmapFactory
import android.graphics.Color
import android.util.TypedValue
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
import androidx.test.runner.lifecycle.Stage
import androidx.test.uiautomator.By
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.Until
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TestWatcher
import org.junit.runner.Description
import org.junit.runner.RunWith
import org.json.JSONObject
import java.io.File
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.time.format.DateTimeFormatter
import java.util.Locale

@RunWith(AndroidJUnit4::class)
class StarterSmokeTest {
    private val device = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation())
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private val state = File(context.filesDir, "upgrade-before.txt")
    private val dbFile get() = File(context.filesDir, "hajnal.sqlite")
    @get:Rule val liveFailureEvidence = object : TestWatcher() {
        override fun failed(error: Throwable, description: Description) {
            println("Live failure in ${description.methodName}: $error")
            captureLiveUi("picker-water-upgrade-native-failure")
        }
    }
    // Instrumentation ends the target process: sample its real gfxinfo while
    // this same app process is still alive and interacting with the board.
    private fun gfxInfo(action: String): String {
        val fd = instrumentation.uiAutomation.executeShellCommand(
            "dumpsys gfxinfo ${context.packageName} $action")
        return android.os.ParcelFileDescriptor.AutoCloseInputStream(fd).bufferedReader().use { it.readText() }
    }
    private fun hasTargetFrameStats(output: String, pid: Int): Boolean =
        output.contains("** Graphics info for pid $pid [${context.packageName}] **")
    private fun assertTargetActivityResumed() {
        var resumed = false
        instrumentation.runOnMainSync {
            resumed = ActivityLifecycleMonitorRegistry.getInstance().getActivitiesInStage(Stage.RESUMED)
                .any { it.packageName == context.packageName }
        }
        assertTrue("Target Activity must remain resumed during frame profiling", resumed)
    }
    private fun beginLiveFrameStats(): Int {
        assertEquals("hu.elizerpist.hajnal", context.packageName)
        assertTargetActivityResumed()
        val pid = android.os.Process.myPid()
        assertTrue("gfxinfo must resolve the currently instrumented target process",
            hasTargetFrameStats(gfxInfo("framestats"), pid))
        val reset = gfxInfo("reset")
        assertFalse("gfxinfo reset must not target a missing process", reset.contains("No process found"))
        assertEquals(pid, android.os.Process.myPid())
        return pid
    }
    private fun finishLiveFrameStats(name: String, pid: Int) {
        assertTargetActivityResumed()
        val result = gfxInfo("framestats")
        File(context.getExternalFilesDir(null), name).writeText(
            "HAJNAL_TARGET package=${context.packageName} pid=$pid\n$result")
        assertEquals("The profiled process must remain the same", pid, android.os.Process.myPid())
        assertTrue("Missing target process in gfxinfo", hasTargetFrameStats(result, pid))
        val total = Regex("""Total frames rendered:\s*(\d+)""").find(result)?.groupValues?.get(1)?.toLongOrNull()
        assertTrue("The profile must contain rendered frames", total != null && total > 0)
        assertTrue("The profile must contain frame timing data", result.contains("---PROFILEDATA---"))
        assertTrue("The profile must contain at least one frame timing row",
            Regex("""(?m)^\d+,\d+,\d+,\d+,-?\d+(?:,\d+)*,?\s*$""").containsMatchIn(result))
    }
    private fun launch() {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK)
        context.startActivity(intent)
    }
    private fun find(label: String): androidx.test.uiautomator.UiObject2? {
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            val item = device.findObject(By.textContains(label)) ?: device.findObject(By.descContains(label))
            if (item != null) return item
            Thread.sleep(200)
        }
        return null
    }
    private fun resumeApp() {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
        context.startActivity(intent)
    }
    private fun click(label: String) { val view = find(label); assertNotNull("Missing $label", view); view!!.click() }
    private fun screenshot(name: String) {
        val file = File(context.filesDir, "$name.png")
        assertTrue(device.takeScreenshot(file))
        if (name.contains("upgrade")) file.copyTo(File(context.getExternalFilesDir(null), "$name.png"), overwrite = true)
    }
    private fun awaitDecodedRewardPhoto() {
        awaitDecodedPhoto("Rambópanda", "rambo_panda.png", "picker-water-upgrade-reward-reopen")
    }
    private fun awaitDecodedPhoto(label: String, asset: String, evidence: String) {
        val source = context.assets.open("flutter_assets/assets/artwork/milestones/rewards/$asset").use {
            BitmapFactory.decodeStream(it)
        } ?: throw AssertionError("Expected reward photo asset cannot be decoded")
        val reference = IntArray(source.width * source.height)
        source.getPixels(reference, 0, source.width, 0, 0, source.width, source.height)
        val file = File(context.filesDir, "$evidence.png")
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var matched = false
        try {
            while (android.os.SystemClock.elapsedRealtime() < deadline) {
                val image = device.findObject(By.clazz("android.widget.ImageView").desc(label))
                val bounds = image?.visibleBounds
                if (bounds != null && bounds.width() >= device.displayWidth * 8 / 10 &&
                    bounds.height() >= device.displayHeight * 8 / 10 &&
                    !device.hasObject(By.desc("Reset")) && !device.hasObject(By.text("Reset")) &&
                    !device.hasObject(By.desc("A kép nem tölthető be")) && device.takeScreenshot(file)) {
                    val screen = BitmapFactory.decodeFile(file.path)
                    if (screen != null) {
                        try {
                            val pixels = IntArray(screen.width * screen.height)
                            screen.getPixels(pixels, 0, screen.width, 0, 0, screen.width, screen.height)
                            matched = RewardPhotoVerifier.matches(pixels, screen.width, screen.height,
                                bounds.left, bounds.top, bounds.right, bounds.bottom,
                                reference, source.width, source.height)
                        } finally { screen.recycle() }
                    }
                    if (matched) break
                }
                Thread.sleep(100)
            }
            assertTrue("Reward viewer must show the decoded $label photo", matched)
            file.copyTo(File(context.getExternalFilesDir(null), file.name), overwrite = true)
            device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "$evidence-ui.xml"))
        } finally { source.recycle() }
    }
    private fun screenshotWelcomeWhenRendered() {
        val file = File(context.filesDir, "onboarding.png")
        val deadline = android.os.SystemClock.elapsedRealtime() + 15000
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            screenshot("onboarding")
            val image = BitmapFactory.decodeFile(file.path) ?: continue
            val sky = image.getPixel(image.width / 4, image.height / 8)
            val logo = image.getPixel(image.width * 200 / 412, image.height * 180 / 892)
            image.recycle()
            if (Color.red(sky) < 215 && Color.blue(sky) - Color.red(sky) > 20 &&
                Color.red(logo) < 80 && Color.blue(logo) < 150) return
        }
        fail("Welcome artwork and logo did not render before screenshot deadline")
    }
    private fun openPicker(name: String) {
        click("Dátum kiválasztása")
        assertNotNull(device.wait(Until.findObject(By.clazz("android.widget.DatePicker")), 10000))
        screenshot(name)
        instrumentation.runOnMainSync {
            val activity: Activity = ActivityLifecycleMonitorRegistry.getInstance().getActivitiesInStage(Stage.RESUMED).first()
            val value = TypedValue()
            assertTrue(activity.theme.resolveAttribute(android.R.attr.datePickerDialogTheme, value, true))
            val theme = if (value.resourceId != 0) activity.resources.getResourceName(value.resourceId) else value.toString()
            File(context.filesDir, "$name-theme.txt").writeText(theme)
            if (name.contains("upgrade")) File(context.getExternalFilesDir(null), "$name-theme.txt").writeText(theme)
            if (name != "picker-before-upgrade") {
                assertTrue("Framework Material dialog theme: $theme", theme.contains("Material", ignoreCase = true))
            }
            if (name == "picker-night") {
                assertEquals(Configuration.UI_MODE_NIGHT_YES, activity.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK)
            }
        }
    }
    // Fixture mutations have their own explicit read/write connection.
    private fun fixtureDatabase(): SQLiteDatabase =
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE)

    // Never let an observational connection change journal mode. Retry the
    // entire read only for identified journal, busy, or locked conflicts.
    private fun <T> inspectDatabase(read: (SQLiteDatabase) -> T): T =
        InspectionReadRetry.run(
            { SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use(read) },
            { error -> error is SQLiteException && InspectionReadRetry.isTransientJournal(error.message) },
            5000
        )

    private fun period(): String = inspectDatabase { sql ->
        sql.rawQuery("SELECT id, start_local_date, created_at_utc FROM recovery_periods WHERE closed_at_utc IS NULL", null).use { cursor ->
            assertTrue(cursor.moveToFirst())
            val result = "${cursor.getLong(0)}|${cursor.getString(1)}|${cursor.getLong(2)}"
            assertFalse(cursor.moveToNext())
            result
        }
    }
    private fun databaseInt(query: String): Int =
        inspectDatabase { db ->
            db.rawQuery(query, null).use { cursor ->
                assertTrue("No result for $query", cursor.moveToFirst())
                cursor.getInt(0)
            }
        }

    private fun awaitDatabase(query: String, expected: Int) {
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var actual = databaseInt(query)
        while (actual != expected && android.os.SystemClock.elapsedRealtime() < deadline) {
            Thread.sleep(100)
            actual = databaseInt(query)
        }
        assertEquals("Database did not reach expected state for $query", expected, actual)
    }

    // One physical tap must commit exactly one item. Never retry a missed tap:
    // retain its exact UI/DB evidence so an occlusion or lost action is diagnosable.
    private fun addStraightExactlyOnce(verifyMapLog: Boolean = false) {
        val query = "SELECT count FROM water_inventory WHERE type='straight'"
        val before = databaseInt(query)
        clickEnabledScrolling("Egyenes ×$before", exact = true)
        val evidence = File(context.getExternalFilesDir(null), "water-increment.txt")
        evidence.writeText("before=$before expected=${before + 1}\n")
        device.waitForIdle()
        clickEnabledScrolling("+1 lapka", exact = true)
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "water-increment-ui.xml"))
        try {
            awaitDatabase(query, before + 1)
            device.waitForIdle()
            if (verifyMapLog) {
                val report = copyMapReport("Készlet bővítése", "mentve")
                evidence.appendText("diagnostic=$report\n")
                assertTrue("The one tap must reach the selected straight stock command", report.contains("straight: $before → ${before + 1} · mentve"))
                assertTrue("The stock transaction must be observed", report.contains("tranzakció"))
                assertTrue("The live station image must have been submitted", report.lines().any { it.contains("Állomás") && it.contains("rajz beadva") })
            }
        } finally {
            evidence.appendText("after=${databaseInt(query)}\n")
            screenshot("water-increment")
        }
    }

    private fun startMapCapture() {
        clickEnabledScrolling("Diagnosztikai terminál", exact = true)
        val stop = device.findObject(By.textContains("Mérés leállítása"))
            ?: device.findObject(By.descContains("Mérés leállítása"))
        stop?.click()
        click("20 mp mérés indítása")
        click("Bezárás")
    }

    private fun copyMapReport(label: String, result: String): String {
        clickEnabledScrolling("Diagnosztikai terminál", exact = true)
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var reached = false
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            val row = device.findObject(By.textContains(label)) ?: device.findObject(By.descContains(label))
            val text = "${row?.text ?: ""} ${row?.contentDescription ?: ""}"
            if (text.contains(result)) { reached = true; break }
            Thread.sleep(100)
        }
        assertTrue("The map log did not reach $label: $result", reached)
        click("Másolás a vágólapra")
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val copyDeadline = android.os.SystemClock.elapsedRealtime() + 5000
        var report = ""
        while (android.os.SystemClock.elapsedRealtime() < copyDeadline) {
            report = clipboard.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString() ?: ""
            if (report.lines().any { it.contains(label) && it.contains(result) }) break
            Thread.sleep(100)
        }
        assertTrue("The copied map log did not contain $label: $result", report.lines().any { it.contains(label) && it.contains(result) })
        click("Bezárás")
        return report
    }

    private fun deployWaterStation(name: String, key: String, size: Int) {
        val directory = requireNotNull(context.getExternalFilesDir(null))
        for (suffix in listOf(".txt", "-before.png", "-before-ui.xml", "-after.png", "-after-ui.xml")) {
            File(directory, "water-station-$key-size-$size$suffix").delete()
        }
        clickEnabledScrolling("$name lerakása", exact = true)
        clickEnabledScrolling("${size}×${size}", exact = true, stationSizeEvidence = "$key-size-$size")
        awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='$key' AND size=$size", 1)
    }

    private fun rootExit(): Pair<Int, Int> = inspectDatabase { db ->
        db.rawQuery("SELECT \"column\"+size, \"row\" FROM water_milestones WHERE key='lookout'", null).use { c ->
            assertTrue("An explicitly deployed root is required", c.moveToFirst())
            Pair(c.getInt(0), c.getInt(1))
        }
    }

    private fun focusWaterCell(column: Int, row: Int) {
        boardVisible()
        for (label in listOf("Nézet balra", "Nézet felfelé")) repeat(13) {
            val arrow = find(label)
            assertNotNull("Camera action $label", arrow)
            if (arrow!!.isEnabled) { arrow.click(); device.waitForIdle() }
        }
        repeat((column - 3).coerceIn(-3, 10) + 3) { click("Nézet jobbra") }
        repeat((row - 3).coerceIn(-3, 10) + 3) { click("Nézet lefelé") }
    }

    private fun savedUpgradeExit(): Pair<Int, Int> {
        val parts = File(context.filesDir, "upgrade-root-exit.txt").readText().split(',')
        return Pair(parts[0].toInt(), parts[1].toInt())
    }

    // Historical D=3 witnesses use an explicit root, never the production default.
    // Deploy it through UI, leave the page, then move only this test fixture.
    private fun deployHistoricalRoot() {
        deployWaterStation("Kilátó", "lookout", 1)
        device.pressBack(); assertNotNull(find("Tiszta napok"))
        fixtureDatabase().use { db ->
            db.beginTransaction()
            try {
                db.execSQL("UPDATE water_milestones SET \"column\"=4, \"row\"=6 WHERE key='lookout'")
                db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        click("Mérföldkövek")
    }

    private fun returnFromWaterToDashboard() {
        // Back closes an optional local panel first, then the compact route.
        repeat(3) {
            if (device.hasObject(By.textContains("Tiszta napok")) ||
                device.hasObject(By.descContains("Tiszta napok"))) return
            device.pressBack()
            device.waitForIdle()
            if (device.wait(Until.hasObject(By.textContains("Tiszta napok")), 2000) ||
                device.hasObject(By.descContains("Tiszta napok"))) return
        }
        assertNotNull("Back must leave the water route after closing local UI", find("Tiszta napok"))
    }

    private fun boardVisible() {
        repeat(4) {
            device.swipe(device.displayWidth / 2, device.displayHeight / 3,
                device.displayWidth / 2, device.displayHeight * 4 / 5, 15)
            device.waitForIdle()
        }
    }

    private fun visibleViewport(): IntArray? {
        val pattern = java.util.regex.Pattern.compile("^\\d+–\\d+\\. oszlop\\s+\\d+–\\d+\\. sor$")
        val node = device.findObject(By.desc(pattern)) ?: return null
        if (node.visibleBounds.isEmpty) return null
        return CameraViewportVerifier.parse(node.contentDescription)
    }

    private fun assertViewportStep(label: String, before: IntArray, dx: Int, dy: Int): IntArray {
        click(label)
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var after = visibleViewport()
        while (!CameraViewportVerifier.movedOne(before, after, dx, dy) &&
            android.os.SystemClock.elapsedRealtime() < deadline) {
            Thread.sleep(100)
            after = visibleViewport()
        }
        assertTrue("$label must move the visible viewport one cell: ${before.contentToString()} -> ${after?.contentToString()}",
            CameraViewportVerifier.movedOne(before, after, dx, dy))
        return after!!
    }

    private fun captureLiveUi(name: String) {
        try {
            val directory = requireNotNull(context.getExternalFilesDir(null))
            if (!device.takeScreenshot(File(directory, "$name.png"))) {
                println("Could not capture live screenshot: $name")
            }
            device.dumpWindowHierarchy(File(directory, "$name-ui.xml"))
        } catch (error: Exception) {
            println("Could not capture live UI $name: $error")
        }
    }

    private fun resetWaterBoard() {
        val evidence = File(requireNotNull(context.getExternalFilesDir(null)), "water-reset.txt")
        evidence.writeText("")
        click("Reset")
        val title = By.desc("Visszaállítod a pályát?")
        val confirmation = By.clazz("android.widget.Button").desc("Pálya visszaállítása")
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var tapped = false
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            val button = device.findObject(confirmation)
            val bounds = button?.visibleBounds
            if (device.hasObject(title) && button != null && button.isEnabled && button.isClickable &&
                bounds != null && !bounds.isEmpty && bounds.left >= 0 && bounds.right <= device.displayWidth &&
                bounds.top >= 80 && bounds.bottom <= device.displayHeight - 48) {
                // Require a stationary, fully visible dialog before the one physical tap.
                Thread.sleep(100)
                val stable = device.findObject(confirmation)
                if (!device.hasObject(title) || stable == null || !stable.isEnabled ||
                    !stable.isClickable || stable.visibleBounds != bounds) continue
                captureLiveUi("water-reset-before")
                val live = device.findObject(confirmation)
                if (!device.hasObject(title) || live == null || !live.isEnabled ||
                    !live.isClickable || live.visibleBounds != bounds) continue
                val x = bounds.centerX(); val y = bounds.centerY()
                evidence.appendText("bounds=$bounds tap=($x,$y) elapsedRealtimeNanos=${android.os.SystemClock.elapsedRealtimeNanos()}\n")
                val result = device.click(x, y)
                evidence.appendText("tapResult=$result\n")
                tapped = true
                assertTrue("Reset confirmation tap injection failed", result)
                break
            }
            Thread.sleep(100)
        }
        if (!tapped) captureLiveUi("water-reset-before")
        assertTrue("Reset dialog and its confirmation button did not become ready", tapped)
        val closed = device.wait(Until.gone(title), 20000)
        captureLiveUi("water-reset-after")
        evidence.appendText("dialogClosed=$closed\n")
        assertTrue("Reset confirmation must close the dialog", closed)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
    }

    private fun reclaimLegacyBoard(expectedStock: Int) {
        val decision = By.desc("Visszaveszem a lapkákat")
        click("Visszaveszem a lapkákat")
        val closed = device.wait(Until.gone(decision), 20000)
        if (!closed) captureLiveUi("water-recovery-after")
        assertTrue("Legacy recovery dialog must close after acceptance", closed)
        // Wait for the UI's reloaded refund before opening a second SQLite connection.
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var refunded = false
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            if (device.hasObject(By.text("$expectedStock lapka")) || device.hasObject(By.desc("$expectedStock lapka"))) {
                refunded = true
                break
            }
            Thread.sleep(100)
        }
        captureLiveUi("water-recovery-after")
        assertTrue("Legacy recovery must visibly refund both tiles", refunded)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", 1)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='curve'", 1)
        awaitDatabase("SELECT legacy_recovery_required FROM water_game WHERE id=1", 0)
    }

    private fun awaitDashboardAfterWater() {
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            val dashboard = device.hasObject(By.textContains("Tiszta napok")) ||
                device.hasObject(By.descContains("Tiszta napok"))
            val waterHeader = device.hasObject(By.text("Reset")) ||
                device.hasObject(By.descContains("Reset")) ||
                device.hasObject(By.descContains("Pálya visszaállítása"))
            if (dashboard && !waterHeader) return
            Thread.sleep(200)
        }
        captureLiveUi("picker-water-upgrade-dashboard-missing")
        fail("Dashboard did not appear after the previous water route closed")
    }

    private fun openWaterFromDashboard() {
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var button: androidx.test.uiautomator.UiObject2? = null
        while (button == null && android.os.SystemClock.elapsedRealtime() < deadline) {
            button = device.findObject(By.descContains("Mérföldkövek").clickable(true))
                ?: device.findObject(By.textContains("Mérföldkövek").clickable(true))
            if (button == null) Thread.sleep(200)
        }
        if (button == null) captureLiveUi("picker-water-upgrade-dashboard-missing")
        assertNotNull("Clickable dashboard milestones button", button)
        val target = button!!
        println("Dashboard milestones button: enabled=${target.isEnabled} bounds=${target.visibleBounds}")
        if (!target.isEnabled || target.visibleBounds.isEmpty) {
            captureLiveUi("picker-water-upgrade-dashboard-missing")
            fail("Dashboard milestones button is not available for a tap")
        }
        target.click()
        if (find("Reset") == null) {
            captureLiveUi("picker-water-upgrade-reopen-missing")
            fail("Water route did not reopen from the dashboard")
        }
    }

    private fun tapVisibleCinema(label: String) {
        boardVisible()
        val view = find(label)
        if (view == null) captureLiveUi("picker-water-upgrade-cinema-missing")
        assertNotNull("Visible cinema screen: $label", view)
        val bounds = view!!.visibleBounds
        assertFalse("Cinema screen has no visible hit area", bounds.isEmpty)
        assertTrue("Cinema tap is obscured by system navigation", bounds.centerY() < device.displayHeight - 56)
        assertTrue(device.click(bounds.centerX(), bounds.centerY()))
        device.waitForIdle()
    }

    private fun selectRoadTarget(column: Int, row: Int) {
        val preview = "${row + 1}. sor, ${column + 1}. oszlop, előnézet"
        if (!device.hasObject(By.desc(preview)) && !device.hasObject(By.text(preview))) {
            click("${row + 1}. sor, ${column + 1}. oszlop, választható útvég")
        }
        assertNotNull("Selected road preview must be on the requested cell", find(preview))
    }

    private fun placeStraight(column: Int, row: Int) {
        val evidencePrefix = "water-placement-c$column-r$row"
        val directory = requireNotNull(context.getExternalFilesDir(null))
        for (suffix in listOf(".txt", "-selected.png", "-selected-ui.xml", "-before.png", "-before-ui.xml", "-after.png", "-after-ui.xml")) {
            File(directory, "$evidencePrefix$suffix").delete()
        }
        boardVisible()
        selectRoadTarget(column, row)
        captureLiveUi("$evidencePrefix-selected")
        clickEnabledScrolling("Lerakom a lapkát", placementPrefix = evidencePrefix)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=$column AND \"row\"=$row AND type='straight'", 1)
    }

    private fun menuOnboarding() { click("Menü"); click("Onboarding"); assertNotNull(find("Csak a mai nap.")) }
    private fun clickScrolling(label: String) {
        repeat(5) {
            val item = device.findObject(By.textContains(label)) ?: device.findObject(By.descContains(label))
            if (item != null && !item.visibleBounds.isEmpty) { item.click(); return }
            val width = device.displayWidth; val height = device.displayHeight
            device.swipe(width / 2, height * 4 / 5, width / 2, height / 3, 20)
            device.waitForIdle()
        }
        click(label)
    }
    private fun capturePlacementTap(safeTop: Int, safeBottom: Int, evidencePrefix: String = "picker-water-upgrade-placement", label: String = "Lerakom a lapkát") {
        val directory = requireNotNull(context.getExternalFilesDir(null))
        val evidence = File(directory, "$evidencePrefix.txt")
        fun snapshot(stage: String) {
            captureLiveUi("$evidencePrefix-$stage")
            try {
                inspectDatabase { db ->
                    for (query in listOf(
                        "SELECT revision FROM water_game WHERE id=1",
                        "SELECT * FROM water_tiles ORDER BY \"row\", \"column\"",
                        "SELECT * FROM water_inventory ORDER BY type",
                        "SELECT * FROM water_milestones ORDER BY key"
                    )) {
                        db.rawQuery(query, null).use { cursor ->
                            evidence.appendText("$stage query=$query columns=${cursor.columnNames.joinToString()}\n")
                            while (cursor.moveToNext()) {
                                evidence.appendText("$stage row=${(0 until cursor.columnCount).joinToString { cursor.getString(it) ?: "NULL" }}\n")
                            }
                        }
                    }
                }
            } catch (error: Exception) {
                evidence.appendText("$stage database-error=$error\n")
            }
        }
        evidence.writeText("")
        snapshot("before")
        try {
            val live = device.findObject(By.text(label)) ?: device.findObject(By.desc(label))
            assertNotNull("$label disappeared before the single tap", live)
            val bounds = live!!.visibleBounds
            assertTrue("Placement button must be enabled and visible", live.isEnabled && !bounds.isEmpty)
            val x = bounds.centerX()
            val y = bounds.centerY()
            assertTrue("Entire placement button must avoid system bars",
                bounds.left >= 0 && bounds.right <= device.displayWidth &&
                    bounds.top > safeTop && bounds.bottom <= safeBottom)
            evidence.appendText("bounds=$bounds tap=($x,$y) elapsedRealtimeNanos=${android.os.SystemClock.elapsedRealtimeNanos()}\n")
            val result = device.click(x, y)
            evidence.appendText("tapResult=$result\n")
            assertTrue("Placement tap injection failed", result)
            device.waitForIdle()
        } finally {
            snapshot("after")
        }
    }
    private fun captureStationSizeTap(label: String, stationSizeEvidence: String, bounds: android.graphics.Rect, safeTop: Int, safeBottom: Int) {
        val evidence = File(requireNotNull(context.getExternalFilesDir(null)), "water-station-$stationSizeEvidence.txt")
        val x = bounds.centerX(); val y = bounds.centerY()
        evidence.writeText("label=$label bounds=$bounds safeTop=$safeTop safeBottom=$safeBottom tap=($x,$y)\n")
        captureLiveUi("water-station-$stationSizeEvidence-before")
        try {
            val live = device.findObject(By.text(label)) ?: device.findObject(By.desc(label))
            assertNotNull("Station size button disappeared before tap: $label", live)
            assertTrue("Station size button moved or became disabled before tap: $label",
                live!!.isEnabled && live.visibleBounds == bounds)
            val result = device.click(x, y)
            evidence.appendText("tapResult=$result elapsedRealtimeNanos=${android.os.SystemClock.elapsedRealtimeNanos()}\n")
            assertTrue("Station size tap injection failed", result)
            device.waitForIdle()
        } finally {
            captureLiveUi("water-station-$stationSizeEvidence-after")
        }
    }

    private fun clickEnabledScrolling(label: String, exact: Boolean = false, placementEvidence: Boolean = false, stationSizeEvidence: String? = null, placementPrefix: String? = null) {
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        var missingSwipes = 0
        val density = context.resources.displayMetrics.density
        val safeTop = kotlin.math.ceil(80 * density).toInt()
        val minimumTouch = kotlin.math.ceil(48 * density).toInt()
        val safeBottom = device.displayHeight - minimumTouch
        val archiveReward = label in setOf(
            "Rambópanda", "A nagy fogás", "Fényszövő",
            "Befőzött hajnal", "A gróf tükre", "Bástyalépés"
        )
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            val item = if (exact) device.findObject(By.text(label)) ?: device.findObject(By.desc(label))
                else device.findObject(By.textContains(label)) ?: device.findObject(By.descContains(label))
            val bounds = item?.visibleBounds
            val fullySafe = bounds != null && !bounds.isEmpty &&
                bounds.left >= 0 && bounds.right <= device.displayWidth &&
                bounds.top > safeTop && bounds.bottom <= safeBottom
            val largeEnough = bounds != null && (!(archiveReward || stationSizeEvidence != null) ||
                (bounds.width() >= minimumTouch && bounds.height() >= minimumTouch))
            if (item != null && bounds != null && fullySafe && largeEnough) {
                if (item.isEnabled) {
                    println("Clicking $label at $bounds")
                    if (label == "Kertmozi lerakása") {
                        screenshot("picker-water-upgrade-cinema-before")
                        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "picker-water-upgrade-cinema-before-ui.xml"))
                    }
                    val live = if (exact) device.findObject(By.text(label)) ?: device.findObject(By.desc(label)) else item
                    if (live == null || !live.isEnabled || live.visibleBounds != bounds) continue
                    if (label == "+1 lapka") {
                        File(context.getExternalFilesDir(null), "water-increment.txt").appendText("bounds=$bounds enabled=${live.isEnabled}\n")
                        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "water-increment-before-ui.xml"))
                    }
                    if (placementEvidence || placementPrefix != null) capturePlacementTap(safeTop, safeBottom, placementPrefix ?: "picker-water-upgrade-placement", label)
                    else if (stationSizeEvidence != null) captureStationSizeTap(label, stationSizeEvidence, bounds, safeTop, safeBottom)
                    else if (label == "+1 lapka" || label.startsWith("Egyenes ×")) {
                        var button: androidx.test.uiautomator.UiObject2? = live
                        while (button != null && !button.isClickable) button = button.parent
                        if (button == null || !button.isEnabled) { Thread.sleep(200); continue }
                        val actualBounds = button.visibleBounds
                        if (actualBounds.isEmpty || actualBounds.top <= safeTop || actualBounds.bottom > safeBottom) { Thread.sleep(200); continue }
                        button.click()
                    } else live.click()
                    device.waitForIdle(); return
                }
                Thread.sleep(200)
            } else {
                // A missing item can be above the viewport after a previous action.
                val down = if (bounds == null) (missingSwipes++ / 2) % 2 == 1 else bounds.top <= safeTop
                val from = if (down) device.displayHeight / 3 else device.displayHeight * 4 / 5
                val to = if (down) device.displayHeight * 4 / 5 else device.displayHeight / 3
                // Stay inside the scroll view and clear of the system edge gesture.
                device.swipe(24, from, 24, to, 20)
                device.waitForIdle()
            }
        }
        if (label == "Kertmozi lerakása") {
            screenshot("picker-water-upgrade-cinema-before")
            device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "picker-water-upgrade-cinema-before-ui.xml"))
        }
        screenshot("picker-water-upgrade-button-timeout")
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "picker-water-upgrade-button-timeout-ui.xml"))
        fail("Button did not become visible and enabled: $label")
    }
    private fun newCalendar(editing: Boolean) {
        if (editing) menuOnboarding()
        click(if (editing) "Beállítások áttekintése" else "Kezdjük el")
        click("Tovább"); click("Értem, tovább")
        assertNotNull(find("Válaszd ki a kezdőnapot"))
    }
    private fun finishOnboarding(editing: Boolean) {
        clickScrolling("Tovább")
        clickScrolling("Később írom meg")
        if (device.findObject(By.text("Tovább")) != null || device.findObject(By.desc("Tovább")) != null) {
            clickScrolling("Tovább")
            clickScrolling("Most kihagyom")
        }
        clickScrolling(if (editing) "Módosítások mentése" else "Mentés és indulás")
        assertNotNull(find("Tiszta napok"))
    }
    private fun installArtworkFixture() {
        val directory = File(context.filesDir, "artwork").apply { mkdirs() }
        val file = File(directory, "artwork-upgrade-fixture.img")
        context.assets.open("flutter_assets/assets/artwork/dashboard/placeholder.png").use { input -> file.outputStream().use { input.copyTo(it) } }
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.execSQL("INSERT OR REPLACE INTO artwork_overrides(role, filename, revision) VALUES (?, ?, ?)", arrayOf("dashboard.default", file.name, "upgrade-fixture"))
        }
        assertTrue(file.length() > 0)
    }
    private fun assertArtwork() {
        val file = File(context.filesDir, "artwork/artwork-upgrade-fixture.img")
        assertTrue(file.length() > 0)
        inspectDatabase { db ->
            db.rawQuery("SELECT filename, revision FROM artwork_overrides WHERE role = 'dashboard.default'", null).use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals(file.name, cursor.getString(0))
                assertEquals("upgrade-fixture", cursor.getString(1))
            }
        }
    }

    @Test fun nativePickerPersistenceAndNavigation() {
        launch(); assertNotNull(find("Csak a mai nap.")); screenshotWelcomeWhenRendered()
        newCalendar(false); screenshot("picker-open"); clickScrolling("Ma")
        device.setOrientationLeft(); device.waitForIdle(); assertNotNull(find("Válaszd ki a kezdőnapot"))
        device.setOrientationNatural(); device.waitForIdle(); assertNotNull(find("Válaszd ki a kezdőnapot"))
        finishOnboarding(false)
        click("Mérföldkövek")
        awaitDatabase("SELECT COUNT(*) FROM water_game WHERE id=1 AND tile_engine='extended'", 1)
        val firstRevision = databaseInt("SELECT revision FROM water_game WHERE id=1")
        click("Basic")
        awaitDatabase("SELECT COUNT(*) FROM water_game WHERE id=1 AND tile_engine='basic'", 1)
        click("Extended")
        awaitDatabase("SELECT COUNT(*) FROM water_game WHERE id=1 AND tile_engine='extended'", 1)
        awaitDatabase("SELECT revision FROM water_game WHERE id=1", firstRevision)
        device.pressBack(); assertNotNull(find("Tiszta napok"))
        screenshot("dashboard-closed")
        val card = find("Napi összegzés"); assertNotNull(card)
        val bounds = card!!.visibleBounds
        assertTrue(device.swipe(bounds.centerX(), bounds.centerY(), bounds.centerX(), bounds.centerY() - 100, 20))
        assertNotNull("Summary panel did not open after drag", find("Amit gyakorlok"))
        screenshot("dashboard-open"); device.pressBack()
        newCalendar(true); click("Bezárás")
    }

    @Test fun prepareSponsorContactPicker() {
        launch(); assertNotNull(find("Tiszta napok"))
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.execSQL("UPDATE onboarding_profiles SET modules = modules | 2 WHERE id = 1")
            db.execSQL("INSERT OR REPLACE INTO sponsor_contacts (id, name, phone) VALUES (1, ?, ?)", arrayOf("Teszt szponzor", "+36123456"))
        }
    }

    @Test fun nativeSponsorContactPickerCancel() {
        launch(); assertNotNull(find("Tiszta napok"))
        click("Menü"); click("Szponzor"); click("Teszt szponzor")
        assertNotNull(find("Szponzor adatai"))
        click("Telefonszám")
        val deadline = android.os.SystemClock.elapsedRealtime() + 15000
        var pickerPackage: String? = null
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            val current = device.currentPackageName
            if (current != null && current.endsWith(".contacts")) { pickerPackage = current; break }
            Thread.sleep(200)
        }
        assertNotNull("System contact picker did not open", pickerPackage)
        device.pressBack()
        assertNotNull("App did not return to sponsor details", find("Szponzor adatai"))
        inspectDatabase { db ->
            db.rawQuery("SELECT name, phone FROM sponsor_contacts WHERE id=1", null).use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals("Teszt szponzor", cursor.getString(0))
                assertEquals("+36123456", cursor.getString(1))
                assertFalse(cursor.moveToNext())
            }
        }
    }

    @Test fun verifyRelaunch() {
        launch(); assertNotNull(find("Tiszta napok")); assertNotNull(find("0"))
    }

    @Test fun nightPicker() {
        launch(); assertNotNull(find("Tiszta napok")); newCalendar(true)
        screenshot("picker-night"); click("Bezárás")
    }

    private fun calendarDensity(name: String) {
        launch(); assertNotNull(find("Tiszta napok")); newCalendar(true)
        clickScrolling("Ma")
        val now = LocalDate.now(); val previous = now.minusDays(1)
        if (previous.month != now.month) clickScrolling("Előző hónap")
        val label = previous.format(DateTimeFormatter.ofPattern("yyyy. MMMM d.", Locale("hu", "HU")))
        clickScrolling(label)
        assertNotNull("Selected day is rendered", device.wait(Until.findObject(By.descContains(label).selected(true)), 10000))
        if (previous.month != now.month) clickScrolling("Következő hónap")
        screenshot(name); click("Bezárás")
    }

    @Test fun calendarDensity160() = calendarDensity("calendar-density160")
    @Test fun calendarDensity240() = calendarDensity("calendar-density240")

    private fun digit(value: String) {
        val key = device.wait(Until.findObject(By.desc(value)), 5000)
            ?: device.wait(Until.findObject(By.text(value)), 5000)
        assertNotNull("Missing PIN digit", key); key!!.click()
    }
    private fun enterPin() { for (value in listOf("1", "2", "3", "4", "5", "6")) digit(value) }

    @Test fun appLockPinAndBackground() {
        launch(); assertNotNull(find("Tiszta napok"))
        click("Menü"); click("Alkalmazászár"); click("Csak PIN")
        enterPin(); device.waitForIdle(); Thread.sleep(500); screenshot("lock-real-setup"); click("Tovább")
        assertNotNull(find("Ismételd")); enterPin(); click("Tovább")
        assertNotNull(find("PIN módosítása"))
        device.pressHome(); Thread.sleep(1000); resumeApp()
        assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        assertNotNull(find("PIN módosítása"))
        click("Kikapcsolva"); assertNotNull(find("Azonosítás")); enterPin(); click("Feloldás")
        assertNotNull(find("Zárolás minden visszatéréskor"))
    }

    @Test fun launcherIcon() {
        device.pressHome(); device.waitForIdle()
        val size = device.displayWidth to device.displayHeight
        device.swipe(size.first / 2, size.second * 9 / 10, size.first / 2, size.second / 4, 20)
        device.waitForIdle()
        val icon = device.wait(Until.findObject(By.descContains("Hajnal")), 10000)
            ?: device.wait(Until.findObject(By.textContains("Hajnal")), 10000)
        assertNotNull("Installed Hajnal launcher icon", icon)
        screenshot("lock-launcher")
    }

    private fun extraState(): String = inspectDatabase { sql ->
        listOf(
            "SELECT motivation, modules, completed FROM onboarding_profiles WHERE id=1",
            "SELECT name, phone FROM sponsor_contacts WHERE id=1",
            "SELECT mode, credential_slot FROM lock_settings WHERE id=1"
        ).joinToString("|") { query ->
            sql.rawQuery(query, null).use { cursor ->
                assertTrue(cursor.moveToFirst())
                (0 until cursor.columnCount).joinToString(":") { cursor.getString(it) ?: "" }
            }
        }
    }

    @Test fun prepareUpgrade() {
        launch(); newCalendar(false); screenshot("picker-before-upgrade")
        File(context.getExternalFilesDir(null), "picker-before-upgrade-theme.txt").writeText("Flutter inline calendar")
        clickScrolling("Ma"); finishOnboarding(false)
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.execSQL("UPDATE onboarding_profiles SET motivation=?, modules=? WHERE id=1", arrayOf("Upgrade teszt", 3))
            db.execSQL("INSERT OR REPLACE INTO sponsor_contacts (id,name,phone) VALUES (1,?,?)", arrayOf("Teszt szponzor", "+36123456"))
            val version = db.rawQuery("PRAGMA user_version", null).use { c -> c.moveToFirst(); c.getInt(0) }
            InstrumentationRegistry.getArguments().getString("expectedWaterVersion")?.let {
                assertEquals("Unexpected source schema", it.toInt(), version)
            }
            File(context.filesDir, "upgrade-water-version.txt").writeText(version.toString())
            val shift = if (version < 14) 0 else 3
            if (version >= 16) {
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (?,?, 'straight',0,'straight_meadow',0,1),(?,?, 'curve',1,'curve_meadow',0,1)",
                    arrayOf(1 + shift, 3 + shift, 4 + shift, 6 + shift))
            } else {
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns) VALUES (?,?, 'straight',0),(?,?, 'curve',1)",
                    arrayOf(1 + shift, 3 + shift, 4 + shift, 6 + shift))
            }
            if (version >= 15) {
                // An earned but unopened old reward must survive the signed update.
                db.execSQL("INSERT OR REPLACE INTO water_rewards (key,shown) VALUES ('rambo_panda',0)")
            }
            db.execSQL("INSERT OR REPLACE INTO water_inventory (type,count) VALUES ('straight',0),('curve',0)")
        }
        click("Menü"); click("Alkalmazászár"); click("Csak PIN")
        enterPin(); click("Tovább"); enterPin(); click("Tovább")
        assertNotNull(find("PIN módosítása")); device.pressBack(); assertNotNull(find("Tiszta napok"))
        installArtworkFixture(); state.writeText(period()); assertArtwork()
        File(context.filesDir, "upgrade-extra-before.txt").writeText(extraState())
    }

    @Test fun prepareValidV16Upgrade() {
        prepareUpgrade()
        awaitDatabase("PRAGMA user_version", 16)
        fixtureDatabase().use { db ->
            db.beginTransaction()
            try {
                db.execSQL("DELETE FROM water_tiles")
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (5,6,'straight',0,'straight_meadow',71,1),(6,6,'straight',0,'straight_meadow',72,1),(7,6,'straight',0,'straight_meadow',73,1)")
                db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES ('garden_cinema',8,5,2,1)")
                db.execSQL("UPDATE water_game SET placement_serial=73, revision=19, tile_engine='extended' WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        assertValidV16Rows()
        File(context.filesDir, "valid-v16-water-before.txt").writeText(v16WaterSnapshot())
    }

    private fun v16WaterSnapshot(): String = inspectDatabase { db ->
        listOf(
            "SELECT id,revision,perspective,tile_engine,board_seed,placement_serial FROM water_game ORDER BY id",
            "SELECT \"column\",\"row\",type,turns,variant_id,visual_seed,art_version FROM water_tiles ORDER BY \"column\",\"row\"",
            "SELECT key,\"column\",\"row\",size,reached FROM water_milestones WHERE key!='lookout' ORDER BY key",
            "SELECT type,count FROM water_inventory ORDER BY type",
            "SELECT key,shown FROM water_rewards ORDER BY key"
        ).joinToString("\n") { query ->
            db.rawQuery(query, null).use { c ->
                val rows = mutableListOf<String>()
                while (c.moveToNext()) rows.add((0 until c.columnCount).joinToString("|") { c.getString(it) ?: "NULL" })
                rows.joinToString(";")
            }
        }
    }

    private fun assertValidV16Rows() {
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 3)
        for (x in 5..7) awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=$x AND \"row\"=6 AND type='straight' AND turns=0 AND variant_id='straight_meadow' AND visual_seed=${x + 66} AND art_version=1", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND \"column\"=8 AND \"row\"=5 AND size=2 AND reached=1", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_game WHERE id=1 AND placement_serial=73 AND revision=19 AND tile_engine='extended'", 1)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", 0)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='curve'", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key='rambo_panda' AND shown=0", 1)
    }

    private fun v17WaterSnapshot(): String = inspectDatabase { db ->
        listOf(
            "SELECT id,revision,perspective,tile_engine,board_seed,placement_serial,show_station_cards,legacy_recovery_required FROM water_game ORDER BY id",
            "SELECT \"column\",\"row\",type,turns,variant_id,visual_seed,art_version FROM water_tiles ORDER BY \"column\",\"row\"",
            "SELECT key,\"column\",\"row\",size,reached FROM water_milestones ORDER BY key",
            "SELECT type,count FROM water_inventory ORDER BY type",
            "SELECT key,shown FROM water_rewards ORDER BY key"
        ).joinToString("\n") { query ->
            db.rawQuery(query, null).use { cursor ->
                val rows = mutableListOf<String>()
                while (cursor.moveToNext()) rows.add((0 until cursor.columnCount).joinToString("|") { cursor.getString(it) ?: "NULL" })
                rows.joinToString(";")
            }
        }
    }

    @Test fun prepareV17Onboarding() {
        launch(); newCalendar(false); screenshot("picker-before-upgrade")
        File(context.getExternalFilesDir(null), "picker-before-upgrade-theme.txt").writeText("Flutter inline calendar")
        clickScrolling("Ma"); finishOnboarding(false)
        assertNotNull(find("Tiszta napok"))
    }

    // Called only after shell force-stops the target; no Activity or app DB connection.
    @Test fun prepareValidV17Upgrade() {
        fixtureDatabase().use { db ->
            db.rawQuery("PRAGMA user_version", null).use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals(17, cursor.getInt(0))
            }
            db.beginTransaction()
            try {
                db.execSQL("UPDATE onboarding_profiles SET motivation=?, modules=? WHERE id=1", arrayOf("Upgrade teszt", 3))
                db.execSQL("INSERT OR REPLACE INTO sponsor_contacts (id,name,phone) VALUES (1,?,?)", arrayOf("Teszt szponzor", "+36123456"))
                db.execSQL("DELETE FROM water_tiles")
                db.execSQL("DELETE FROM water_milestones")
                db.execSQL("DELETE FROM water_rewards")
                db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES ('lookout',2,7,1,1),('garden_cinema',6,7,1,1),('holdsteg',10,10,2,0)")
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (3,7,'straight',0,'straight_meadow',71,1),(4,7,'straight',0,'straight_meadow',72,1),(5,7,'straight',0,'straight_meadow',73,1)")
                db.execSQL("INSERT INTO water_rewards (key,shown) VALUES ('rambo_panda',1),('holdsteg_nagy_fogas',0)")
                db.execSQL("INSERT OR REPLACE INTO water_inventory (type,count) VALUES ('straight',5),('curve',2),('tee',1)")
                db.execSQL("UPDATE water_game SET revision=19,perspective=0,tile_engine='extended',board_seed=314159,placement_serial=73,show_station_cards=1,legacy_recovery_required=0 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        installArtworkFixture()
        val snapshot = v17WaterSnapshot()
        File(context.filesDir, "v6-valid-v17-water-before.txt").writeText(snapshot)
        File(context.getExternalFilesDir(null), "v6-valid-v17-water-before.txt").writeText(snapshot)
    }

    @Test fun finishV17UpgradePreparation() {
        launch(); assertNotNull(find("Tiszta napok"))
        click("Menü"); click("Alkalmazászár"); click("Csak PIN")
        enterPin(); click("Tovább"); enterPin(); click("Tovább")
        assertNotNull(find("PIN módosítása")); device.pressBack(); assertNotNull(find("Tiszta napok"))
        state.writeText(period()); assertArtwork()
        File(context.filesDir, "upgrade-extra-before.txt").writeText(extraState())
    }

    @Test fun verifyValidV17Upgrade() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        assertEquals(state.readText(), period()); assertArtwork()
        assertEquals(File(context.filesDir, "upgrade-extra-before.txt").readText(), extraState())
        awaitDatabase("PRAGMA user_version", 18)
        val snapshot = v17WaterSnapshot()
        File(context.getExternalFilesDir(null), "v6-valid-v17-water-after.txt").writeText(snapshot)
        assertEquals("Every original v17 board, inventory and reward value survives signed upgrade", File(context.filesDir, "v6-valid-v17-water-before.txt").readText(), snapshot)
        click("Mérföldkövek")
        assertNotNull("Migrated cinema remains reachable", find("Kertmozi, Rambópanda megnyitása"))
        screenshot("picker-water-upgrade-v6-valid-v17")
    }

    @Test fun prepareValidV18Upgrade() {
        fixtureDatabase().use { db ->
            db.rawQuery("PRAGMA user_version", null).use { cursor ->
                assertTrue(cursor.moveToFirst()); assertEquals(18, cursor.getInt(0))
            }
            db.beginTransaction()
            try {
                db.execSQL("UPDATE onboarding_profiles SET motivation=?, modules=? WHERE id=1", arrayOf("Upgrade teszt", 3))
                db.execSQL("INSERT OR REPLACE INTO sponsor_contacts (id,name,phone) VALUES (1,?,?)", arrayOf("Teszt szponzor", "+36123456"))
                db.execSQL("DELETE FROM water_tiles")
                db.execSQL("DELETE FROM water_milestones")
                db.execSQL("DELETE FROM water_rewards")
                db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES ('lookout',2,7,1,1),('vampirkastely',6,7,1,1)")
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (3,7,'straight',0,'straight_meadow',71,1),(4,7,'straight',0,'straight_meadow',72,1),(5,7,'straight',0,'straight_meadow',73,1)")
                db.execSQL("INSERT INTO water_rewards (key,shown) VALUES ('rambo_panda',1),('vampir_tukor',0),('vampir_hajnal',1),('vampir_bastya',0)")
                db.execSQL("INSERT OR REPLACE INTO water_inventory (type,count) VALUES ('straight',5),('curve',2),('tee',1)")
                db.execSQL("UPDATE water_game SET revision=19,perspective=0,tile_engine='extended',board_seed=314159,placement_serial=73,show_station_cards=1,legacy_recovery_required=0 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        installArtworkFixture()
        val snapshot = v17WaterSnapshot()
        File(context.filesDir, "v7-valid-v18-water-before.txt").writeText(snapshot)
        File(context.getExternalFilesDir(null), "v7-valid-v18-water-before.txt").writeText(snapshot)
    }

    @Test fun verifyValidV18Upgrade() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        assertEquals(state.readText(), period()); assertArtwork()
        assertEquals(File(context.filesDir, "upgrade-extra-before.txt").readText(), extraState())
        awaitDatabase("PRAGMA user_version", 18)
        val snapshot = v17WaterSnapshot()
        File(context.getExternalFilesDir(null), "v7-valid-v18-water-after.txt").writeText(snapshot)
        assertEquals("V18 board, inventory and individually shown rewards survive signed upgrade", File(context.filesDir, "v7-valid-v18-water-before.txt").readText(), snapshot)
        click("Mérföldkövek")
        boardVisible()
        assertEquals("Opening the migrated board preserves its original state", snapshot, v17WaterSnapshot())
        clickEnabledScrolling("A gróf tükre", exact = true)
        assertNotNull("An old earned photo opens after upgrade", find("Vissza"))
    }

    private val v6CastleKeys = "'vampir_tukor','vampir_hajnal','vampir_bastya'"
    private fun v6CastleSize(): Int =
        (InstrumentationRegistry.getArguments().getString("castleSize") ?: error("Missing castleSize")).toInt().also {
            require(it in 1..3)
        }
    private fun openV6Water() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        click("Mérföldkövek")
    }

    @Test fun prepareV6CastleSize() {
        val size = v6CastleSize(); val keys = v6CastleKeys
        openV6Water()
        resetWaterBoard()
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
        if (size > 1) {
            awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys)", 3)
            awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys) AND shown=1", 3)
        }
    }

    // Each DB-only step is preceded by shell force-stop, never by in-process force-stop.
    @Test fun clearV6CastleRewards() {
        fixtureDatabase().use { db -> db.execSQL("DELETE FROM water_rewards WHERE key IN ($v6CastleKeys)") }
    }
    @Test fun deployV6Lookout() { openV6Water(); deployWaterStation("Kilátó", "lookout", 1) }
    @Test fun relocateV6Lookout() {
        fixtureDatabase().use { db ->
            db.beginTransaction()
            try {
                db.execSQL("UPDATE water_milestones SET \"column\"=2, \"row\"=7 WHERE key='lookout'")
                assertEquals(1, db.compileStatement("SELECT changes()").use { it.simpleQueryForLong().toInt() })
                db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
    }
    @Test fun deployV6Castle() { openV6Water(); deployWaterStation("Vámpírkastély", "vampirkastely", v6CastleSize()) }
    @Test fun relocateV6Castle() {
        val size = v6CastleSize()
        fixtureDatabase().use { db ->
            db.beginTransaction()
            try {
                db.execSQL("UPDATE water_milestones SET \"column\"=6, \"row\"=? WHERE key='vampirkastely'", arrayOf(8 - size))
                assertEquals(1, db.compileStatement("SELECT changes()").use { it.simpleQueryForLong().toInt() })
                db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
    }
    @Test fun verifyV6CastleSizesRewardsAndCamera() {
        val size = v6CastleSize(); val keys = v6CastleKeys
        openV6Water()
        println("V6_D3_FIXTURE size=$size root=(2,7) castle=(6,${8 - size}) paths=(3,7),(4,7),(5,7); stations deployed through UI before relocation")
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys)", 0)
        while (databaseInt("SELECT count FROM water_inventory WHERE type='straight'") < 3) addStraightExactlyOnce()
        focusWaterCell(5, 7)
        placeStraight(3, 7); placeStraight(4, 7)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys)", 0)
        awaitDatabase("SELECT reached FROM water_milestones WHERE key='vampirkastely'", 0)
        placeStraight(5, 7)
        awaitDatabase("SELECT reached FROM water_milestones WHERE key='vampirkastely'", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys)", 3)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys) AND shown=1", 0)

        // Disconnect through the map; the archive stays earned while its card locks.
        boardVisible(); click("8. sor, 5. oszlop, foglalt")
        clickEnabledScrolling("Törlés", exact = true, placementPrefix = "water-placement-c4-r7-delete")
        awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=4 AND \"row\"=7", 0)
        awaitDatabase("SELECT reached FROM water_milestones WHERE key='vampirkastely'", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys)", 3)
        focusWaterCell(6, 7); boardVisible()
        val castlePhotos = listOf("A gróf tükre", "Befőzött hajnal", "Bástyalépés")
        for (photo in castlePhotos) {
            assertNotNull("Disconnected castle photo must be locked: $photo", find("Vámpírkastély, $photo jutalomkártya, zárolva"))
        }

        // Direct archive opening starts on the requested second photograph.
        clickEnabledScrolling("Befőzött hajnal", exact = true)
        awaitDatabase("SELECT shown FROM water_rewards WHERE key='vampir_hajnal'", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys) AND shown=1", 1)
        assertNull("The photo does not display a title", device.findObject(By.text("Befőzött hajnal")))
        captureV5State("picker-water-upgrade-v6-castle-${size}x${size}-photo-second")
        device.pressBack()
        focusWaterCell(4, 7); placeStraight(4, 7)
        awaitDatabase("SELECT reached FROM water_milestones WHERE key='vampirkastely'", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys)", 3)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys) AND shown=1", 1)
        clickEnabledScrolling("A gróf tükre", exact = true)
        awaitDatabase("SELECT shown FROM water_rewards WHERE key='vampir_tukor'", 1)
        device.pressBack()
        clickEnabledScrolling("Bástyalépés", exact = true)
        awaitDatabase("SELECT shown FROM water_rewards WHERE key='vampir_bastya'", 1)
        device.pressBack()
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys) AND shown=1", 3)

        focusWaterCell(6, 7); boardVisible()
        if (size == 3) captureV5State("picker-water-upgrade-v7-castle-cards")
        for ((photo, photoKey) in castlePhotos.zip(listOf("tukor", "hajnal", "bastya"))) {
            tapVisibleCinema("Vámpírkastély, $photo jutalomkártya, megnyitás")
            assertNotNull("Reached castle card opens $photo", find("Vissza"))
            assertNotNull("The selected photo must be displayed", find(photo))
            if (size == 3) awaitDecodedPhoto(photo, "vampir_$photoKey.png", "picker-water-upgrade-v7-castle-$photoKey")
            device.swipe(device.displayWidth * 4 / 5, device.displayHeight / 2,
                device.displayWidth / 5, device.displayHeight / 2, 20)
            device.waitForIdle()
            assertNotNull("A sideways swipe must not change the selected photo", find(photo))
            device.pressBack()
        }
        if (size == 3) {
            boardVisible()
            click("Nagyítás"); click("Nagyítás")
            assertFalse("Zoom in is disabled at 2×", find("Nagyítás")!!.isEnabled)
            click("Kicsinyítés"); click("Kicsinyítés")
            assertTrue("Zoom out is enabled at 1×", find("Kicsinyítés")!!.isEnabled)
            click("Kicsinyítés"); click("Kicsinyítés")
            assertFalse("Zoom out is disabled at 0.5×", find("Kicsinyítés")!!.isEnabled)
            click("Nagyítás"); click("Nagyítás")
            click("Nézet jobbra"); click("Nézet balra")
            click("Teljes képernyős térkép")
            assertNotNull("Fullscreen camera remains interactive", find("Nagyítás"))
            click("Nagyítás")
            captureV5State("picker-water-upgrade-v6-castle-fullscreen-zoom")
            click("Kompakt térkép")
        }
        if (size != 3) return
        resetWaterBoard()
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ($keys) AND shown=1", 3)
        for (label in listOf("A gróf tükre", "Befőzött hajnal", "Bástyalépés")) {
            clickEnabledScrolling(label, exact = true)
            assertNotNull("Earned photo remains openable after board reset", find("Vissza"))
            device.pressBack()
        }
        captureV5State("picker-water-upgrade-v6-castle-after-reset")
    }

    // Fixture writes happen only after the shell has stopped the app process.
    @Test fun prepareV7Frontier() {
        fixtureDatabase().use { db ->
            db.beginTransaction()
            try {
                db.execSQL("DELETE FROM water_tiles")
                db.execSQL("DELETE FROM water_milestones")
                db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES ('lookout',2,7,1,1)")
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (3,7,'straight',0,'straight_meadow',71,1),(4,7,'curve',3,'curve_meadow',72,1)")
                db.execSQL("INSERT OR REPLACE INTO water_inventory (type,count) VALUES ('straight',13),('curve',11),('tee',8)")
                db.execSQL("UPDATE water_game SET revision=revision+1,perspective=0,show_station_cards=1 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
    }

    @Test fun deployV7FrontierCastle() {
        openV6Water()
        deployWaterStation("Vámpírkastély", "vampirkastely", 3)
    }

    @Test fun relocateV7FrontierCastle() {
        fixtureDatabase().use { db ->
            db.beginTransaction()
            try {
                db.execSQL("UPDATE water_milestones SET \"column\"=2,\"row\"=9 WHERE key='vampirkastely'")
                assertEquals(1, db.compileStatement("SELECT changes()").use { it.simpleQueryForLong().toInt() })
                db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
    }

    @Test fun verifyV7FrontierTap() {
        openV6Water()
        focusWaterCell(2, 9)
        click("10. sor, 3. oszlop, vámpírkastély")
        clickEnabledScrolling("Bezárás", exact = true)
        focusWaterCell(4, 8)
        captureLiveUi("picker-water-upgrade-v7-frontier")
        tapVisibleCinema("9. sor, 5. oszlop, választható útvég")
        clickEnabledScrolling("Kanyar ×11", exact = true)
        clickEnabledScrolling("Forgatás", exact = true)
        clickEnabledScrolling("Lerakom a lapkát", exact = true)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=4 AND \"row\"=8 AND type='curve'", 1)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='curve'", 10)
    }

    @Test fun verifyV7Stations() {
        openV6Water()
        for ((name, key) in listOf("Léghajókikötő" to "leghajokikoto", "Viharkertész" to "viharkertesz")) {
            for (size in 1..3) {
                resetWaterBoard()
                deployWaterStation("Kilátó", "lookout", 1)
                if (key == "leghajokikoto" && size == 1) {
                    boardVisible()
                    tapVisibleCinema("Kilátó jutalomkártya, megnyitás")
                    awaitDecodedPhoto("Kilátó", "kilato_hajnal.png", "picker-water-upgrade-v7-lookout-photo")
                    device.pressBack()
                }
                deployWaterStation(name, key, size)
                if (size == 3) {
                    boardVisible()
                    captureLiveUi("picker-water-upgrade-v7-$key")
                }
            }
        }
        resetWaterBoard()
        deployWaterStation("Kilátó", "lookout", 1)
        deployWaterStation("Fényszövő", "fenyszovo", 3)
        val directory = requireNotNull(context.getExternalFilesDir(null))
        for (suffix in listOf(".png", "-ui.xml")) {
            File(directory, "water-station-fenyszovo-size-3-before$suffix")
                .copyTo(File(directory, "picker-water-upgrade-v7-weaver-picker$suffix"), overwrite = true)
        }
        boardVisible()
        captureV5State("picker-water-upgrade-v7-weaver-2d")
        click("Nézet · 2D")
        awaitDatabase("SELECT perspective FROM water_game WHERE id=1", 1)
        assertNotNull(find("Nézet · 3D"))
        captureV5State("picker-water-upgrade-v7-weaver-3d")
    }

    @Test fun verifyValidV16Upgrade() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        assertEquals(state.readText(), period()); assertArtwork()
        assertEquals(File(context.filesDir, "upgrade-extra-before.txt").readText(), extraState())
        awaitDatabase("PRAGMA user_version", 18)
        assertValidV16Rows()
        assertEquals("Every original v16 water value must survive the signed update/relaunch", File(context.filesDir, "valid-v16-water-before.txt").readText(), v16WaterSnapshot())
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 2)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='lookout' AND \"column\"=4 AND \"row\"=6 AND size=1 AND reached=1", 1)
        awaitDatabase("SELECT legacy_recovery_required FROM water_game WHERE id=1", 0)
        click("Mérföldkövek")
        assertNotNull(find("Kertmozi, Rambópanda megnyitása"))
        screenshot("v5-valid-v16-upgrade")
        device.pressBack()
        awaitDashboardAfterWater()
    }

    @Test fun verifyValidV16RelaunchAndReset() {
        verifyValidV16Upgrade()
        openWaterFromDashboard()
        tapVisibleCinema("Kertmozi, Rambópanda megnyitása")
        awaitDatabase("SELECT shown FROM water_rewards WHERE key='rambo_panda'", 1)
        device.pressBack()
        resetWaterBoard()
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", 3)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key='rambo_panda' AND shown=1", 1)
        deployWaterStation("Kilátó", "lookout", 2)
        val (column, row) = rootExit()
        focusWaterCell(column, row)
        placeStraight(column, row)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", 2)
        clickEnabledScrolling("Rambópanda"); assertNotNull(find("Vissza")); device.pressBack()
        screenshot("v5-valid-v16-upgrade-reset-root")
    }

    @Test fun verifyUpgradeAndCorrect() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        assertNotNull(find("Tiszta napok")); assertEquals(state.readText(), period()); assertArtwork()
        assertEquals(File(context.filesDir, "upgrade-extra-before.txt").readText(), extraState())
        newCalendar(true); screenshot("picker-after-upgrade")
        File(context.getExternalFilesDir(null), "picker-after-upgrade-theme.txt").writeText("Flutter inline calendar")
        val year = LocalDate.now().year
        val yearButton = device.wait(Until.findObject(By.desc("$year.")), 10000)
            ?: device.wait(Until.findObject(By.text("$year.")), 10000)
        assertNotNull("Quick year selector", yearButton); yearButton!!.click()
        click("${year - 1}.")
        assertEquals(state.readText(), period())
        val chosen = LocalDate.of(year - 1, LocalDate.now().month, 15)
            .format(DateTimeFormatter.ofPattern("yyyy. MMMM d.", Locale("hu", "HU")))
        clickScrolling(chosen)
        finishOnboarding(true)
        val before = state.readText().split('|'); val after = period().split('|')
        assertEquals(before[0], after[0]); assertEquals(before[2], after[2]); assertNotEquals(before[1], after[1])
        val days = ChronoUnit.DAYS.between(LocalDate.parse(after[1]), LocalDate.now()).coerceAtLeast(0)
        assertNotNull(find(days.toString())); assertArtwork()
        assertEquals(File(context.filesDir, "upgrade-extra-before.txt").readText(), extraState())
        inspectDatabase { db ->
            db.rawQuery("SELECT \"column\", \"row\", type, turns FROM water_tiles ORDER BY \"column\"", null).use { cursor ->
                assertTrue(cursor.moveToFirst()); assertEquals(4, cursor.getInt(0)); assertEquals(6, cursor.getInt(1)); assertEquals("straight", cursor.getString(2)); assertEquals(0, cursor.getInt(3))
                assertTrue(cursor.moveToNext()); assertEquals(7, cursor.getInt(0)); assertEquals(9, cursor.getInt(1)); assertEquals("curve", cursor.getString(2)); assertEquals(1, cursor.getInt(3)); assertFalse(cursor.moveToNext())
            }
        }
        val previousWaterVersion = File(context.filesDir, "upgrade-water-version.txt").readText().toInt()
        if (previousWaterVersion >= 15) {
            awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key='rambo_panda' AND shown=0", 1)
        }
        if (previousWaterVersion < 16) {
            awaitDatabase("SELECT COUNT(*) FROM water_game WHERE id=1 AND tile_engine='basic'", 1)
        }
        awaitDatabase("PRAGMA user_version", 18)
        awaitDatabase("SELECT legacy_recovery_required FROM water_game WHERE id=1", 1)
        val expectedRefundStock = databaseInt("SELECT COALESCE(SUM(count),0) FROM water_inventory") + 2
        click("Mérföldkövek"); reclaimLegacyBoard(expectedRefundStock)
        startMapCapture()
        deployWaterStation("Kilátó", "lookout", 1)
        val (exitColumn, exitRow) = rootExit()
        File(context.filesDir, "upgrade-root-exit.txt").writeText("$exitColumn,$exitRow")
        addStraightExactlyOnce(verifyMapLog = true); focusWaterCell(exitColumn, exitRow)
        selectRoadTarget(exitColumn, exitRow)
        device.waitForIdle(); Thread.sleep(500)
        screenshot("picker-water-upgrade-preview")
        inspectDatabase { db ->
            db.rawQuery("SELECT COUNT(*) FROM water_tiles", null).use { cursor ->
                assertTrue(cursor.moveToFirst()); assertEquals("Preview must not persist a tile", 0, cursor.getInt(0))
            }
        }
        startMapCapture()
        clickEnabledScrolling("Lerakom a lapkát", placementEvidence = true)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=$exitColumn AND \"row\"=$exitRow", 1)
        boardVisible()
        assertNotNull(find("${exitRow + 1}. sor, ${exitColumn + 1}. oszlop, foglalt")); device.waitForIdle(); Thread.sleep(500)
        screenshot("picker-water-upgrade-placed")
        val rendered = copyMapReport("Lerakás", "rajz beadva")
        assertTrue("The saved road image must have been submitted", rendered.lines().any { it.contains("Lerakás") && it.contains("rajz beadva") })
        inspectDatabase { db ->
            db.rawQuery("SELECT type, turns FROM water_tiles WHERE \"column\"=$exitColumn AND \"row\"=$exitRow", null).use { cursor ->
                assertTrue("HUMAN tile placement was not saved", cursor.moveToFirst())
                assertEquals("straight", cursor.getString(0)); assertEquals(0, cursor.getInt(1))
            }
            db.rawQuery("SELECT count FROM water_inventory WHERE type='straight'", null).use { cursor ->
                assertTrue(cursor.moveToFirst()); assertEquals(1, cursor.getInt(0))
            }
        }
        returnFromWaterToDashboard()
        File(context.filesDir, "upgrade-after.txt").writeText(period())
    }

    @Test fun verifyCorrectedRelaunch() {
        val (exitColumn, exitRow) = savedUpgradeExit()
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        assertNotNull(find("Tiszta napok"))
        click("Mérföldkövek"); focusWaterCell(exitColumn, exitRow); assertNotNull(find("${exitRow + 1}. sor, ${exitColumn + 1}. oszlop, foglalt"))
        device.pressBack(); assertNotNull(find("Tiszta napok"))
        assertEquals(File(context.filesDir, "upgrade-after.txt").readText(), period()); assertArtwork()
        assertEquals(File(context.filesDir, "upgrade-extra-before.txt").readText(), extraState())
        inspectDatabase { db ->
            db.rawQuery("SELECT type, turns FROM water_tiles WHERE \"column\"=$exitColumn AND \"row\"=$exitRow", null).use { cursor ->
                assertTrue("Tile must survive restart", cursor.moveToFirst())
                assertEquals("straight", cursor.getString(0)); assertEquals(0, cursor.getInt(1))
            }
            db.rawQuery("SELECT count FROM water_inventory WHERE type='straight'", null).use { cursor ->
                assertTrue(cursor.moveToFirst()); assertEquals(1, cursor.getInt(0))
            }
            db.rawQuery("SELECT start_local_date, closed_at_utc FROM recovery_periods WHERE id = -20250101", null).use { cursor ->
                assertTrue("Signed test build is missing the test period", cursor.moveToFirst())
                assertEquals("2025-01-01", cursor.getString(0)); assertFalse(cursor.isNull(1))
                assertFalse(cursor.moveToNext())
            }
            for (table in listOf("survival_notes", "daily_reflections")) {
                db.rawQuery("SELECT COUNT(*) FROM $table WHERE period_id = -20250101", null).use { cursor ->
                    assertTrue(cursor.moveToFirst()); assertEquals("$table fixture count", 100, cursor.getInt(0))
                }
            }
        }
    }
    @Test fun verifyResetAndReward() {
        val (exitColumn, exitRow) = savedUpgradeExit()
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        click("Mérföldkövek"); focusWaterCell(exitColumn, exitRow); assertNotNull(find("${exitRow + 1}. sor, ${exitColumn + 1}. oszlop, foglalt"))
        click("Reset"); assertNotNull(find("Visszaállítod a pályát")); screenshot("picker-water-upgrade-reset")
        click("Mégse"); assertNotNull(find("${exitRow + 1}. sor, ${exitColumn + 1}. oszlop, foglalt"))
        resetWaterBoard()
        // Reset commits asynchronously after closing its confirmation sheet.
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", 2)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='curve'", 1)

        val frameStatsPid = beginLiveFrameStats()
        for (size in 1..2) {
            for (camera in listOf("2D", "3D")) {
                deployHistoricalRoot()
                if (camera == "3D") {
                    boardVisible(); click("Nézet · 2D")
                }
                deployWaterStation("Kertmozi", "garden_cinema", size)
                awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND size=$size", 1)
                assertNotNull("Cinema was not deployed", find("Kertmozi mutatása"))
                if (size == 1 && camera == "2D") {
                    boardVisible(); screenshot("picker-water-upgrade-cinema")
                }
                device.pressBack(); assertNotNull(find("Tiszta napok"))
                // The deployed random candidate is moved to the documented D=3 witness.
                SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                    db.beginTransaction()
                try {
                    db.execSQL("UPDATE water_milestones SET \"column\"=8, \"row\"=? WHERE key='garden_cinema'", arrayOf(if (size == 1) 6 else 5))
                    db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                    db.setTransactionSuccessful()
                } finally { db.endTransaction() }
                }
                click("Mérföldkövek")
                boardVisible(); click("Nézet jobbra")
                while (databaseInt("SELECT count FROM water_inventory WHERE type='straight'") < 4) {
                    addStraightExactlyOnce()
                }
                placeStraight(5, 6); placeStraight(6, 6)
                boardVisible(); click("7. sor, 8. oszlop, választható útvég")
                tapVisibleCinema("Kertmozi, a kép zárolva")
                assertNotNull("Locked cinema must stay on the board", find("Kertmozi, a kép zárolva"))
                screenshot("picker-water-upgrade-v3-${size}x${size}-${camera}-locked")
                val shownBefore = databaseInt("SELECT COALESCE(MAX(shown), 0) FROM water_rewards WHERE key='rambo_panda'")
                // Tapping a locked station selects it and clears the old road preview.
                // Scroll only to inspect the controls; do not tap a selection action.
                repeat(4) {
                    if (device.hasObject(By.desc("Törlés")) || device.hasObject(By.text("Törlés"))) return@repeat
                    device.swipe(24, device.displayHeight * 4 / 5, 24, device.displayHeight / 3, 20)
                    device.waitForIdle()
                }
                assertNotNull("Locked cinema must be selected", find("Törlés"))
                val placement = find("Lerakom a lapkát")
                assertNotNull("Placement control must be visible", placement)
                assertFalse("Selecting locked cinema clears the road preview", placement!!.isEnabled)
                boardVisible(); click("7. sor, 8. oszlop, választható útvég")
                clickEnabledScrolling("Lerakom a lapkát")
                awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=7 AND \"row\"=6 AND type='straight'", 1)
                awaitDatabase("SELECT reached FROM water_milestones WHERE key='garden_cinema'", 1)
                awaitDatabase("SELECT shown FROM water_rewards WHERE key='rambo_panda'", shownBefore)
                boardVisible()
                assertNotNull("Reached screen should offer explicit opening", find("Kertmozi, Rambópanda megnyitása"))
                screenshot("picker-water-upgrade-v3-${size}x${size}-${camera}-reached")
                tapVisibleCinema("Kertmozi, Rambópanda megnyitása")
                awaitDatabase("SELECT shown FROM water_rewards WHERE key='rambo_panda'", 1)
                assertNull("Viewer should replace the board", device.findObject(By.descContains("Kertmozi, Rambópanda megnyitása")))
                if (size == 1 && camera == "2D") screenshot("picker-water-upgrade-reward")
                device.pressBack(); assertNotNull(find("Kertmozi, Rambópanda megnyitása"))
                if (size == 2) click("Nézet jobbra")
                placeStraight(if (size == 1) 9 else 10, if (size == 1) 6 else 5)
                if (size == 2 && camera == "3D") {
                    finishLiveFrameStats("v3-frame-profile.txt", frameStatsPid)
                    returnFromWaterToDashboard()
                    return
                }
                resetWaterBoard()
                awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
                awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
                if (camera == "3D") { boardVisible(); click("Nézet · 3D") }
            }
        }
    }

    private fun setWaterCamera(camera: String) {
        val current = if (databaseInt("SELECT perspective FROM water_game WHERE id=1") == 1) "3D" else "2D"
        if (current != camera) { boardVisible(); click("Nézet · $current") }
        awaitDatabase("SELECT perspective FROM water_game WHERE id=1", if (camera == "3D") 1 else 0)
    }

    private fun setWaterEngine(engine: String) {
        boardVisible()
        clickEnabledScrolling(engine)
        awaitDatabase("SELECT COUNT(*) FROM water_game WHERE id=1 AND tile_engine='${engine.lowercase(Locale.ROOT)}'", 1)
    }

    private fun verifyColorTransition(before: String, after: String, bounds: android.graphics.Rect) {
        val old = BitmapFactory.decodeFile(File(context.filesDir, "$before.png").path)
        val next = BitmapFactory.decodeFile(File(context.filesDir, "$after.png").path)
        assertNotNull("Locked screenshot", old); assertNotNull("Reached screenshot", next)
        var colored = 0
        for (y in bounds.top.coerceAtLeast(0) until bounds.bottom.coerceAtMost(old.height)) {
            for (x in bounds.left.coerceAtLeast(0) until bounds.right.coerceAtMost(old.width)) {
                val a = old.getPixel(x,y); val b = next.getPixel(x,y)
                fun spread(c: Int): Int = maxOf(Color.red(c),Color.green(c),Color.blue(c)) - minOf(Color.red(c),Color.green(c),Color.blue(c))
                if (spread(a) <= 8 && spread(b) >= 25) colored++
            }
        }
        old.recycle(); next.recycle()
        assertTrue("Only $colored pixels became colored in the Holdstég card ($before -> $after)", colored >= 10)
    }

    @Test fun verifyForestMilestones() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        click("Mérföldkövek")
        for (dockSize in 1..2) {
            // Fixed examples from probak.json are valid D=3 positions; real UI deploys both first.
            deployHistoricalRoot()
            deployWaterStation("Kertmozi", "garden_cinema", 2)
            awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND size=2", 1)
            device.pressBack(); assertNotNull(find("Tiszta napok"))
            SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                db.beginTransaction()
                try {
                    db.execSQL("UPDATE water_milestones SET \"column\"=8, \"row\"=5 WHERE key='garden_cinema'")
                    db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                    db.setTransactionSuccessful()
                } finally { db.endTransaction() }
            }
            click("Mérföldkövek")
            while (databaseInt("SELECT count FROM water_inventory WHERE type='straight'") < 9) {
                addStraightExactlyOnce()
            }
            placeStraight(5,6); placeStraight(6,6); placeStraight(7,6)
            awaitDatabase("SELECT reached FROM water_milestones WHERE key='garden_cinema'", 1)
            tapVisibleCinema("Kertmozi, Rambópanda megnyitása")
            awaitDatabase("SELECT shown FROM water_rewards WHERE key='rambo_panda'", 1)
            device.pressBack(); assertNotNull(find("Kertmozi, Rambópanda megnyitása"))
            deployWaterStation("Holdstég", "holdsteg", dockSize)
            awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='holdsteg' AND size=$dockSize", 1)
            awaitDatabase("SELECT COUNT(*) FROM water_milestones", 3)
            device.pressBack(); assertNotNull(find("Tiszta napok"))
            SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                db.beginTransaction()
                try {
                    db.execSQL("UPDATE water_milestones SET \"column\"=9, \"row\"=10 WHERE key='holdsteg'")
                    db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                    db.setTransactionSuccessful()
                } finally { db.endTransaction() }
            }
            click("Mérföldkövek")
            placeStraight(9,7); placeStraight(9,8)
            boardVisible()
            repeat(4) { click("Nézet jobbra") }
            repeat(4) { click("Nézet lefelé") }
            val lockedBounds = mutableMapOf<String, android.graphics.Rect>()
            for (engine in listOf("Basic", "Extended")) for (camera in listOf("2D", "3D")) {
                setWaterEngine(engine); setWaterCamera(camera); boardVisible()
                val card = find("Holdstég jutalomkártya, zárolva")
                assertNotNull("Locked dock card", card)
                val bounds = android.graphics.Rect(card!!.visibleBounds)
                assertFalse(bounds.isEmpty)
                val name = "picker-water-upgrade-v4-${dockSize}x${dockSize}-${engine}-${camera}-locked"
                screenshot(name); lockedBounds["$engine-$camera"] = bounds
                tapVisibleCinema("Holdstég jutalomkártya, zárolva")
                assertNotNull("Locked card must not open", find("Holdstég jutalomkártya, zárolva"))
            }
            placeStraight(9,9)
            awaitDatabase("SELECT reached FROM water_milestones WHERE key='holdsteg'", 1)
            awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key='holdsteg_nagy_fogas'", 1)
            for (engine in listOf("Basic", "Extended")) for (camera in listOf("2D", "3D")) {
                setWaterEngine(engine); setWaterCamera(camera); boardVisible()
                val card = find("Holdstég jutalomkártya, megnyitás")
                assertNotNull("Reached dock card", card)
                val bounds = android.graphics.Rect(card!!.visibleBounds)
                assertEquals("Card geometry must not jump at unlock", lockedBounds["$engine-$camera"], bounds)
                val old = "picker-water-upgrade-v4-${dockSize}x${dockSize}-${engine}-${camera}-locked"
                val next = "picker-water-upgrade-v4-${dockSize}x${dockSize}-${engine}-${camera}-reached"
                screenshot(next); verifyColorTransition(old,next,bounds)
                tapVisibleCinema("Holdstég jutalomkártya, megnyitás")
                awaitDatabase("SELECT shown FROM water_rewards WHERE key='holdsteg_nagy_fogas'", 1)
                device.pressBack(); assertNotNull(find("Holdstég jutalomkártya, megnyitás"))
            }
            // Leave via the east gate of either dock footprint, using actual board taps.
            placeStraight(if (dockSize == 1) 10 else 11, 10)
            resetWaterBoard()
            awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
            awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
            awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key IN ('rambo_panda','holdsteg_nagy_fogas')", 2)
            clickEnabledScrolling("A nagy fogás"); assertNotNull(find("Vissza")); device.pressBack()
            clickEnabledScrolling("Rambópanda"); assertNotNull(find("Vissza")); device.pressBack()
            // Recreate the page to reset the two temporary size selectors and camera origin.
            device.pressBack(); assertNotNull(find("Tiszta napok")); click("Mérföldkövek")
        }
    }

    @Test fun verifyForestCameraFrames() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        // The mixed-turn fixture is valid by the normal graph rules and follows probak.json.
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            assertEquals(0, databaseInt("SELECT COUNT(*) FROM water_tiles"))
            assertEquals(0, databaseInt("SELECT COUNT(*) FROM water_milestones"))
            db.beginTransaction()
            try {
                db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES ('lookout',4,6,1,1)")
                db.execSQL("UPDATE water_game SET revision=revision+1 WHERE id=1")
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (5,6,'straight',0,'straight_meadow',0,1),(6,6,'tee',0,'tee_glade',0,1),(6,7,'curve',1,'curve_meadow',0,1),(7,7,'curve',3,'curve_meadow',0,1),(7,8,'straight',1,'straight_meadow',0,1)")
                db.execSQL("INSERT OR REPLACE INTO water_inventory (type,count) VALUES ('straight',2)")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        click("Mérföldkövek"); setWaterEngine("Basic"); setWaterCamera("3D"); boardVisible()
        assertNotNull(find("10. sor, 8. oszlop, választható útvég"))
        val frameStatsPid = beginLiveFrameStats()
        val initialViewport = visibleViewport()
        assertNotNull("Visible camera range must be available", initialViewport)
        for (i in 0 until 8) {
            println("V4 camera iteration $i at ${android.os.SystemClock.elapsedRealtimeNanos()}")
            val right = assertViewportStep("Nézet jobbra", initialViewport!!, 1, 0)
            val restoredX = assertViewportStep("Nézet balra", right, -1, 0)
            assertArrayEquals("Camera must return after the horizontal pair", initialViewport, restoredX)
            val down = assertViewportStep("Nézet lefelé", restoredX, 0, 1)
            val restoredY = assertViewportStep("Nézet felfelé", down, 0, -1)
            assertArrayEquals("Camera must return after the vertical pair", initialViewport, restoredY)
        }
        finishLiveFrameStats("v4-frame-profile.txt", frameStatsPid)
    }

    @Test fun verifyForestLoadFixture() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        val fixture = instrumentation.context.assets.open("v4_load_fixture.json").bufferedReader().use {
            JSONObject(it.readText())
        }
        val tiles = fixture.getJSONArray("tiles")
        assertEquals("The benchmark uses exactly 50 saved tiles", 50, tiles.length())
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.beginTransaction()
            try {
                db.execSQL("DELETE FROM water_tiles")
                db.execSQL("DELETE FROM water_milestones")
                val stations = fixture.getJSONArray("stations")
                for (i in 0 until stations.length()) {
                    val station = stations.getJSONObject(i)
                    db.execSQL("INSERT INTO water_milestones (key,\"column\",\"row\",size,reached) VALUES (?,?,?,?,?)",
                        arrayOf(station.getString("key"), station.getInt("column"), station.getInt("row"),
                            station.getInt("size"), if (station.getString("key") == "lookout") 1 else 0))
                }
                for (i in 0 until tiles.length()) {
                    val t = tiles.getJSONObject(i)
                    val type = t.getString("type")
                    val variant = when (type) {
                        "straight" -> "straight_meadow"
                        "curve" -> "curve_meadow"
                        "tee" -> "tee_glade"
                        else -> throw AssertionError("Unknown benchmark tile: $type")
                    }
                    db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (?,?,?,?,?,?,1)",
                        arrayOf(t.getInt("column"), t.getInt("row"), type, t.getInt("turns"), variant, i))
                }
                db.execSQL("INSERT OR REPLACE INTO water_inventory (type,count) VALUES ('straight',2)")
                db.execSQL("UPDATE water_game SET revision=revision+1, placement_serial=placement_serial+50, show_station_cards=1 WHERE id=1")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 50)
        click("Mérföldkövek"); boardVisible()
        repeat(3) { click("Nézet balra") }
        assertNotNull("The loaded network must be accepted by the board", find("10. sor, 1. oszlop, választható útvég"))
    }

    private fun profileForestLoad(engine: String) {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 50)
        click("Mérföldkövek"); setWaterEngine(engine); setWaterCamera("3D"); boardVisible()
        val fixture = instrumentation.context.assets.open("v4_load_fixture.json").bufferedReader().use {
            JSONObject(it.readText())
        }
        val origin = fixture.getJSONArray("profileOrigin")
        // A newly opened WaterPage starts at (3,3); use actual camera buttons.
        assertEquals(3, origin.getInt(0))
        repeat(3 - origin.getInt(1)) { click("Nézet felfelé") }
        assertNotNull("V5 root must be visible during the profile", find("7. sor, 5. oszlop, kilátó"))
        assertNotNull("V5 weaver card must be visible during the profile", find("Fényszövő jutalomkártya, zárolva"))
        captureV5State("picker-water-upgrade-v5-load-$engine-before")
        val frameStatsPid = beginLiveFrameStats()
        val before = android.os.SystemClock.elapsedRealtimeNanos()
        for (i in 0 until 12) {
            click("Nézet jobbra"); click("Nézet balra"); click("Nézet lefelé"); click("Nézet felfelé")
        }
        device.waitForIdle()
        val elapsed = android.os.SystemClock.elapsedRealtimeNanos() - before
        println("V4_LOAD engine=$engine tiles=50 moves=48 elapsed_ns=$elapsed")
        println("V5_LOAD engine=$engine tiles=50 stations=lookout:1x1,fenyszovo:2x2 origin=${origin.getInt(0)},${origin.getInt(1)} moves=48 elapsed_ns=$elapsed")
        assertNotNull(find("7. sor, 5. oszlop, kilátó"))
        assertNotNull(find("Fényszövő jutalomkártya, zárolva"))
        captureV5State("picker-water-upgrade-v5-load-$engine-after")
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 50)
        finishLiveFrameStats("v4-load-$engine-framestats.txt", frameStatsPid)
    }

    @Test fun profileForestBasic() = profileForestLoad("Basic")
    @Test fun profileForestExtended() = profileForestLoad("Extended")

    // N1 evidence uses the normal signed main.dart app already installed by the smoke script.
    // Reuse the reached station produced through UI by verifyResetAndReward; no new SQL fixture.
    private fun captureV5State(name: String) {
        device.waitForIdle()
        screenshot(name)
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "$name-ui.xml"))
    }

    private fun openV5EvidenceBoard() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        click("Mérföldkövek"); focusWaterCell(8, 5); boardVisible()
        awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='lookout'", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND reached=1", 1)
    }

    private fun focusV5Dock() {
        val anchor = inspectDatabase { db ->
            db.rawQuery("SELECT \"column\", \"row\" FROM water_milestones WHERE key='holdsteg'", null).use { c ->
                assertTrue("The eye fixture must retain its deployed dock", c.moveToFirst())
                Pair(c.getInt(0), c.getInt(1))
            }
        }
        focusWaterCell(anchor.first, anchor.second)
    }

    private fun assertDockCardHidden() {
        assertNull("Hidden floating cards must have no hit target", device.findObject(By.descContains("Holdstég jutalomkártya,")))
        assertNull("Hidden floating cards must have no text target", device.findObject(By.textContains("Holdstég jutalomkártya,")))
    }

    @Test fun captureV5NativeStatesAndHideCards() {
        openV5EvidenceBoard()
        awaitDatabase("SELECT show_station_cards FROM water_game WHERE id=1", 1)
        setWaterCamera("2D")
        assertNotNull(find("Kertmozi, Rambópanda megnyitása"))
        assertNotNull(find("Teljes képernyős térkép"))
        captureV5State("picker-water-upgrade-v5-compact")
        click("Teljes képernyős térkép")
        assertNotNull(find("Kompakt térkép"))
        assertNotNull(find("2D, váltás 3D-re"))
        captureV5State("picker-water-upgrade-v5-fullscreen-2d")
        click("2D, váltás 3D-re")
        awaitDatabase("SELECT perspective FROM water_game WHERE id=1", 1)
        assertNotNull(find("3D, váltás 2D-re"))
        captureV5State("picker-water-upgrade-v5-fullscreen-3d")
        click("Kompakt térkép")
        assertNotNull(find("Teljes képernyős térkép"))
        tapVisibleCinema("Kertmozi, Rambópanda megnyitása")
        assertNotNull(find("Vissza"))
        awaitDatabase("SELECT shown FROM water_rewards WHERE key='rambo_panda'", 1)
        assertNull("The reward must not display a title", device.findObject(By.text("Rambópanda")))
        assertNull("The reward must not display its station title", device.findObject(By.text("Kertmozi")))
        captureV5State("picker-water-upgrade-v5-reward-titleless")
        device.pressBack()
        assertNotNull(find("Kertmozi, Rambópanda megnyitása"))
        deployWaterStation("Holdstég", "holdsteg", 1)
        focusV5Dock()
        assertNotNull(find("Holdstég jutalomkártya,"))
        click("Képkártyák elrejtése")
        awaitDatabase("SELECT show_station_cards FROM water_game WHERE id=1", 0)
        assertNotNull(find("Képkártyák mutatása"))
        assertDockCardHidden()
        captureV5State("picker-water-upgrade-v5-cards-hidden")
    }

    @Test fun verifyV5HiddenCardsRelaunch() {
        openV5EvidenceBoard(); focusV5Dock()
        awaitDatabase("SELECT show_station_cards FROM water_game WHERE id=1", 0)
        assertNotNull(find("Képkártyák mutatása"))
        assertDockCardHidden()
        captureV5State("picker-water-upgrade-v5-cards-hidden-relaunch")
        click("Teljes képernyős térkép")
        assertNotNull(find("Kompakt térkép"))
        assertDockCardHidden()
        click("Képkártyák mutatása")
        awaitDatabase("SELECT show_station_cards FROM water_game WHERE id=1", 1)
        assertNotNull(find("Holdstég jutalomkártya,"))
        captureV5State("picker-water-upgrade-v5-cards-restored")
    }

    @Test fun verifyV5ShownCardsRelaunch() {
        openV5EvidenceBoard(); focusV5Dock()
        awaitDatabase("SELECT show_station_cards FROM water_game WHERE id=1", 1)
        assertNotNull(find("Képkártyák elrejtése"))
        assertNotNull(find("Holdstég jutalomkártya,"))
        captureV5State("picker-water-upgrade-v5-cards-shown-relaunch")
    }

    @Test fun verifyRewardRelaunch() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        click("Mérföldkövek")
        assertNotNull("3D camera survives restart", find("Nézet · 3D"))
        awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND size=2 AND reached=1", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=10 AND \"row\"=5", 1)
        addStraightExactlyOnce()
        boardVisible(); click("Nézet jobbra"); click("Nézet jobbra")
        placeStraight(11, 5)
        resetWaterBoard()
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key='rambo_panda' AND shown=1", 1)
        clickEnabledScrolling("Rambópanda"); device.waitForIdle()
        awaitDecodedRewardPhoto()
        inspectDatabase { db ->
            db.rawQuery("SELECT COUNT(*), MAX(shown) FROM water_rewards WHERE key='rambo_panda'", null).use { c -> assertTrue(c.moveToFirst()); assertEquals(1, c.getInt(0)); assertEquals(1, c.getInt(1)) }
        }
    }

}
