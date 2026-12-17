package com.maoneart.maoneauto

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.ContactsContract
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.text.TextUtils
import android.util.Log
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.maoneart.maoneauto/service"
    private val REQ_READ_CONTACTS = 1001
    private var pendingContactsResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val isDark = prefs.getBoolean("flutter.is_dark_mode", true)
        applyNativeSystemUi(isDark)
    }

    private fun applyNativeSystemUi(isDark: Boolean) {
        runOnUiThread {
            try {
                window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS)
                @Suppress("DEPRECATION")
                window.clearFlags(WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS or WindowManager.LayoutParams.FLAG_TRANSLUCENT_NAVIGATION)

                @Suppress("DEPRECATION")
                window.statusBarColor = if (isDark) Color.BLACK else Color.parseColor("#F2F2F7")
                @Suppress("DEPRECATION")
                window.navigationBarColor = if (isDark) Color.parseColor("#161618") else Color.parseColor("#F9F9FB")

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    window.isNavigationBarContrastEnforced = false
                    window.isStatusBarContrastEnforced = false
                }

                val controller = WindowCompat.getInsetsController(window, window.decorView)
                controller.isAppearanceLightStatusBars = !isDark
                controller.isAppearanceLightNavigationBars = !isDark
            } catch (e: Exception) {
                Log.w("MainActivity", "applyNativeSystemUi error: ${e.message}")
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Pastikan component dan rebind aktif sejak app diinisialisasi
        enableNotificationService()
        rebindNotificationService()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "enableNotificationComponent" -> {
                    enableNotificationService()
                    rebindNotificationService()
                    result.success(true)
                }
                "isNotificationServiceEnabled" -> {
                    result.success(isNotificationServiceEnabled())
                }
                "isListenerConnected" -> {
                    result.success(MaoneAutoNotificationService.isServiceConnected)
                }
                "openNotificationSettings" -> {
                    enableNotificationService()
                    try {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("UNAVAILABLE", "Cannot open settings: ${e.message}", null)
                    }
                }
                "openAppDetailsSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:$packageName")
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("UNAVAILABLE", "Cannot open app details: ${e.message}", null)
                    }
                }
                "rebindService" -> {
                    forceReconnectService()
                    result.success(true)
                }
                "getServiceLogs" -> {
                    result.success(ServiceLogManager.getLogs())
                }
                "clearServiceLogs" -> {
                    ServiceLogManager.clearLogs()
                    result.success(true)
                }
                "setSystemUiMode" -> {
                    val isDark = call.argument<Boolean>("isDark") ?: true
                    applyNativeSystemUi(isDark)
                    result.success(true)
                }
                "simulateTestMessage" -> {
                    try {
                        val sender = call.argument<String>("sender") ?: "Penguji WA"
                        val message = call.argument<String>("message") ?: "hay"
                        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                        val reply = MaoneAutoNotificationService.simulateTestReply(sender, message, prefs)
                        result.success(reply)
                    } catch (e: Throwable) {
                        result.success("Error: ${e.message}")
                    }
                }
                "getDeviceContacts" -> {
                    val granted = ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        loadDeviceContactsAsync(result)
                    } else {
                        pendingContactsResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.READ_CONTACTS), REQ_READ_CONTACTS)
                    }
                }
                "getCooldownContacts" -> {
                    try {
                        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                        val db = ContactHistoryDb.getInstance(applicationContext)
                        db.migrateFromPrefsIfNeeded(prefs)
                        val list = db.getAllContacts().map { rec ->
                            mapOf(
                                "key" to rec.senderKey,
                                "displayName" to rec.displayName,
                                "lastChatMs" to rec.lastChatMs,
                                "defaultRepliedMs" to rec.lastDefaultReplyMs,
                                "chatCount" to rec.chatCount
                            )
                        }
                        result.success(list)
                    } catch (e: Exception) {
                        result.error("COOLDOWN_ERR", e.message, null)
                    }
                }
                "resetContactCooldown" -> {
                    try {
                        val key = call.argument<String>("key")
                        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                        val db = ContactHistoryDb.getInstance(applicationContext)
                        val editor = prefs.edit()
                        if (!key.isNullOrBlank()) {
                            db.deleteContact(key)
                            editor.remove("flutter.last_chat_ms_$key")
                            editor.remove("flutter.default_replied_ms_$key")
                            editor.remove("flutter.welcomed_$key")
                            editor.remove("flutter.manual_pause_ms_$key")
                        } else {
                            db.clearAll()
                            for (k in prefs.all.keys.toList()) {
                                if (k.startsWith("flutter.last_chat_ms_") ||
                                    k.startsWith("flutter.default_replied_ms_") ||
                                    k.startsWith("flutter.welcomed_") ||
                                    k.startsWith("flutter.manual_pause_ms_")) {
                                    editor.remove(k)
                                }
                            }
                        }
                        editor.apply()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("RESET_ERR", e.message, null)
                    }
                }
                "getReplyStats" -> {
                    try {
                        val db = ContactHistoryDb.getInstance(applicationContext)
                        result.success(db.getReplyStats())
                    } catch (e: Exception) {
                        result.error("STATS_ERR", e.message, null)
                    }
                }
                "getReplyLogs" -> {
                    try {
                        val limit = call.argument<Int>("limit") ?: 100
                        val db = ContactHistoryDb.getInstance(applicationContext)
                        result.success(db.getReplyLogs(limit))
                    } catch (e: Exception) {
                        result.error("LOGS_ERR", e.message, null)
                    }
                }
                "clearReplyLogs" -> {
                    try {
                        val db = ContactHistoryDb.getInstance(applicationContext)
                        db.clearReplyLogs()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("CLEAR_LOGS_ERR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        enableNotificationService()
        rebindNotificationService()
    }

    private fun enableNotificationService() {
        try {
            val componentName = ComponentName(this, MaoneAutoNotificationService::class.java)
            val currentState = packageManager.getComponentEnabledSetting(componentName)
            if (currentState != PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                packageManager.setComponentEnabledSetting(
                    componentName,
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
        } catch (e: Exception) {
            Log.e("MainActivity", "Error enabling component: ${e.message}")
        }
    }

    private fun rebindNotificationService() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                if (isNotificationServiceEnabled()) {
                    val componentName = ComponentName(this, MaoneAutoNotificationService::class.java)
                    NotificationListenerService.requestRebind(componentName)
                }
            }
        } catch (e: Exception) {
            Log.e("MainActivity", "Error requesting rebind: ${e.message}")
        }
    }

    private fun forceReconnectService() {
        try {
            val componentName = ComponentName(this, MaoneAutoNotificationService::class.java)
            val pm = packageManager
            pm.setComponentEnabledSetting(
                componentName,
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP
            )
            pm.setComponentEnabledSetting(
                componentName,
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                NotificationListenerService.requestRebind(componentName)
            }
        } catch (e: Exception) {
            Log.e("MainActivity", "Error forcing reconnect: ${e.message}")
        }
    }

    private fun isNotificationServiceEnabled(): Boolean {
        try {
            val packages = androidx.core.app.NotificationManagerCompat.getEnabledListenerPackages(this)
            if (packages.contains(packageName)) {
                return true
            }
        } catch (_: Exception) {}

        val pkgName = packageName
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
        if (!TextUtils.isEmpty(flat)) {
            val names = flat.split(":").toTypedArray()
            for (name in names) {
                val cn = ComponentName.unflattenFromString(name)
                if (cn != null && TextUtils.equals(pkgName, cn.packageName)) {
                    return true
                }
            }
        }
        return false
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_READ_CONTACTS) {
            val res = pendingContactsResult
            pendingContactsResult = null
            if (res != null) {
                if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                    loadDeviceContactsAsync(res)
                } else {
                    res.error("PERMISSION_DENIED", "Izin akses kontak ditolak.", null)
                }
            }
        }
    }

    private fun loadDeviceContactsAsync(result: MethodChannel.Result) {
        Thread {
            try {
                val contacts = mutableListOf<Map<String, String>>()
                val seen = HashSet<String>()
                val cursor = contentResolver.query(
                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                    arrayOf(
                        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                        ContactsContract.CommonDataKinds.Phone.NUMBER
                    ),
                    null,
                    null,
                    "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} ASC"
                )
                cursor?.use { c ->
                    val nameIdx = c.getColumnIndex(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
                    val numIdx = c.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NUMBER)
                    while (c.moveToNext()) {
                        val name = if (nameIdx >= 0) c.getString(nameIdx)?.trim() ?: "" else ""
                        val phone = if (numIdx >= 0) c.getString(numIdx)?.trim() ?: "" else ""
                        if (name.isEmpty() && phone.isEmpty()) continue
                        val digits = phone.replace(Regex("[^0-9]"), "")
                        val dedupKey = "${name.lowercase()}_$digits"
                        if (seen.add(dedupKey)) {
                            contacts.add(mapOf("name" to name, "phone" to phone))
                        }
                    }
                }
                runOnUiThread { result.success(contacts) }
            } catch (e: Exception) {
                runOnUiThread { result.error("LOAD_FAILED", e.message ?: "Gagal membaca kontak", null) }
            }
        }.start()
    }
}
