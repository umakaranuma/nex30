package com.fynux.nex30

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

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
        }
    }

    private fun render(context: Context, manager: AppWidgetManager, id: Int) {
        val prefs = HomeWidgetPlugin.getData(context)
        val pro = prefs.getBoolean("is_pro", false)
        val mood = if (pro) prefs.getString("active_mood", "daily") ?: "daily" else "daily"
        val pool = try { JSONArray(prefs.getString("pool_$mood", "[]")) } catch (_: Exception) { JSONArray() }
        val refresh = if (pro) prefs.getString("widget_refresh_rate", "daily") else "daily"
        val hours = when (refresh) { "hourly" -> 1L; "three_hour" -> 3L; else -> 24L }
        val index = if (pool.length() > 0) ((System.currentTimeMillis() / (hours * 3600000L)) % pool.length()).toInt() else -1
        val quote = if (index >= 0) pool.optJSONObject(index) else null
        val language = prefs.getString("widget_language", "bilingual")
        val ta = quote?.optString("ta") ?: prefs.getString("active_quote_ta", "Open Nex30 for today's thought")
        val en = quote?.optString("en") ?: prefs.getString("active_quote_en", "")
        val author = quote?.optString("author") ?: prefs.getString("active_author", "Nex30")
        val font = if (pro) prefs.getString("widget_font", "noto_sans") else "noto_sans"
        val layout = when (font) {
            "baloo" -> R.layout.kural_widget_baloo
            "kavivanar" -> R.layout.kural_widget_kavivanar
            else -> R.layout.kural_widget
        }
        val views = RemoteViews(context.packageName, layout)
        val theme = if (pro) prefs.getString("widget_theme", "glass_dark") else "glass_dark"
        views.setInt(R.id.widget_body, "setBackgroundResource", when (theme) {
            "midnight" -> R.drawable.kural_widget_midnight
            "teal" -> R.drawable.kural_widget_teal
            else -> R.drawable.kural_widget_background
        })
        views.setTextViewText(R.id.widget_tamil, if (language == "english") en else ta)
        views.setTextViewText(R.id.widget_english, if (language == "bilingual") en else "")
        views.setTextViewText(R.id.widget_author, author)
        val open = Intent(context, MainActivity::class.java)
        views.setOnClickPendingIntent(R.id.widget_body, PendingIntent.getActivity(context, id, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        val moodButtons = listOf(R.id.mood_daily to "daily", R.id.mood_sad to "sad",
            R.id.mood_focus to "focus", R.id.mood_calm to "calm")
        moodButtons.forEachIndexed { i, (viewId, value) ->
            views.setViewVisibility(viewId, if (pro) android.view.View.VISIBLE else android.view.View.GONE)
            val intent = Intent(context, KuralWidgetProvider::class.java).setAction(ACTION_MOOD + value)
            views.setOnClickPendingIntent(viewId, PendingIntent.getBroadcast(context, id * 10 + i,
                intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            views.setInt(viewId, "setBackgroundResource", if (value == mood) R.drawable.kural_widget_selected else R.drawable.kural_widget_chip)
        }
        manager.updateAppWidget(id, views)
    }

    companion object { private const val ACTION_MOOD = "com.fynux.nex30.MOOD." }
}
