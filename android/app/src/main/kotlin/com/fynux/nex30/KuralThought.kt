package com.fynux.nex30

import android.content.Context
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import java.util.TimeZone

/**
 * The thought to show right now. The home screen widget and the lock screen
 * card both read it from here, so they always agree.
 */
data class KuralThought(
    val tamil: String,
    val english: String,
    val author: String,
    val mood: String,
    val language: String,
    val pro: Boolean,
) {
    /** The line to lead with, in the reader's language. */
    val primary: String get() = if (language == "english") english else tamil

    /** The translation, only for bilingual readers. */
    val secondary: String get() = if (language == "bilingual") english else ""

    companion object {
        fun current(context: Context): KuralThought {
            val prefs = HomeWidgetPlugin.getData(context)
            val pro = prefs.getBoolean("is_pro", false)
            val mood = if (pro) prefs.getString("active_mood", "daily") ?: "daily" else "daily"
            val pool = try {
                JSONArray(prefs.getString("pool_$mood", "[]"))
            } catch (_: Exception) {
                JSONArray()
            }
            val refresh = if (pro) prefs.getString("widget_refresh_rate", "daily") else "daily"
            val hours = when (refresh) { "hourly" -> 1L; "three_hour" -> 3L; else -> 24L }
            // A daily thought changes at the reader's own midnight, as in quote.dart.
            val now = System.currentTimeMillis()
            val local = if (hours >= 24L) now + TimeZone.getDefault().getOffset(now) else now
            val skips = if (pro) prefs.getInt("thought_skips", 0) else 0
            val quote = if (pool.length() > 0) {
                pool.optJSONObject(((local / (hours * 3600000L) + skips) % pool.length()).toInt())
            } else {
                null
            }
            return KuralThought(
                tamil = quote?.optString("ta")
                    ?: prefs.getString("active_quote_ta", null) ?: "Open Nex30 for today's thought",
                english = quote?.optString("en") ?: prefs.getString("active_quote_en", null) ?: "",
                author = quote?.optString("author") ?: prefs.getString("active_author", null) ?: "Nex30",
                mood = mood,
                language = prefs.getString("widget_language", null) ?: "bilingual",
                pro = pro,
            )
        }
    }
}
