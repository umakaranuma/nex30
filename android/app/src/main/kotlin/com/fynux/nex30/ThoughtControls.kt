package com.fynux.nex30

import android.content.Context
import es.antonborri.home_widget.HomeWidgetPlugin

/** The Pro buttons on the home screen widget and the lock screen card. */
object ThoughtControls {
    /** Broadcast actions are this prefix and then [NEXT] or a mood. */
    const val ACTION = "com.fynux.nex30.CHOOSE."
    const val NEXT = "next"

    data class Mood(val id: String, val emoji: String, val label: String)

    /** Every mood a Pro reader can choose, as `moods` in quote.dart lists them. */
    val MOODS = listOf(
        Mood("daily", "✨", "Daily"),
        Mood("sad", "😢", "Sad"),
        Mood("focus", "🎯", "Focus"),
        Mood("calm", "😌", "Calm"),
        Mood("anxious", "😰", "Anxious"),
        Mood("angry", "😠", "Angry"),
    )

    fun apply(context: Context, choice: String) {
        val prefs = HomeWidgetPlugin.getData(context)
        if (!prefs.getBoolean("is_pro", false)) return
        when (choice) {
            NEXT -> prefs.edit()
                .putInt("thought_skips", prefs.getInt("thought_skips", 0) + 1)
                .apply()
            // "chosen_mood" tells the app to keep this choice.
            in MOODS.map { it.id } -> prefs.edit()
                .putString("active_mood", choice)
                .putString("chosen_mood", choice)
                .apply()
            else -> return
        }
        KuralWidgetProvider.redraw(context)
        LockScreenThought.refresh(context, force = true)
    }
}
