package com.fynux.nex30

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Keeps the lock screen card current, and restores it after a restart. */
class LockScreenReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action.startsWith(ThoughtControls.ACTION)) {
            ThoughtControls.apply(context, action.removePrefix(ThoughtControls.ACTION))
            return
        }
        val restored = intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        LockScreenThought.refresh(context, force = restored)
    }

    companion object {
        const val REFRESH = "com.fynux.nex30.LOCK_SCREEN_REFRESH"
    }
}
