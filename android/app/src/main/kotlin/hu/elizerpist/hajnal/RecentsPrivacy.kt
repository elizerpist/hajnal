package hu.elizerpist.hajnal

import android.app.Activity
import android.app.ActivityManager
import android.graphics.Color
import android.os.Build

/** The cached task is rendered by the launcher; this does not supply a cover image. */
internal object RecentsPrivacy {
    fun apply(activity: Activity, background: Int) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val info = activity.applicationInfo
        activity.setTaskDescription(ActivityManager.TaskDescription.Builder()
            .setLabel(info.loadLabel(activity.packageManager).toString())
            .setIcon(info.icon)
            .setBackgroundColor(background or Color.BLACK)
            .build())
    }
}
