package com.fynux.nex30

import android.content.Context
import es.antonborri.home_widget.HomeWidgetPlugin

/** The Pro buttons on the home screen widget and the lock screen card. */
object ThoughtControls {
    /** Broadcast actions are this prefix and then [NEXT] or a mood. */
    const val ACTION = "com.fynux.nex30.CHOOSE."
    const val NEXT = "next"
    private val MOODS = listOf("daily", "sad", "focus", "calm")

    fun apply(context: Context, choice: String) {
        val prefs = HomeWidgetPlugin.getData(context)
        if (!prefs.getBoolean("is_pro", false)) return
        when (choice) {
            NEXT -> prefs.edit()
                .putInt("thought_skips", prefs.getInt("thought_skips", 0) + 1)
                .apply()
            // "chosen_mood" tells the app to keep this choice.
            in MOODS -> prefs.edit()
                .putString("active_mood", choice)
                .putString("chosen_mood", choice)
                .apply()
            else -> return
        }
        KuralWidgetProvider.redraw(context)
        LockScreenThought.refresh(context, force = true)
    }
}
