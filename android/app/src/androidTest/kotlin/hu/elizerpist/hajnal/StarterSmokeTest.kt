package hu.elizerpist.hajnal

import android.app.Activity
import android.content.Intent
import android.content.res.Configuration
import android.database.sqlite.SQLiteDatabase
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
import org.junit.Test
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
    private fun period(): String {
        val db = SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY)
        return db.use { sql ->
            sql.rawQuery("SELECT id, start_local_date, created_at_utc FROM recovery_periods WHERE closed_at_utc IS NULL", null).use { cursor ->
                assertTrue(cursor.moveToFirst())
                val result = "${cursor.getLong(0)}|${cursor.getString(1)}|${cursor.getLong(2)}"
                assertFalse(cursor.moveToNext())
                result
            }
        }
    }
    private fun databaseInt(query: String): Int =
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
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

    private fun boardVisible() {
        repeat(4) {
            device.swipe(device.displayWidth / 2, device.displayHeight / 3,
                device.displayWidth / 2, device.displayHeight * 4 / 5, 15)
            device.waitForIdle()
        }
    }

    private fun tapVisibleCinema(label: String) {
        boardVisible()
        val view = find(label)
        assertNotNull("Visible cinema screen: $label", view)
        val bounds = view!!.visibleBounds
        assertFalse("Cinema screen has no visible hit area", bounds.isEmpty)
        assertTrue("Cinema tap is obscured by system navigation", bounds.centerY() < device.displayHeight - 56)
        assertTrue(device.click(bounds.centerX(), bounds.centerY()))
        device.waitForIdle()
    }

    private fun placeStraight(column: Int, row: Int) {
        boardVisible()
        click("${row + 1}. sor, ${column + 1}. oszlop, választható útvég")
        clickEnabledScrolling("Lerakom a lapkát")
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
    private fun clickEnabledScrolling(label: String) {
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000
        val safeTop = 80
        val safeBottom = device.displayHeight - 48
        while (android.os.SystemClock.elapsedRealtime() < deadline) {
            val item = device.findObject(By.textContains(label)) ?: device.findObject(By.descContains(label))
            val bounds = item?.visibleBounds
            if (item != null && bounds != null && !bounds.isEmpty && bounds.centerY() >= safeTop && bounds.centerY() < safeBottom) {
                if (item.isEnabled) {
                    println("Clicking $label at $bounds")
                    if (label == "Kertmozi lerakása") {
                        screenshot("picker-water-upgrade-cinema-before")
                        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "picker-water-upgrade-cinema-before-ui.xml"))
                    }
                    item.click(); return
                }
                Thread.sleep(200)
            } else {
                val down = bounds != null && bounds.centerY() < safeTop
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
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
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
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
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

    private fun extraState(): String {
        val db = SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY)
        return db.use { sql ->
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
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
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
        click("Mérföldkövek"); click("Visszaveszem a lapkákat"); click("+1 lapka"); click("7. sor, 6. oszlop, választható útvég")
        device.waitForIdle(); Thread.sleep(500)
        screenshot("picker-water-upgrade-preview")
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            db.rawQuery("SELECT COUNT(*) FROM water_tiles", null).use { cursor ->
                assertTrue(cursor.moveToFirst()); assertEquals("Preview must not persist a tile", 0, cursor.getInt(0))
            }
        }
        clickEnabledScrolling("Lerakom a lapkát")
        awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=5 AND \"row\"=6", 1)
        boardVisible()
        assertNotNull(find("7. sor, 6. oszlop, foglalt")); device.waitForIdle(); Thread.sleep(500)
        screenshot("picker-water-upgrade-placed")
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            db.rawQuery("SELECT type, turns FROM water_tiles WHERE \"column\"=5 AND \"row\"=6", null).use { cursor ->
                assertTrue("HUMAN tile placement was not saved", cursor.moveToFirst())
                assertEquals("straight", cursor.getString(0)); assertEquals(0, cursor.getInt(1))
            }
            db.rawQuery("SELECT count FROM water_inventory WHERE type='straight'", null).use { cursor ->
                assertTrue(cursor.moveToFirst()); assertEquals(1, cursor.getInt(0))
            }
        }
        device.pressBack(); assertNotNull(find("Tiszta napok"))
        File(context.filesDir, "upgrade-after.txt").writeText(period())
    }

    @Test fun verifyCorrectedRelaunch() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        assertNotNull(find("Tiszta napok"))
        click("Mérföldkövek"); assertNotNull(find("7. sor, 6. oszlop, foglalt"))
        device.pressBack(); assertNotNull(find("Tiszta napok"))
        assertEquals(File(context.filesDir, "upgrade-after.txt").readText(), period()); assertArtwork()
        assertEquals(File(context.filesDir, "upgrade-extra-before.txt").readText(), extraState())
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            db.rawQuery("SELECT type, turns FROM water_tiles WHERE \"column\"=5 AND \"row\"=6", null).use { cursor ->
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
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        click("Mérföldkövek"); assertNotNull(find("7. sor, 6. oszlop, foglalt"))
        click("Reset"); assertNotNull(find("Visszaállítod a pályát")); screenshot("picker-water-upgrade-reset")
        click("Mégse"); assertNotNull(find("7. sor, 6. oszlop, foglalt"))
        click("Reset"); click("Pálya visszaállítása")
        // Reset commits asynchronously after closing its confirmation sheet.
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", 2)
        awaitDatabase("SELECT count FROM water_inventory WHERE type='curve'", 1)

        for (size in 1..2) {
            for (camera in listOf("2D", "3D")) {
                if (size == 2) clickEnabledScrolling("Kertmozi méret · 1×1")
                if (camera == "3D") {
                    boardVisible(); click("Nézet · 2D")
                }
                clickEnabledScrolling("Kertmozi lerakása")
                awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND size=$size", 1)
                assertNotNull("Cinema was not deployed", find("Kertmozi mutatása"))
                if (size == 1 && camera == "2D") {
                    boardVisible(); screenshot("picker-water-upgrade-cinema")
                }
                device.pressBack(); assertNotNull(find("Tiszta napok"))
                // The deployed random candidate is moved to the documented D=3 witness.
                SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                    db.execSQL("UPDATE water_milestones SET \"column\"=8, \"row\"=? WHERE key='garden_cinema'", arrayOf(if (size == 1) 6 else 5))
                }
                click("Mérföldkövek")
                boardVisible(); click("Nézet jobbra")
                while (databaseInt("SELECT count FROM water_inventory WHERE type='straight'") < 4) {
                    val old = databaseInt("SELECT count FROM water_inventory WHERE type='straight'")
                    clickEnabledScrolling("+1 lapka")
                    awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", old + 1)
                }
                placeStraight(5, 6); placeStraight(6, 6)
                boardVisible(); click("7. sor, 8. oszlop, választható útvég")
                tapVisibleCinema("Kertmozi, a kép zárolva")
                assertNotNull("Locked cinema must stay on the board", find("Kertmozi, a kép zárolva"))
                screenshot("picker-water-upgrade-v3-${size}x${size}-${camera}-locked")
                val shownBefore = databaseInt("SELECT COALESCE(MAX(shown), 0) FROM water_rewards WHERE key='rambo_panda'")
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
                    device.pressBack(); assertNotNull(find("Tiszta napok"))
                    return
                }
                click("Reset"); click("Pálya visszaállítása")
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
            clickEnabledScrolling("Kertmozi méret · 1×1")
            clickEnabledScrolling("Kertmozi lerakása")
            awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND size=2", 1)
            device.pressBack(); assertNotNull(find("Tiszta napok"))
            SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                db.execSQL("UPDATE water_milestones SET \"column\"=8, \"row\"=5 WHERE key='garden_cinema'")
            }
            click("Mérföldkövek")
            while (databaseInt("SELECT count FROM water_inventory WHERE type='straight'") < 9) {
                val old = databaseInt("SELECT count FROM water_inventory WHERE type='straight'")
                clickEnabledScrolling("+1 lapka")
                awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", old + 1)
            }
            placeStraight(5,6); placeStraight(6,6); placeStraight(7,6)
            awaitDatabase("SELECT reached FROM water_milestones WHERE key='garden_cinema'", 1)
            tapVisibleCinema("Kertmozi, Rambópanda megnyitása")
            awaitDatabase("SELECT shown FROM water_rewards WHERE key='rambo_panda'", 1)
            device.pressBack(); assertNotNull(find("Kertmozi, Rambópanda megnyitása"))
            if (dockSize == 2) clickEnabledScrolling("Holdstég méret · 1×1")
            clickEnabledScrolling("Holdstég lerakása")
            awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='holdsteg' AND size=$dockSize", 1)
            awaitDatabase("SELECT COUNT(*) FROM water_milestones", 2)
            device.pressBack(); assertNotNull(find("Tiszta napok"))
            SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                db.execSQL("UPDATE water_milestones SET \"column\"=9, \"row\"=10 WHERE key='holdsteg'")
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
                val card = find("Holdstég jutalomkártya, A nagy fogás megnyitása")
                assertNotNull("Reached dock card", card)
                val bounds = android.graphics.Rect(card!!.visibleBounds)
                assertEquals("Card geometry must not jump at unlock", lockedBounds["$engine-$camera"], bounds)
                val old = "picker-water-upgrade-v4-${dockSize}x${dockSize}-${engine}-${camera}-locked"
                val next = "picker-water-upgrade-v4-${dockSize}x${dockSize}-${engine}-${camera}-reached"
                screenshot(next); verifyColorTransition(old,next,bounds)
                tapVisibleCinema("Holdstég jutalomkártya, A nagy fogás megnyitása")
                awaitDatabase("SELECT shown FROM water_rewards WHERE key='holdsteg_nagy_fogas'", 1)
                device.pressBack(); assertNotNull(find("Holdstég jutalomkártya, A nagy fogás megnyitása"))
            }
            // Leave via the east gate of either dock footprint, using actual board taps.
            placeStraight(if (dockSize == 1) 10 else 11, 10)
            clickEnabledScrolling("Reset"); click("Pálya visszaállítása")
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
                db.execSQL("INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (5,6,'straight',0,'straight_meadow',0,1),(6,6,'tee',0,'tee_glade',0,1),(6,7,'curve',1,'curve_meadow',0,1),(7,7,'curve',3,'curve_meadow',0,1),(7,8,'straight',1,'straight_meadow',0,1)")
                db.execSQL("INSERT OR REPLACE INTO water_inventory (type,count) VALUES ('straight',2)")
                db.setTransactionSuccessful()
            } finally { db.endTransaction() }
        }
        click("Mérföldkövek"); setWaterEngine("Basic"); setWaterCamera("3D"); boardVisible()
        assertNotNull(find("10. sor, 8. oszlop, választható útvég"))
        for (i in 0 until 8) {
            println("V4 camera iteration $i at ${android.os.SystemClock.elapsedRealtimeNanos()}")
            click("Nézet jobbra"); click("Nézet balra"); click("Nézet lefelé"); click("Nézet felfelé")
        }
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
                db.execSQL("UPDATE water_game SET revision=revision+1, placement_serial=placement_serial+50 WHERE id=1")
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
        val before = android.os.SystemClock.elapsedRealtimeNanos()
        for (i in 0 until 12) {
            click("Nézet jobbra"); click("Nézet balra"); click("Nézet lefelé"); click("Nézet felfelé")
        }
        device.waitForIdle()
        val elapsed = android.os.SystemClock.elapsedRealtimeNanos() - before
        println("V4_LOAD engine=$engine tiles=50 moves=48 elapsed_ns=$elapsed")
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 50)
    }

    @Test fun profileForestBasic() = profileForestLoad("Basic")
    @Test fun profileForestExtended() = profileForestLoad("Extended")

    @Test fun verifyRewardRelaunch() {
        launch(); assertNotNull(find("Add meg a PIN-kódod")); enterPin(); click("Feloldás")
        click("Mérföldkövek")
        assertNotNull("3D camera survives restart", find("Nézet · 3D"))
        awaitDatabase("SELECT COUNT(*) FROM water_milestones WHERE key='garden_cinema' AND size=2 AND reached=1", 1)
        awaitDatabase("SELECT COUNT(*) FROM water_tiles WHERE \"column\"=10 AND \"row\"=5", 1)
        val oldStock = databaseInt("SELECT count FROM water_inventory WHERE type='straight'")
        clickEnabledScrolling("+1 lapka")
        awaitDatabase("SELECT count FROM water_inventory WHERE type='straight'", oldStock + 1)
        boardVisible(); click("Nézet jobbra"); click("Nézet jobbra")
        placeStraight(11, 5)
        click("Reset"); click("Pálya visszaállítása")
        awaitDatabase("SELECT COUNT(*) FROM water_tiles", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_milestones", 0)
        awaitDatabase("SELECT COUNT(*) FROM water_rewards WHERE key='rambo_panda' AND shown=1", 1)
        clickEnabledScrolling("Rambópanda"); device.waitForIdle(); Thread.sleep(2000)
        screenshot("picker-water-upgrade-reward-reopen")
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            db.rawQuery("SELECT COUNT(*), MAX(shown) FROM water_rewards WHERE key='rambo_panda'", null).use { c -> assertTrue(c.moveToFirst()); assertEquals(1, c.getInt(0)); assertEquals(1, c.getInt(1)) }
        }
    }

}
