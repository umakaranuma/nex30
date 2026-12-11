package com.fynux.nex30

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class KuralWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(context, manager, it) }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action?.startsWith(ACTION_MOOD) == true) {
            val prefs = HomeWidgetPlugin.getData(context)
            if (!prefs.getBoolean("is_pro", false)) return
            val mood = intent.action!!.removePrefix(ACTION_MOOD)
            if (mood !in listOf("daily", "sad", "focus", "calm")) return
            prefs.edit().putString("active_mood", mood).apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, KuralWidgetProvider::class.java))
            ids.forEach { render(context, manager, it) }
            LockScreenThought.refresh(context, force = false)
        }
    }

    private fun render(context: Context, manager: AppWidgetManager, id: Int) {
        val prefs = HomeWidgetPlugin.getData(context)
        val pro = prefs.getBoolean("is_pro", false)
        val thought = KuralThought.current(context)
        val font = if (pro) prefs.getString("widget_font", "noto_sans") else "noto_sans"
        val layout = when (font) {
            "baloo" -> R.layout.kural_widget_baloo
            "kavivanar" -> R.layout.kural_widget_kavivanar
            else -> R.layout.kural_widget
        }
        val views = RemoteViews(context.packageName, layout)
        val design = if (pro) prefs.getString("widget_theme", "glass_dark") ?: "glass_dark" else "glass_dark"
        views.setInt(R.id.widget_body, "setBackgroundResource", when (design) {
            "midnight" -> R.drawable.kural_widget_midnight
            "teal" -> R.drawable.kural_widget_teal
            "sunrise" -> R.drawable.kural_widget_sunrise
            "forest" -> R.drawable.kural_widget_forest
            "rose" -> R.drawable.kural_widget_rose
            "paper" -> R.drawable.kural_widget_paper
            "ink" -> R.drawable.kural_widget_ink
            else -> R.drawable.kural_widget_background
        })
        // The app publishes the colours that go with the chosen design.
        fun color(key: String, fallback: String) = try {
            Color.parseColor(prefs.getString(key, fallback))
        } catch (_: IllegalArgumentException) {
            Color.parseColor(fallback)
        }
        val text = color("widget_text", "#F5F8FB")
        val muted = color("widget_muted", "#B8C7D6")
        views.setTextViewText(R.id.widget_tamil, thought.primary)
        views.setTextViewText(R.id.widget_english, thought.secondary)
        views.setTextViewText(R.id.widget_author, thought.author)
        views.setTextColor(R.id.widget_label, color("widget_accent", "#59D2CC"))
        views.setTextColor(R.id.widget_tamil, text)
        views.setTextColor(R.id.widget_english, muted)
        views.setTextColor(R.id.widget_author, muted)
        val open = Intent(context, MainActivity::class.java)
        views.setOnClickPendingIntent(R.id.widget_body, PendingIntent.getActivity(context, id, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        val light = design == "paper"
        val moodButtons = listOf(R.id.mood_daily to "daily", R.id.mood_sad to "sad",
            R.id.mood_focus to "focus", R.id.mood_calm to "calm")
        moodButtons.forEachIndexed { i, (viewId, value) ->
            views.setViewVisibility(viewId, if (pro) android.view.View.VISIBLE else android.view.View.GONE)
            val intent = Intent(context, KuralWidgetProvider::class.java).setAction(ACTION_MOOD + value)
            views.setOnClickPendingIntent(viewId, PendingIntent.getBroadcast(context, id * 10 + i,
                intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            views.setTextColor(viewId, text)
            views.setInt(viewId, "setBackgroundResource", when {
                value != thought.mood -> if (light) R.drawable.kural_widget_chip_light else R.drawable.kural_widget_chip
                else -> if (light) R.drawable.kural_widget_selected_light else R.drawable.kural_widget_selected
            })
        }
        manager.updateAppWidget(id, views)
    }

    companion object { private const val ACTION_MOOD = "com.fynux.nex30.MOOD." }
}
