package com.fynux.nex30

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class KuralWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(context, manager, it) }
    }

    /** A resized widget has room for more, or less. */
    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle,
    ) {
        render(context, manager, id)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        if (action.startsWith(ThoughtControls.ACTION)) {
            ThoughtControls.apply(context, action.removePrefix(ThoughtControls.ACTION))
        }
    }

    private fun render(context: Context, manager: AppWidgetManager, id: Int) {
        manager.updateAppWidget(id, views(context, id))
    }

    /** The widget as this reader has it: their thought, design and theme. */
    private fun views(context: Context, id: Int): RemoteViews {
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
        // Deep glass is light or dark with the app. "dark" until the app says,
        // as that is what the widget looked like before it was asked.
        val appearance = prefs.getString("widget_appearance", "dark")
        val night = (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES
        val lightNow = appearance == "light" || (appearance == "system" && !night)
        // From Android 12 the home screen can swap by itself when the phone does.
        // Older phones catch up the next time the widget is redrawn.
        val swaps = appearance == "system" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        val glass = design == "glass_dark"
        views.setInt(R.id.widget_body, "setBackgroundResource", when (design) {
            "midnight" -> R.drawable.kural_widget_midnight
            "teal" -> R.drawable.kural_widget_teal
            "sunrise" -> R.drawable.kural_widget_sunrise
            "forest" -> R.drawable.kural_widget_forest
            "rose" -> R.drawable.kural_widget_rose
            "paper" -> R.drawable.kural_widget_paper
            "ink" -> R.drawable.kural_widget_ink
            else -> when {
                swaps -> R.drawable.kural_widget_glass_auto
                lightNow -> R.drawable.kural_widget_glass_light
                else -> R.drawable.kural_widget_background
            }
        })
        // The app publishes the colours that go with the chosen design.
        fun color(key: String, fallback: String) = try {
            Color.parseColor(prefs.getString(key, fallback))
        } catch (_: IllegalArgumentException) {
            Color.parseColor(fallback)
        }
        /** Gives [method] of a view the colour called [key] in this design. */
        fun paint(viewId: Int, method: String, key: String, fallback: String) {
            val dark = color("widget_$key", fallback)
            val light = if (glass) color("widget_light_$key", fallback) else dark
            if (swaps && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setColorInt(viewId, method, light, dark)
            } else {
                views.setInt(viewId, method, if (lightNow) light else dark)
            }
        }
        fun tint(viewId: Int, key: String, fallback: String) = paint(viewId, "setTextColor", key, fallback)

        views.setTextViewText(R.id.widget_tamil, thought.primary)
        views.setTextViewText(R.id.widget_english, thought.secondary)
        views.setTextViewText(R.id.widget_author, thought.author)
        tint(R.id.widget_label, "accent", "#59D2CC")
        tint(R.id.widget_date, "muted", "#B8C7D6")
        tint(R.id.widget_tamil, "text", "#F5F8FB")
        tint(R.id.widget_english, "muted", "#B8C7D6")
        tint(R.id.widget_author, "muted", "#B8C7D6")
        for (art in listOf(R.id.widget_art_strong, R.id.widget_art_soft, R.id.widget_divider)) {
            paint(art, "setColorFilter", "accent", "#59D2CC")
        }
        // On a short widget the words come first: the ornament line goes and the
        // translation keeps to one line. Zero means the size is not known yet.
        val options = AppWidgetManager.getInstance(context).getAppWidgetOptions(id)
        val height = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT) ?: 0
        val width = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) ?: 0
        // A couplet or verse keeps its own lines, set a little smaller, where
        // there is the width for it. Anything else may wrap as it needs.
        val lines = thought.primary.count { it == '\n' } + 1
        val narrow = width in 1..259
        views.setInt(R.id.widget_tamil, "setMaxLines", if (lines > 1 && !narrow) lines else 4)
        val short = height in 1..(if (pro) 200 else 160)
        views.setViewVisibility(R.id.widget_divider, if (short) View.GONE else View.VISIBLE)
        views.setViewVisibility(R.id.widget_english, if (thought.secondary.isEmpty()) View.GONE else View.VISIBLE)
        views.setInt(R.id.widget_english, "setMaxLines", if (short) 1 else 2)
        val open = Intent(context, MainActivity::class.java)
        views.setOnClickPendingIntent(R.id.widget_body, PendingIntent.getActivity(context, id, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        val chip = when {
            design == "paper" -> R.drawable.kural_widget_chip_light
            glass && swaps -> R.drawable.kural_widget_chip_glass_auto
            glass && lightNow -> R.drawable.kural_widget_chip_glass_light
            else -> R.drawable.kural_widget_chip
        }
        val selected = when {
            design == "paper" -> R.drawable.kural_widget_selected_light
            glass && swaps -> R.drawable.kural_widget_selected_glass_auto
            glass && lightNow -> R.drawable.kural_widget_selected_glass_light
            else -> R.drawable.kural_widget_selected
        }
        views.setInt(R.id.widget_author, "setBackgroundResource", chip)
        views.setViewVisibility(R.id.widget_moods, if (pro) View.VISIBLE else View.GONE)
        // On a narrow widget only the emoji fits.
        fun label(emoji: String, name: String) = if (width in 1..299) emoji else "$emoji\n$name"
        val ids = listOf(
            R.id.mood_daily, R.id.mood_sad, R.id.mood_focus,
            R.id.mood_calm, R.id.mood_anxious, R.id.mood_angry,
        )
        val buttons = ids.zip(ThoughtControls.MOODS) { viewId, mood ->
            Triple(viewId, mood.id, label(mood.emoji, mood.label))
        } + Triple(R.id.mood_next, ThoughtControls.NEXT, label("🔄", "Next"))
        // The header names the mood the thought was chosen for.
        val current = ThoughtControls.MOODS.firstOrNull { it.id == thought.mood }
        views.setTextViewText(
            R.id.widget_label,
            if (pro && current != null) "✦  Nex30  ·  ${current.emoji} ${current.label}" else "✦  Nex30",
        )
        // The buttons take room, so the words are given back some of the margin.
        val density = context.resources.displayMetrics.density
        fun px(dp: Int) = (dp * density).toInt()
        views.setViewPadding(
            R.id.widget_content, px(16), px(if (pro && short) 10 else 14),
            px(16), px(if (pro) 4 else 12),
        )
        buttons.forEachIndexed { i, (viewId, value, text) ->
            views.setTextViewText(viewId, text)
            views.setViewVisibility(viewId, if (pro) View.VISIBLE else View.GONE)
            val intent = Intent(context, KuralWidgetProvider::class.java).setAction(ThoughtControls.ACTION + value)
            views.setOnClickPendingIntent(viewId, PendingIntent.getBroadcast(context, id * 10 + i,
                intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            tint(viewId, "text", "#F5F8FB")
            views.setInt(viewId, "setBackgroundResource", if (value == thought.mood) selected else chip)
        }
        return views
    }

    companion object {
        /**
         * Opens Android's "Add to home screen" sheet. The sheet belongs to the
         * phone and takes its colours; the widget pictured in it is ours.
         */
        fun requestPin(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = AppWidgetManager.getInstance(context)
            if (!manager.isRequestPinAppWidgetSupported) return
            // Without a picture of our own, the sheet shows the plain sample from
            // the layout, which cannot know what the reader chose in the app.
            val extras = Bundle()
            extras.putParcelable(
                AppWidgetManager.EXTRA_APPWIDGET_PREVIEW,
                KuralWidgetProvider().views(context, 0),
            )
            manager.requestPinAppWidget(
                ComponentName(context, KuralWidgetProvider::class.java), extras, null,
            )
        }

        fun redraw(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, KuralWidgetProvider::class.java))
            ids.forEach { KuralWidgetProvider().render(context, manager, it) }
        }
    }
}
