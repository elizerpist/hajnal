package hu.elizerpist.hajnal

import android.view.View
import android.view.ViewTreeObserver
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsAnimationCompat
import androidx.core.view.WindowInsetsCompat
import io.flutter.plugin.common.EventChannel
import java.util.IdentityHashMap

/** Physical pixels only; prepare precedes the final Flutter window metrics. */
class HajnalImeInsetsStream(private val view: View) : EventChannel.StreamHandler {
    private var generation = 0L
    private var stop: (() -> Unit)? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop?.invoke()
        var listening = true
        val pendingDraws = mutableSetOf<ViewTreeObserver.OnPreDrawListener>()
        stop = {
            listening = false
            for (listener in pendingDraws) {
                if (view.viewTreeObserver.isAlive) view.viewTreeObserver.removeOnPreDrawListener(listener)
            }
            pendingDraws.clear()
            ViewCompat.setWindowInsetsAnimationCallback(view, null)
        }
        val ids = IdentityHashMap<WindowInsetsAnimationCompat, Long>()
        var current = 0L
        var inset = ViewCompat.getRootWindowInsets(view)?.getInsets(WindowInsetsCompat.Type.ime())?.bottom ?: 0
        var target = inset
        var opening = false
        var started = false
        fun emit(stage: String, fraction: Float? = null) {
            if (!listening) return
            events.success(mapOf("stage" to stage, "generation" to current,
                "inset" to inset, "target" to target, "opening" to opening,
                "fraction" to fraction))
        }
        ViewCompat.setWindowInsetsAnimationCallback(view,
            object : WindowInsetsAnimationCompat.Callback(WindowInsetsAnimationCompat.Callback.DISPATCH_MODE_CONTINUE_ON_SUBTREE) {
                override fun onPrepare(animation: WindowInsetsAnimationCompat) {
                    if (animation.typeMask and WindowInsetsCompat.Type.ime() == 0) return
                    current = ++generation
                    ids[animation] = current
                    target = inset
                    started = false
                    val prepared = current
                    // API30 can cancel before start without any end callback.
                    val listener = object : ViewTreeObserver.OnPreDrawListener {
                        override fun onPreDraw(): Boolean {
                            view.viewTreeObserver.removeOnPreDrawListener(this)
                            pendingDraws.remove(this)
                            view.post {
                                if (listening && current == prepared && !started) {
                                    ids.entries.removeAll { it.value == prepared }
                                    emit("cancel")
                                }
                            }
                            return true
                        }
                    }
                    pendingDraws.add(listener)
                    view.viewTreeObserver.addOnPreDrawListener(listener)
                    emit("prepare")
                }
                override fun onStart(animation: WindowInsetsAnimationCompat,
                    bounds: WindowInsetsAnimationCompat.BoundsCompat): WindowInsetsAnimationCompat.BoundsCompat {
                    if (ids[animation] != current) return bounds
                    started = true
                    val root = ViewCompat.getRootWindowInsets(view)
                    val visible = root?.isVisible(WindowInsetsCompat.Type.ime()) == true
                    target = root?.getInsets(WindowInsetsCompat.Type.ime())?.bottom
                        ?: if (visible) bounds.upperBound.bottom else bounds.lowerBound.bottom
                    opening = target > inset
                    emit("start", animation.interpolatedFraction)
                    return bounds
                }
                override fun onProgress(insets: WindowInsetsCompat,
                    runningAnimations: MutableList<WindowInsetsAnimationCompat>): WindowInsetsCompat {
                    if (!started) return insets
                    val animation = runningAnimations.firstOrNull { ids[it] == current } ?: return insets
                    inset = insets.getInsets(WindowInsetsCompat.Type.ime()).bottom
                    emit("progress", animation.interpolatedFraction)
                    return insets
                }
                override fun onEnd(animation: WindowInsetsAnimationCompat) {
                    val id = ids.remove(animation) ?: return
                    if (id != current) return
                    if (started) {
                        inset = target
                        emit("end", animation.interpolatedFraction)
                    } else emit("cancel")
                }
            })
    }
    override fun onCancel(arguments: Any?) {
        ++generation
        stop?.invoke()
        stop = null
    }
}
