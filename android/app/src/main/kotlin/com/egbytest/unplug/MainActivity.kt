package com.egbytest.unplug

import android.content.Intent
import android.view.KeyEvent
import android.view.WindowManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.pm.PackageManager
import android.content.pm.ApplicationInfo
import androidx.core.content.FileProvider
import java.io.File

class MainActivity : FlutterActivity() {

    private val CHANNEL = "app_closure"
    private val APK_CHANNEL = "unplug/apk"
    private val USAGE_CHANNEL = "unplug/usage"

    /// UsageStats queries used to run on the Android main thread inside the
    /// third-party plugin's handler. A startup refresh runs one query per group
    /// plus a total; while they ran, touches were not delivered and the app sat
    /// on Home for seconds before tabs responded. Run them on a background
    /// thread and reply on the main thread.
    private val usageExecutor = java.util.concurrent.Executors.newSingleThreadExecutor()

    // Results of "installApk". Strings rather than a boolean because "the
    // permission is missing, I sent the user to Settings" and "the installer
    // would not open" are different events: the first is a step in a flow the
    // user can finish, the second is the only one worth an error.
    private val INSTALL_HANDED_OFF = "handed_off"
    private val INSTALL_NEEDS_PERMISSION = "needs_permission"
    private val INSTALL_FAILED = "failed"

    private var channel: MethodChannel? = null
    private var apkChannel: MethodChannel? = null
    private var usageChannel: MethodChannel? = null
    private var pendingApp: String? = null
    private var pendingFeature: String? = null
    private var pendingSkipCountdown: Boolean = false
    private var pendingAccessibilityUnlock: Boolean = false
    private var lockScreenActive = false
    private var pendingNotificationPermission: MethodChannel.Result? = null
    private val NOTIFICATION_PERMISSION_REQUEST = 4711

    private fun enableOverlay() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION).apply {
                data = android.net.Uri.parse("package:$packageName")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            startActivity(intent)
        }
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "lockScreenDismissed" -> { lockScreenActive = false; result.success(true) }
                "openAccessibilitySettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK }); result.success(true)
                }
                "openUsageAccessSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK }); result.success(true)
                }
                "hasUsageAccess" -> {
                    val ops = getSystemService(APP_OPS_SERVICE) as android.app.AppOpsManager
                    result.success(ops.checkOpNoThrow(android.app.AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), packageName) == android.app.AppOpsManager.MODE_ALLOWED)
                }
                "hasAccessibilityEnabled" -> {
                    val our = "$packageName/$packageName.UsageAccessibilityService"
                    result.success((Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: "").split(":").contains(our))
                }
                "hasOverlayPermission" -> {
                    result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this))
                }
                "hasNotificationPermission" -> {
                    result.success(hasNotificationPermission())
                }
                "requestNotificationPermission" -> {
                    requestNotificationPermission(result)
                }
                "openNotificationSettings" -> {
                    openNotificationSettings()
                    result.success(true)
                }
                "requestOverlayPermission" -> {
                    enableOverlay()
                    result.success(true)
                }
                "getDeviceManufacturer" -> {
                    result.success(android.os.Build.MANUFACTURER)
                }
                // Used only by the opt-out active-user ping. The value is sent
                // over HTTPS and hashed with a server-side secret, so the
                // server never stores the raw Android ID.
                "getAndroidId" -> {
                    try {
                        result.success(Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID))
                    } catch (e: Exception) {
                        result.error("ANDROID_ID_FAILED", e.message, null)
                    }
                }
                "getInstalledApps" -> {
                    val pm = packageManager
                    Thread {
                        try {
                            val list = pm.getInstalledApplications(PackageManager.GET_META_DATA).mapNotNull {
                                if (pm.getLaunchIntentForPackage(it.packageName) != null) {
                                    val sys = (it.flags and ApplicationInfo.FLAG_SYSTEM) != 0 && (it.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0
                                    mapOf("name" to pm.getApplicationLabel(it).toString(), "packageName" to it.packageName, "isSystem" to if (sys) "true" else "false")
                                } else null
                            }
                            runOnUiThread { result.success(list) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("GET_APPS_FAILED", e.message, null) }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }

        // In-app update install. Kept on its own channel because it is the only
        // path that touches another package on disk, and mixing it with the
        // lock-screen channel would mean every lockdown change had to be
        // reasoned about against this code.
        apkChannel = MethodChannel(engine.dartExecutor.binaryMessenger, APK_CHANNEL)
        apkChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrEmpty()) { result.success(INSTALL_FAILED); return@setMethodCallHandler }
                    val file = File(path)
                    if (!file.exists()) { result.success(INSTALL_FAILED); return@setMethodCallHandler }
                    // The per-app "allow from this source" grant cannot be
                    // requested from here — Android only ever shows it from
                    // Settings. Send the user there and say so, so Dart can
                    // tell that answer apart from a real failure. Those two
                    // used to be the same boolean, and the consequence was
                    // that granting the permission and coming back looked
                    // like a broken install.
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()) {
                        openInstallPermissionSettings()
                        result.success(INSTALL_NEEDS_PERMISSION)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = FileProvider.getUriForFile(
                            this, "$packageName.fileprovider", file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(INSTALL_HANDED_OFF)
                    } catch (e: Exception) {
                        result.success(INSTALL_FAILED)
                    }
                }
                "canInstallApk" -> {
                    // Checked on resume: the user may have just granted the
                    // permission in Settings, and the install that was waiting
                    // on it can then finish without another download.
                    result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            packageManager.canRequestPackageInstalls()
                    )
                }
                "openInstallPermissionSettings" -> {
                    openInstallPermissionSettings()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        usageChannel = MethodChannel(engine.dartExecutor.binaryMessenger, USAGE_CHANNEL)
        usageChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "queryAggregatedUsage" -> {
                    val start = (call.argument<Any>("start") as? Number)?.toLong()
                    val end = (call.argument<Any>("end") as? Number)?.toLong()
                    if (start == null || end == null) {
                        result.error("BAD_ARGS", "start and end are required", null)
                        return@setMethodCallHandler
                    }
                    usageExecutor.execute {
                        try {
                            val usm = getSystemService(android.content.Context.USAGE_STATS_SERVICE) as android.app.usage.UsageStatsManager
                            val stats = usm.queryAndAggregateUsageStats(start, end)
                            val out = HashMap<String, Long>()
                            for ((pkg, usage) in stats) {
                                if (pkg != null && usage != null) {
                                    out[pkg] = usage.totalTimeInForeground
                                }
                            }
                            runOnUiThread { result.success(out) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("USAGE_QUERY_FAILED", e.message, null) }
                        }
                    }
                }
                "queryEvents" -> {
                    val start = (call.argument<Any>("start") as? Number)?.toLong()
                    val end = (call.argument<Any>("end") as? Number)?.toLong()
                    if (start == null || end == null) {
                        result.error("BAD_ARGS", "start and end are required", null)
                        return@setMethodCallHandler
                    }
                    val packages = call.argument<List<*>>("packages")
                        ?.mapNotNull { it?.toString()?.trim() }
                        ?.filter { it.isNotEmpty() }
                        ?.toSet()
                        ?: emptySet()
                    usageExecutor.execute {
                        try {
                            val usm = getSystemService(android.content.Context.USAGE_STATS_SERVICE) as android.app.usage.UsageStatsManager
                            val events = usm.queryEvents(start, end)
                            val event = android.app.usage.UsageEvents.Event()
                            val out = ArrayList<Map<String, Any>>()
                            while (events.hasNextEvent()) {
                                events.getNextEvent(event)
                                val pkg = event.packageName?.trim() ?: continue
                                if (packages.isNotEmpty() && pkg !in packages) continue
                                val type = event.eventType
                                // Only events that open/close a foreground interval matter.
                                if (type != 1 && type != 2 && type != 23) continue
                                out.add(mapOf(
                                    "eventType" to type.toString(),
                                    "timeStamp" to event.timeStamp.toString(),
                                    "packageName" to pkg,
                                ))
                            }
                            runOnUiThread { result.success(out) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("USAGE_EVENTS_FAILED", e.message, null) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        handleIntent(intent)
    }

    /**
     * Android 13+ gates notifications behind a runtime permission. Without
     * this the time-alert channel exists but every post is dropped silently,
     * which reads as the feature being broken rather than as a permission.
     */
    private fun hasNotificationPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (hasNotificationPermission()) {
            result.success(true)
            return
        }
        // Android shows one dialog at a time; a second request while the first
        // is still open would be answered by the system with no result.
        if (pendingNotificationPermission != null) {
            result.success(false)
            return
        }
        pendingNotificationPermission = result
        requestPermissions(
            arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
            NOTIFICATION_PERMISSION_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != NOTIFICATION_PERMISSION_REQUEST) return
        pendingNotificationPermission?.success(
            grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        )
        pendingNotificationPermission = null
    }

    private fun openNotificationSettings() {
        try {
            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            })
        } catch (_: Exception) {
            // Not every OEM ships the per-app notification screen. The app
            // details page still gets the user within one tap of it.
            try {
                startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = android.net.Uri.parse("package:$packageName")
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                })
            } catch (_: Exception) {}
        }
    }

    private fun openInstallPermissionSettings() {
        try {
            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                data = android.net.Uri.parse("package:$packageName")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            startActivity(intent)
        } catch (_: Exception) {
            // Some OEM builds ship without this screen. Fall back to the
            // generic list rather than crashing; the user can still find it.
            try {
                startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                })
            } catch (_: Exception) {}
        }
    }

    override fun onResume() {
        super.onResume()
        if (pendingAccessibilityUnlock) {
            pendingAccessibilityUnlock = false
            sendAccessibilityUnlock()
        }
        val app = pendingApp ?: return
        val feat = pendingFeature
        val skip = pendingSkipCountdown
        pendingApp = null; pendingFeature = null; pendingSkipCountdown = false
        enterLockScreenMode(app, feat ?: "", skip)
    }

    private fun sendAccessibilityUnlock() {
        var attempts = 0
        val h = android.os.Handler(android.os.Looper.getMainLooper())
        fun trySend() {
            attempts++
            val engine = flutterEngine
            if (engine != null && engine.dartExecutor.isExecutingDart && channel != null) {
                channel!!.invokeMethod("showAccessibilityUnlock", null, object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        if (result == false && attempts < 10) {
                            h.postDelayed({ trySend() }, 300)
                        }
                    }
                    override fun error(code: String, msg: String?, details: Any?) {
                        if (attempts < 10) h.postDelayed({ trySend() }, 300)
                    }
                    override fun notImplemented() {}
                })
            } else if (attempts < 10) {
                h.postDelayed({ trySend() }, 300)
            }
        }
        h.postDelayed({ trySend() }, 200)
    }

    private fun enterLockScreenMode(app: String, feature: String, skipCountdown: Boolean) {
        lockScreenActive = true
        window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
        window.addFlags(WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && Settings.canDrawOverlays(this)) {
            window.setType(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY)
        }

        // retry method channel up to 3s
        var attempts = 0
        val h = android.os.Handler(android.os.Looper.getMainLooper())
        fun trySend() {
            attempts++
            val engine = flutterEngine
            if (engine != null && engine.dartExecutor.isExecutingDart && channel != null) {
                channel!!.invokeMethod("showLockScreen", mapOf(
                    "appName" to app,
                    "bannedFeature" to feature,
                    "skipCountdown" to skipCountdown
                ), object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        if (result == false) {
                            if (attempts < 10) h.postDelayed({ trySend() }, 300)
                            else lockScreenActive = false
                        }
                    }
                    override fun error(code: String, msg: String?, details: Any?) {
                        if (attempts < 10) h.postDelayed({ trySend() }, 300)
                        else lockScreenActive = false
                    }
                    override fun notImplemented() {
                        lockScreenActive = false
                    }
                })
            } else if (attempts < 10) {
                h.postDelayed({ trySend() }, 300)
            } else {
                lockScreenActive = false
            }
        }
        h.postDelayed({ trySend() }, 200)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && lockScreenActive) {
            window.decorView.systemUiVisibility = (
                android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                android.view.View.SYSTEM_UI_FLAG_FULLSCREEN or
                android.view.View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                android.view.View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                android.view.View.SYSTEM_UI_FLAG_LAYOUT_STABLE
            )
        }
    }

    override fun onBackPressed() { if (lockScreenActive) return; super.onBackPressed() }
    override fun onKeyDown(key: Int, event: KeyEvent?): Boolean {
        if (lockScreenActive && key == KeyEvent.KEYCODE_BACK) return true
        return super.onKeyDown(key, event)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
        if (pendingAccessibilityUnlock) {
            pendingAccessibilityUnlock = false
            sendAccessibilityUnlock()
        }
    }

    override fun onDestroy() {
        usageExecutor.shutdown()
        super.onDestroy()
    }

    private fun handleIntent(intent: Intent) {
        if (intent.getBooleanExtra("SHOW_ACCESSIBILITY_UNLOCK", false)) {
            pendingAccessibilityUnlock = true
            intent.removeExtra("SHOW_ACCESSIBILITY_UNLOCK")
        }
        val app = intent.getStringExtra("SHOW_LOCK_SCREEN_APP_NAME") ?: return
        pendingApp = app
        pendingFeature = intent.getStringExtra("SHOW_LOCK_SCREEN_FEATURE_NAME")
        pendingSkipCountdown = intent.getBooleanExtra("SHOW_LOCK_SCREEN_SKIP_COUNTDOWN", false)
        intent.removeExtra("SHOW_LOCK_SCREEN_APP_NAME")
        intent.removeExtra("SHOW_LOCK_SCREEN_FEATURE_NAME")
        intent.removeExtra("SHOW_LOCK_SCREEN_SKIP_COUNTDOWN")
    }
}
