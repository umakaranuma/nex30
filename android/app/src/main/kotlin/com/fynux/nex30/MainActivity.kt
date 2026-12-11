package com.fynux.nex30

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// RevenueCat requires a FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    private var waiting: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.fynux.nex30/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "pin") {
                    KuralWidgetProvider.requestPin(this)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.fynux.nex30/lock_screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(status())
                    "enable" -> enable(result)
                    "disable" -> {
                        LockScreenThought.disable(this)
                        result.success(status())
                    }
                    "refresh" -> {
                        LockScreenThought.refresh(this, force = true)
                        result.success(status())
                    }
                    "openSettings" -> {
                        openNotificationSettings()
                        result.success(null)
                    }
                    "openLockScreenSettings" -> {
                        openLockScreenSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun status() = mapOf(
        "enabled" to LockScreenThought.isEnabled(this),
        "allowed" to LockScreenThought.isAllowed(this),
    )

    /** Android 13 and later ask the reader before any notification. */
    private fun enable(result: MethodChannel.Result) {
        val needsPermission = Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        if (needsPermission) {
            waiting?.success(status())
            waiting = result
            ActivityCompat.requestPermissions(
                this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST,
            )
        } else {
            LockScreenThought.enable(this)
            result.success(status())
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, permissions, grants)
        if (code != REQUEST) return
        // Remembered even when refused, so allowing it in Settings is enough.
        LockScreenThought.enable(this)
        waiting?.success(status())
        waiting = null
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
        }
        startActivity(intent)
    }

    /**
     * The phone's Notifications page, where the lock screen style (cards or
     * icons only) is chosen. The action is not public API, hence the fallback.
     */
    private fun openLockScreenSettings() {
        try {
            startActivity(Intent("android.settings.NOTIFICATION_SETTINGS"))
        } catch (_: ActivityNotFoundException) {
            openNotificationSettings()
        }
    }

    private companion object {
        const val REQUEST = 3001
    }
}
