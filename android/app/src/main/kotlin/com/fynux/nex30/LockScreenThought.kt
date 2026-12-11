package com.fynux.nex30

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * Today's thought as a silent card on the lock screen. Most Android phones do
 * not allow app widgets there, and a notification works on all of them.
 */
object LockScreenThought {
    const val CHANNEL_ID = "lock_screen_thought"
    private const val NOTIFICATION_ID = 30
    private const val PREFS = "nex30_lock_screen"

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(context: Context) = prefs(context).getBoolean("enabled", false)

    /** False when the reader has blocked the app or this kind of notification. */
    fun isAllowed(context: Context): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val channel = context.getSystemService(NotificationManager::class.java)
            .getNotificationChannel(CHANNEL_ID)
        return channel?.importance != NotificationManager.IMPORTANCE_NONE
    }

    fun enable(context: Context) {
        prefs(context).edit().putBoolean("enabled", true).apply()
        createChannel(context)
        refresh(context, force = true)
    }

    fun disable(context: Context) {
        prefs(context).edit().clear().apply()
        context.getSystemService(AlarmManager::class.java).cancel(alarm(context))
        NotificationManagerCompat.from(context).cancel(NOTIFICATION_ID)
    }

    /**
     * Posts the current thought. Unless [force] is set, an unchanged thought is
     * left alone, so a card the reader swiped away stays away until it changes.
     */
    fun refresh(context: Context, force: Boolean) {
        if (!isEnabled(context)) return
        schedule(context)
        if (!isAllowed(context)) return
        createChannel(context)
        val thought = KuralThought.current(context)
        val signature = "${thought.primary}|${thought.secondary}"
        if (!force && signature == prefs(context).getString("posted", null)) return

        val full = listOf(thought.primary, thought.secondary)
            .filter { it.isNotEmpty() }
            .joinToString("\n\n")
        val open = PendingIntent.getActivity(
            context, NOTIFICATION_ID, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_nex30)
            .setColor(0xFF59D2CC.toInt())
            .setContentTitle(thought.primary)
            .setContentText(thought.secondary.ifEmpty { thought.author })
            .setStyle(
                NotificationCompat.BigTextStyle()
                    .setBigContentTitle(thought.author)
                    .bigText(full),
            )
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(open)
            .setOngoing(true)
            // Not setSilent: some phones shrink "silent" notifications on the
            // lock screen. The channel already has no sound or vibration.
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .build()
        try {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
            prefs(context).edit().putString("posted", signature).apply()
        } catch (_: SecurityException) {
            // Permission was withdrawn between the check and the post.
        }
    }

    private fun createChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        // Default importance, because many phones hide "silent" notifications
        // from the lock screen. It still makes no sound and no vibration.
        val channel = NotificationChannel(
            CHANNEL_ID, "Lock screen thought", NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Today's thought, readable without unlocking"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
            lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        }
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun alarm(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, NOTIFICATION_ID,
        Intent(context, LockScreenReceiver::class.java).setAction(LockScreenReceiver.REFRESH),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Inexact and non-waking: it needs no special permission and costs little. */
    private fun schedule(context: Context) {
        context.getSystemService(AlarmManager::class.java).setInexactRepeating(
            AlarmManager.RTC,
            System.currentTimeMillis() + AlarmManager.INTERVAL_HOUR,
            AlarmManager.INTERVAL_HOUR,
            alarm(context),
        )
    }
}
