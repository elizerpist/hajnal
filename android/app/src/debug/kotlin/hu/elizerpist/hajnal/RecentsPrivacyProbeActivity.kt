package hu.elizerpist.hajnal

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.WindowManager
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView

/** A new, isolated debug task. It never opens Flutter or the user's data. */
class RecentsPrivacyProbeActivity : Activity() {
    private var covered = false
    companion object {
        const val BACKGROUND_A = 0xff00c8e8.toInt()
        const val COVER_C = 0xffff00b8.toInt()
        const val PRIVATE_D = 0xff44ee22.toInt()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        }
        RecentsPrivacy.apply(this, BACKGROUND_A)
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(PRIVATE_D)
            addView(TextView(context).apply {
                text = "SYNTHETIC ONLY: protected content D"
                setTextColor(Color.BLACK)
                textSize = 24f
            })
            addView(EditText(context).apply {
                hint = "Synthetic keyboard control"
                setSingleLine()
            })
        }
        setContentView(content)
    }

    private fun cover() {
        if (covered) return
        covered = true
        setContentView(TextView(this).apply {
            text = "C: LIVE SYNTHETIC COVER"
            gravity = Gravity.CENTER
            textSize = 24f
            setTextColor(Color.BLACK)
            setBackgroundColor(COVER_C)
        })
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        // Flutter maps a resumed but unfocused window to inactive; mirror its live cover.
        if (!hasFocus) cover()
        super.onWindowFocusChanged(hasFocus)
    }

    override fun onPause() {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        cover()
        super.onPause()
    }
}
