package com.maoneart.maoneauto

import android.app.Notification
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

object ServiceLogManager {
    val logs = java.util.concurrent.CopyOnWriteArrayList<String>()

    fun log(msg: String) {
        val time = SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(java.util.Date())
        val entry = "[$time] $msg"
        logs.add(entry)
        while (logs.size > 50) {
            logs.removeAt(0)
        }
        Log.i("MaoneAutoService", msg)
    }

    fun getLogs(): List<String> = logs.toList()
    fun clearLogs() = logs.clear()
}

class MaoneAutoNotificationService : NotificationListenerService() {

    companion object {
        const val MULTI_REPLY_SEP = "\u001E<<MAONE_NEXT_CHAT>>\u001E"
        const val IGNORE_RULE_SENTINEL = "\u001E<<MAONE_IGNORE_RULE>>\u001E"
        var isServiceConnected: Boolean = false
        var instance: MaoneAutoNotificationService? = null

        fun simulateTestReply(sender: String, messageText: String, prefs: android.content.SharedPreferences): String {
            try {
                val service = instance ?: MaoneAutoNotificationService()
                ServiceLogManager.log("🧪 [TEST SIMULASI] Pesan masuk dari '$sender': '$messageText'")
                val reply = service.computeReply(sender, messageText, prefs, isTestSimulation = true)
                if (reply.isNullOrBlank()) {
                    ServiceLogManager.log("⚠️ [TEST SIMULASI] Tidak ada balasan yang cocok untuk '$messageText'")
                    return "⚠️ Tidak ada balasan yang cocok."
                }
                ServiceLogManager.log("✅ [TEST SIMULASI] Balasan dihasilkan: '$reply'")
                return reply
            } catch (t: Throwable) {
                ServiceLogManager.log("❌ [TEST SIMULASI] Error: ${t.message}")
                return "Error: ${t.message}"
            }
        }
    }

    private val TAG = "MaoneAutoService"
    private val processedKeys = mutableMapOf<String, Long>()
    private val lastReplyPerSender = mutableMapOf<String, Long>()
    private val recentSentReplies = java.util.concurrent.ConcurrentHashMap<String, Long>()
    @Volatile private var lastMatchedRuleDelaySeconds: Int = 0
    @Volatile private var lastMatchedRuleTrigger: String = ""
    private var contactDb: ContactHistoryDb? = null

    private fun getDb(): ContactHistoryDb? {
        if (contactDb != null) return contactDb
        return try {
            val db = ContactHistoryDb.getInstance(applicationContext)
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            db.migrateFromPrefsIfNeeded(prefs)
            contactDb = db
            db
        } catch (_: Exception) {
            null
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        try {
            val policy = android.os.StrictMode.ThreadPolicy.Builder().permitAll().build()
            android.os.StrictMode.setThreadPolicy(policy)
        } catch (_: Exception) {}
        getDb()
        ServiceLogManager.log("🚀 Service onCreate() diinisialisasi (SQLite Contact DB aktif)")
    }

    override fun onDestroy() {
        super.onDestroy()
        instance = null
        ServiceLogManager.log("🛑 Service onDestroy() dihentikan")
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        isServiceConnected = true
        instance = this
        ServiceLogManager.log("🟢 Listener Notifikasi TERHUBUNG ke Android!")
        Log.i(TAG, "MaoneAutoNotificationService listener connected successfully!")
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        isServiceConnected = false
        ServiceLogManager.log("🔴 Listener Notifikasi TERPUTUS dari Android!")
        Log.w(TAG, "MaoneAutoNotificationService listener disconnected!")
        try {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.N) {
                requestRebind(android.content.ComponentName(this, MaoneAutoNotificationService::class.java))
            }
        } catch (_: Exception) {}
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        if (sbn == null) return

        try {
            val packageName = sbn.packageName ?: return
            val supportedPackages = listOf(
                "com.whatsapp",
                "com.whatsapp.w4b",
                "org.telegram.messenger",
                "com.facebook.orca"
            )

            if (!supportedPackages.contains(packageName)) return

            val notification = sbn.notification ?: return

            // 1. Abaikan notifikasi sistem, ongoing event (panggilan/backup), atau group summary ("2 pesan dari 2 obrolan")
            if ((notification.flags and Notification.FLAG_ONGOING_EVENT) != 0) return
            if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

            // 2. Baca pengaturan dari Flutter SharedPreferences & siapkan SQLite DB
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val db = getDb()
            val now = System.currentTimeMillis()
            val extras = notification.extras ?: return
            val chatJid = extractChatJid(sbn, notification)

            // Ekstraksi Title & Text lebih awal agar aktivitas chat/nomor yang sering WA SELALU terekam ke DB APK
            var rawTitle = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
                ?: extras.getString(Notification.EXTRA_TITLE) ?: ""
            if (rawTitle.isEmpty()) {
                rawTitle = extras.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE)?.toString() ?: ""
            }

            var rawText = ""
            var hasPriorSelfMessageInThread = false
            var priorSelfMessageMs = 0L
            try {
                val messagingStyle = androidx.core.app.NotificationCompat.MessagingStyle.extractMessagingStyleFromNotification(notification)
                if (messagingStyle != null && messagingStyle.messages.isNotEmpty()) {
                    val selfDisplayName = extras.getCharSequence("android.selfDisplayName")?.toString()
                    val allMsgs = messagingStyle.messages
                    val lastMsg = allMsgs.lastOrNull()
                    if (lastMsg != null) {
                        val person = lastMsg.person
                        val personName = person?.name?.toString()

                        // Jika person == null atau sama dengan selfDisplayName, berarti pesan terakhir dikirim oleh diri sendiri/bot (echo)
                        val isSelf = person == null || (selfDisplayName != null && personName.equals(selfDisplayName, ignoreCase = true))
                        if (isSelf) {
                            val selfTextNorm = (lastMsg.text?.toString() ?: "")
                                .replace(Regex("[\u200e\u200f\u202a-\u202e\u2066-\u2069]"), "")
                                .trim()
                                .lowercase()
                            val botSentTime = recentSentReplies[selfTextNorm]
                            val isBotEcho = botSentTime != null && (now - botSentTime) < 15000L
                            if (!isBotEcho && rawTitle.isNotBlank()) {
                                val targetSender = cleanNotificationSender(rawTitle)
                                if (targetSender.isNotBlank() &&
                                    !targetSender.equals("WhatsApp", ignoreCase = true) &&
                                    !targetSender.equals("WA Business", ignoreCase = true)
                                ) {
                                    val key = resolveSenderKey(targetSender, chatJid)
                                    db?.markManualPause(key, targetSender, now, chatJid)
                                    if (prefs.getBoolean("flutter.auto_pause_on_manual", false)) {
                                        prefs.edit().putLong("flutter.manual_pause_ms_$key", now).apply()
                                        ServiceLogManager.log("✋ Deteksi balas manual ke '$targetSender' -> tersimpan di DB & Auto-Pause aktif")
                                    } else {
                                        ServiceLogManager.log("💾 Aktivitas balas manual ke '$targetSender' tersimpan ke DB")
                                    }
                                }
                            } else {
                                ServiceLogManager.log("⏸️ Abaikan: Pesan terakhir di chat dikirim oleh diri sendiri/bot (echo)")
                            }
                            return
                        }

                        // Cek apakah di thread notifikasi ini sudah ada balasan dari pemilik HP sebelumnya (tanda chat aktif)
                        if (allMsgs.size > 1) {
                            for (idx in 0 until allMsgs.size - 1) {
                                val m = allMsgs[idx]
                                val mp = m.person
                                val mpName = mp?.name?.toString()
                                val mIsSelf = mp == null || (selfDisplayName != null && mpName.equals(selfDisplayName, ignoreCase = true))
                                if (mIsSelf) {
                                    hasPriorSelfMessageInThread = true
                                    if (m.timestamp > priorSelfMessageMs) {
                                        priorSelfMessageMs = m.timestamp
                                    }
                                }
                            }
                        }

                        if (!lastMsg.text.isNullOrBlank()) {
                            rawText = lastMsg.text.toString()
                            if (!personName.isNullOrBlank() && (rawTitle.isEmpty() || rawTitle.equals("WhatsApp", ignoreCase = true) || rawTitle.equals("WA Business", ignoreCase = true))) {
                                rawTitle = personName
                            }
                        }
                    }
                }
            } catch (_: Exception) {}

            if (rawText.isEmpty()) {
                rawText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
                    ?: extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString() ?: ""
            }
            if (rawText.isEmpty()) {
                val textLines = extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
                if (textLines != null && textLines.isNotEmpty()) {
                    rawText = textLines.lastOrNull()?.toString() ?: ""
                }
            }
            if (rawText.isEmpty()) {
                try {
                    val parcelables = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
                        extras.getParcelableArray(Notification.EXTRA_MESSAGES, android.os.Parcelable::class.java)
                    } else {
                        @Suppress("DEPRECATION")
                        extras.getParcelableArray(Notification.EXTRA_MESSAGES)
                    }
                    if (parcelables != null && parcelables.isNotEmpty()) {
                        val msgs = Notification.MessagingStyle.Message.getMessagesFromBundleArray(parcelables)
                        val last = msgs.lastOrNull()
                        if (last != null && !last.text.isNullOrBlank()) {
                            rawText = last.text.toString()
                        }
                    }
                } catch (_: Exception) {}
            }

            if (rawTitle.isEmpty() || rawText.isEmpty()) return
            if (rawTitle.contains("WhatsApp", ignoreCase = true) && rawText.contains("checking for new messages", ignoreCase = true)) return

            // Bersihkan invisible unicode chars, prefix WA Business / WhatsApp, dan format "(N pesan)"
            var cleanSender = cleanNotificationSender(rawTitle)
            val cleanMsg = rawText.replace(Regex("[\u200e\u200f\u202a-\u202e\u2066-\u2069]"), "").trim()

            // Abaikan echo balasan bot sendiri & teks ringkasan notifikasi sistem
            val cleanMsgNorm = cleanMsg.lowercase()
            val sentTime = recentSentReplies[cleanMsgNorm]
            if (sentTime != null && (now - sentTime) < 15000) {
                ServiceLogManager.log("⏸️ Abaikan echo: Pesan '$cleanMsg' adalah balasan bot (${now - sentTime}ms lalu)")
                return
            }

            val isSummaryText = cleanMsg.matches(Regex("(?i)^\\d+\\s+pesan(\\s+baru)?$")) ||
                                cleanMsg.matches(Regex("(?i)^\\d+\\s+new\\s+messages?$")) ||
                                cleanMsg.equals("1 pesan baru", ignoreCase = true) ||
                                cleanMsg.equals("1 new message", ignoreCase = true)
            if (isSummaryText || cleanSender.equals("WhatsApp", ignoreCase = true) || cleanSender.equals("WA Business", ignoreCase = true)) {
                return
            }

            // Deduplikasi pesan identik dalam 3 detik sebelum mencatat ke DB
            val messageKey = "$packageName:$cleanSender:$cleanMsg"
            val lastSeen = processedKeys[messageKey] ?: 0L
            if (now - lastSeen < 3000) {
                ServiceLogManager.log("🔁 Duplikat terdeteksi untuk '$cleanSender': '$cleanMsg' (${now - lastSeen}ms lalu)")
                return
            }

            // Selalu simpan/perbarui kontak & waktu chat ke Database SQLite APK (bahkan saat auto-reply OFF/Pause/di luar jadwal)
            // agar kontak yang sering WA tidak pernah dianggap kontak baru / tidak aktif 7 hari.
            val senderKey = resolveSenderKey(cleanSender, chatJid)
            val prevContactRecord = db?.recordChatActivity(senderKey, cleanSender, now, chatJid)

            val isEnabled = prefs.getBoolean("flutter.is_auto_reply_enabled", false)
            if (!isEnabled) {
                processedKeys[messageKey] = now
                ServiceLogManager.log("⏸️ Auto-Reply MATI — kontak '$cleanSender' tetap dicatat ke DB")
                return
            }
            if ((prefs.getString("flutter.reply_time_mode", "instantly") ?: "instantly") == "pause") {
                processedKeys[messageKey] = now
                ServiceLogManager.log("⏸️ Mode Jeda aktif — kontak '$cleanSender' tetap dicatat ke DB")
                return
            }
            if (!isWithinActiveSchedule(prefs)) {
                processedKeys[messageKey] = now
                ServiceLogManager.log("🕒 Di luar jadwal aktif — kontak '$cleanSender' tetap dicatat ke DB")
                return
            }

            // 2a. Filter Aplikasi yang Didukung (Supported Apps)
            val supportedAppsJson = prefs.getString("flutter.supported_apps", null)
            if (!supportedAppsJson.isNullOrEmpty()) {
                try {
                    val supportedAppsObj = JSONObject(supportedAppsJson)
                    val isAppAllowed = when (packageName) {
                        "com.whatsapp" -> supportedAppsObj.optBoolean("WhatsApp", true)
                        "com.whatsapp.w4b" -> supportedAppsObj.optBoolean("WhatsApp Business", true)
                        "org.telegram.messenger" -> supportedAppsObj.optBoolean("Telegram", false)
                        "com.facebook.orca" -> supportedAppsObj.optBoolean("Messenger", false)
                        else -> true
                    }
                    if (!isAppAllowed) {
                        processedKeys[messageKey] = now
                        ServiceLogManager.log("⏸️ Abaikan: Aplikasi $packageName dinonaktifkan di pengaturan")
                        return
                    }
                } catch (_: Exception) {}
            }

            ServiceLogManager.log("📩 Notif masuk dari $packageName: '$cleanSender' -> '$cleanMsg'")

            // 2c. Deteksi Pesan Grup WhatsApp (Filter individu/grup kini diatur per-aturan di menu 'Siapa')
            val isGroup = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
                extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION, false)
            } else {
                cleanSender.contains(" @ ")
            }
            if (isGroup) {
                val excludedGroupsJson = prefs.getString("flutter.excluded_groups", "[]") ?: "[]"
                if (isGroupExcluded(cleanSender, rawTitle, excludedGroupsJson)) {
                    processedKeys[messageKey] = now
                    ServiceLogManager.log("🔇 Abaikan grup '$cleanSender': masuk daftar mute/pengecualian grup")
                    return
                }
            }

            // 2d. Filter Target & Pengecualian Kontak (Semua Orang / Daftar Kontak Saya / Kecuali Kontak Tertentu)
            val replyTo = prefs.getString("flutter.reply_to", "all") ?: "all"
            val isPhoneNumber = cleanSender.replace(Regex("[+0-9\\s\\-()]"), "").isEmpty()
            if (replyTo == "contacts") {
                val selectedJson = prefs.getString("flutter.selected_contacts", "[]") ?: "[]"
                val hasSelectedList = selectedJson.isNotBlank() && selectedJson != "[]"
                if (hasSelectedList) {
                    if (!isSenderInList(cleanSender, selectedJson, chatJid)) {
                        processedKeys[messageKey] = now
                        ServiceLogManager.log("👤 Abaikan '$cleanSender': tidak ada di Daftar Kontak Saya yang dipilih")
                        return
                    }
                } else if (isPhoneNumber) {
                    processedKeys[messageKey] = now
                    ServiceLogManager.log("👤 Abaikan '$cleanSender': hanya membalas kontak tersimpan")
                    return
                }
            }
            if (replyTo == "except_contacts") {
                val excludedJson = prefs.getString("flutter.excluded_contacts", "[]") ?: "[]"
                if (isSenderInList(cleanSender, excludedJson, chatJid)) {
                    processedKeys[messageKey] = now
                    ServiceLogManager.log("🚫 Abaikan '$cleanSender': ada di daftar pengecualian kontak")
                    return
                }
            }

            // 2e. Auto-Pause jika pemilik baru saja membalas manual ke kontak ini
            if (prefs.getBoolean("flutter.auto_pause_on_manual", false)) {
                val pauseMins = try {
                    prefs.getInt("flutter.auto_pause_minutes", 15)
                } catch (_: Exception) {
                    try { prefs.getLong("flutter.auto_pause_minutes", 15L).toInt() } catch (_: Exception) { 15 }
                }.coerceAtLeast(1)
                val manualPauseMs = maxOf(
                    prevContactRecord?.manualPauseMs ?: 0L,
                    prefs.getLong("flutter.manual_pause_ms_$senderKey", 0L)
                )
                if (manualPauseMs > 0L && (now - manualPauseMs) < pauseMins * 60_000L) {
                    processedKeys[messageKey] = now
                    ServiceLogManager.log("✋ Auto-Pause aktif untuk '$cleanSender' (dibalas manual < $pauseMins menit lalu)")
                    return
                }
            }

            // 3. Debounce per-pengirim: jangan balas lebih dari 1 kali dalam 3 detik untuk pengirim yang sama
            val lastSenderReply = lastReplyPerSender[cleanSender] ?: 0L
            if (now - lastSenderReply < 3000) {
                ServiceLogManager.log("⏳ Debounce aktif untuk '$cleanSender' (${now - lastSenderReply}ms lalu)")
                return
            }

            // 5. Cari Quick Reply Action dengan RemoteInput (actions standar + fallback WearableExtender)
            val quickReplyAction = findQuickReplyAction(notification)
            if (quickReplyAction == null) {
                ServiceLogManager.log("⚠️ Notifikasi dari '$cleanSender' tidak memiliki Action Balas Cepat (RemoteInput)")
                return
            }

            // 6. Hitung teks balasan dengan Tree Menu & Rule Kata Kunci
            lastMatchedRuleDelaySeconds = 0
            lastMatchedRuleTrigger = ""
            val replyText = computeReply(
                sender = cleanSender,
                messageText = cleanMsg,
                prefs = prefs,
                isGroup = isGroup,
                isTestSimulation = false,
                prevContactRecord = prevContactRecord,
                chatJid = chatJid,
                priorThreadActivityMs = if (hasPriorSelfMessageInThread) maxOf(priorSelfMessageMs, now - 1000L) else 0L
            )
            if (replyText.isNullOrBlank() || replyText == IGNORE_RULE_SENTINEL) {
                ServiceLogManager.log("ℹ️ Tidak ada balasan dikirim untuk '$cleanMsg' dari '$cleanSender'")
                return
            }

            // 7. Split Multi-Balasan (1 perintah -> 1, 2, 3, ... chat berurutan) & Tambahkan Header/Footer
            val enableHeader = prefs.getBoolean("flutter.enable_reply_header", false)
            val headerText = prefs.getString("flutter.reply_header_text", "*[Balasan Otomatis]*\n") ?: "*[Balasan Otomatis]*\n"
            val enableFooter = prefs.getBoolean("flutter.enable_reply_footer", false)
            val footerText = prefs.getString("flutter.reply_footer_text", "\n_Terkirim via MaoneAuto_") ?: "\n_Terkirim via MaoneAuto_"

            val rawReplies = replyText.split(MULTI_REPLY_SEP).map { it.trim() }.filter { it.isNotEmpty() }
            if (rawReplies.isEmpty()) return

            val messagesToSend = rawReplies.mapIndexed { idx, part ->
                var msg = part
                if (idx == 0 && enableHeader && headerText.isNotBlank()) {
                    msg = headerText.trimEnd() + "\n" + msg
                }
                if (idx == rawReplies.lastIndex && enableFooter && footerText.isNotBlank()) {
                    msg = msg + "\n" + footerText.trimStart()
                }
                msg
            }

            // 8. Cek Mode Timer / Delay / Once
            val replyTimeMode = prefs.getString("flutter.reply_time_mode", "instantly") ?: "instantly"
            val replyDelaySeconds = try {
                prefs.getInt("flutter.reply_delay_seconds", 0)
            } catch (_: Exception) {
                try {
                    prefs.getLong("flutter.reply_delay_seconds", 0L).toInt()
                } catch (_: Exception) {
                    0
                }
            }

            if (replyTimeMode == "once") {
                val onceKey = "flutter.has_replied_${canonicalSenderKey(cleanSender)}"
                val alreadyReplied = prefs.getBoolean(onceKey, false) ||
                    prefs.getBoolean("flutter.has_replied_$cleanSender", false)
                if (alreadyReplied) {
                    ServiceLogManager.log("1️⃣ Abaikan '$cleanSender': mode Balas Sekali (sudah pernah dibalas)")
                    return
                }
                prefs.edit().putBoolean(onceKey, true).apply()
            }

            // 9. Catat waktu sebelum kirim agar event susulan langsung di-drop
            lastReplyPerSender[cleanSender] = now
            processedKeys[messageKey] = now

            ServiceLogManager.log("🚀 Membalas '$cleanSender' (${messagesToSend.size} chat): '${messagesToSend.first()}'")
            db?.insertReplyLog(
                sender = cleanSender,
                incomingMsg = cleanMsg,
                replyMsg = messagesToSend.joinToString("\n---\n"),
                ruleTrigger = lastMatchedRuleTrigger.ifBlank { "Aturan" },
                appPkg = packageName,
                timestampMs = now
            )

            val effectiveDelaySec = if (lastMatchedRuleDelaySeconds > 0) {
                lastMatchedRuleDelaySeconds
            } else if (replyTimeMode == "delay" && replyDelaySeconds > 0) {
                replyDelaySeconds
            } else {
                0
            }
            val baseDelayMs = (effectiveDelaySec * 1000).toLong()
            val handler = android.os.Handler(android.os.Looper.getMainLooper())
            for (i in messagesToSend.indices) {
                val msgPart = messagesToSend[i]
                val delayMs = baseDelayMs + (i * 650L)
                if (delayMs == 0L) {
                    sendReply(this, quickReplyAction, msgPart)
                } else {
                    handler.postDelayed({
                        sendReply(this, quickReplyAction, msgPart)
                    }, delayMs)
                }
            }
        } catch (t: Throwable) {
            ServiceLogManager.log("❌ Unhandled error: ${t.message}")
            Log.e(TAG, "Unhandled error in onNotificationPosted: ${t.message}", t)
        }
    }

    private fun findQuickReplyAction(notification: Notification): ActionInfo? {
        var remoteInputs: Array<RemoteInput>? = null
        var pendingIntent: PendingIntent? = null

        // 1. Scan actions standar persis WhatsAuto resmi
        val actions = notification.actions
        if (actions != null) {
            for (action in actions) {
                if (action != null && action.remoteInputs != null && action.remoteInputs.isNotEmpty()) {
                    remoteInputs = action.remoteInputs
                    pendingIntent = action.actionIntent
                    break
                }
            }
        }
        // 2. Scan fallback WearableExtender persis WhatsAuto resmi
        if (pendingIntent == null || remoteInputs == null) {
            try {
                val wearableActions = Notification.WearableExtender(notification).actions
                if (wearableActions != null) {
                    for (action in wearableActions) {
                        if (action != null && action.remoteInputs != null && action.remoteInputs.isNotEmpty()) {
                            remoteInputs = action.remoteInputs
                            pendingIntent = action.actionIntent
                            break
                        }
                    }
                }
            } catch (_: Exception) {}
        }

        // 3. Fallback scan via AndroidX NotificationCompat
        if (pendingIntent == null || remoteInputs == null) {
            try {
                val count = androidx.core.app.NotificationCompat.getActionCount(notification)
                for (i in 0 until count) {
                    val compatAction = androidx.core.app.NotificationCompat.getAction(notification, i)
                    val ris = compatAction?.remoteInputs
                    val intent = compatAction?.actionIntent
                    if (compatAction != null && intent != null && ris != null && ris.isNotEmpty()) {
                        val platformInputs = ris.map { ci ->
                            RemoteInput.Builder(ci.resultKey)
                                .setLabel(ci.label)
                                .setChoices(ci.choices)
                                .setAllowFreeFormInput(ci.allowFreeFormInput)
                                .addExtras(ci.extras)
                                .build()
                        }.toTypedArray()
                        return ActionInfo(intent, platformInputs)
                    }
                }
            } catch (_: Exception) {}
        }

        if (pendingIntent != null && remoteInputs != null && remoteInputs.isNotEmpty()) {
            return ActionInfo(pendingIntent, remoteInputs)
        }
        return null
    }

    private fun sendReply(context: Context, actionInfo: ActionInfo, replyMessage: String) {
        try {
            val intent = Intent().apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val bundle = Bundle()
            for (ri in actionInfo.remoteInputs) {
                if (ri != null && ri.resultKey != null) {
                    bundle.putCharSequence(ri.resultKey, replyMessage)
                }
            }
            RemoteInput.addResultsToIntent(actionInfo.remoteInputs, intent, bundle)
            actionInfo.pendingIntent.send(context, 0, intent)
            val replyNorm = replyMessage.trim().lowercase()
            recentSentReplies[replyNorm] = System.currentTimeMillis()
            if (recentSentReplies.size > 100) {
                val cutoff = System.currentTimeMillis() - 60000
                recentSentReplies.entries.removeIf { it.value < cutoff }
            }
            ServiceLogManager.log("✅ RemoteInput TERKIRIM SUKSES ke WhatsApp!")
            Log.i(TAG, "Auto-reply sent successfully via RemoteInput: $replyMessage")
        } catch (e: Throwable) {
            ServiceLogManager.log("❌ Gagal eksekusi sendReply: ${e.message}")
            Log.e(TAG, "Failed to send auto-reply: ${e.message}", e)
        }
    }

    private fun formatTags(
        template: String,
        sender: String,
        incomingMessage: String = "",
        calendar: Calendar = Calendar.getInstance()
    ): String {
        try {
            // 1. Ekstraksi nama pengirim (deteksi format grup & tilde WhatsApp)
            var cleanSender = sender.trim()
            if (cleanSender.startsWith("~")) {
                cleanSender = cleanSender.removePrefix("~").trim()
            }
            if (cleanSender.contains("@") && cleanSender.indexOf('@') > 1) {
                cleanSender = cleanSender.substring(0, cleanSender.indexOf('@') - 1).trim()
            } else if (cleanSender.contains(":") && !cleanSender.startsWith("+")) {
                cleanSender = cleanSender.substring(cleanSender.lastIndexOf(':') + 1).trim()
            }

            // Pakai nama kontak / nama profil WA / nomor HP apa adanya (fallback "Kak" hanya jika benar-benar kosong)
            val displayName = if (cleanSender.isEmpty()) "Kak" else cleanSender

            val senderParts = displayName.split(Regex("\\s+")).filter { it.isNotEmpty() }
            val firstName = senderParts.firstOrNull() ?: displayName
            val lastName = if (senderParts.size > 1) senderParts.drop(1).joinToString(" ") else ""

            // 2. Format jam & tanggal Indonesia hari ini (Persis WhatsAuto dd-MM-yyyy / format lokal)
            val timeFormat = SimpleDateFormat("HH:mm", Locale.getDefault())
            val currentJam = timeFormat.format(calendar.time)

            val dayNames = arrayOf("Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu")
            val monthNames = arrayOf(
                "Januari", "Februari", "Maret", "April", "Mei", "Juni",
                "Juli", "Agustus", "September", "Oktober", "November", "Desember"
            )
            val currentHari = dayNames[calendar.get(Calendar.DAY_OF_WEEK) - 1]
            val currentTanggal = "${calendar.get(Calendar.DAY_OF_MONTH)} ${monthNames[calendar.get(Calendar.MONTH)]} ${calendar.get(Calendar.YEAR)}"

            val tagMap = mapOf(
                "nama" to displayName,
                "name" to displayName,
                "nama_depan" to firstName,
                "nama depan" to firstName,
                "first_name" to firstName,
                "first name" to firstName,
                "nama_belakang" to lastName,
                "nama belakang" to lastName,
                "last_name" to lastName,
                "last name" to lastName,
                "jam" to currentJam,
                "time" to currentJam,
                "tanggal" to currentTanggal,
                "date" to currentTanggal,
                "hari" to currentHari,
                "day" to currentHari,
                "pesan" to incomingMessage,
                "message" to incomingMessage
            )

            var rep = template
            for ((tag, value) in tagMap) {
                rep = rep.replace("{{$tag}}", value, ignoreCase = true)
                rep = rep.replace("{$tag}", value, ignoreCase = true)
                rep = rep.replace("%$tag%", value, ignoreCase = true)
            }
            return rep
        } catch (_: Throwable) {
            return template
        }
    }

    private fun colLetterToIndex(col: String): Int {
        val clean = col.trim().uppercase().replace(Regex("[^A-Z]"), "")
        if (clean.isEmpty()) return 0
        var idx = 0
        for (ch in clean) {
            idx = idx * 26 + (ch - 'A' + 1)
        }
        return (idx - 1).coerceAtLeast(0)
    }

    private fun parseCsvRows(csvText: String): List<List<String>> {
        val rows = mutableListOf<List<String>>()
        val currentRow = mutableListOf<String>()
        val cell = StringBuilder()
        var inQuotes = false
        var i = 0
        while (i < csvText.length) {
            val c = csvText[i]
            when {
                inQuotes -> {
                    if (c == '"') {
                        if (i + 1 < csvText.length && csvText[i + 1] == '"') {
                            cell.append('"')
                            i++
                        } else {
                            inQuotes = false
                        }
                    } else {
                        cell.append(c)
                    }
                }
                c == '"' -> inQuotes = true
                c == ',' -> {
                    currentRow.add(cell.toString())
                    cell.setLength(0)
                }
                c == '\n' || c == '\r' -> {
                    if (c == '\r' && i + 1 < csvText.length && csvText[i + 1] == '\n') i++
                    currentRow.add(cell.toString())
                    cell.setLength(0)
                    if (currentRow.any { it.isNotEmpty() }) {
                        rows.add(currentRow.toList())
                    }
                    currentRow.clear()
                }
                else -> cell.append(c)
            }
            i++
        }
        if (cell.isNotEmpty() || currentRow.isNotEmpty()) {
            currentRow.add(cell.toString())
            if (currentRow.any { it.isNotEmpty() }) {
                rows.add(currentRow.toList())
            }
        }
        return rows
    }

    private fun queryGoogleSheetForRule(
        rule: JSONObject,
        sender: String,
        incomingMsg: String,
        prefs: android.content.SharedPreferences
    ): String? {
        val rawId = rule.optString("sheetId", "").trim()
        if (rawId.isEmpty()) return null
        val sheetId = Regex("/spreadsheets/d/([a-zA-Z0-9-_]+)").find(rawId)?.groupValues?.getOrNull(1) ?: rawId
        val sheetName = rule.optString("sheetName", "").trim()
        val matchColIdx = colLetterToIndex(rule.optString("sheetMatchCol", "A"))
        val replyColIdx = colLetterToIndex(rule.optString("sheetReplyCol", "B"))
        val searchRaw = rule.optString("sheetSearchValue", "%message%").ifBlank { "%message%" }
        val searchVal = formatTags(searchRaw, sender, incomingMsg).trim().lowercase()
        val matchType = rule.optString("sheetMatchType", "exact").lowercase()
        val reverseMatch = rule.optBoolean("sheetReverseMatch", false)
        val template = rule.optString("sheetTemplate", "%sheet_result%").ifBlank { "%sheet_result%" }
        val fallback = rule.optString("sheetFallbackReply", "").trim()

        var rows: List<List<String>>? = null
        val accessToken = prefs.getString("flutter.google_access_token", "")?.trim() ?: ""

        // 1. Coba Google Sheets API v4 (jika sudah login Google — mendukung sheet privat)
        if (accessToken.isNotEmpty()) {
            try {
                val range = if (sheetName.isNotEmpty()) "${java.net.URLEncoder.encode(sheetName, "UTF-8")}!A:Z" else "A:Z"
                val url = java.net.URL("https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$range")
                val conn = url.openConnection() as java.net.HttpURLConnection
                conn.requestMethod = "GET"
                conn.connectTimeout = 8000
                conn.readTimeout = 8000
                conn.setRequestProperty("Authorization", "Bearer $accessToken")
                if (conn.responseCode in 200..299) {
                    val body = conn.inputStream.bufferedReader().use { it.readText() }
                    val vals = JSONObject(body).optJSONArray("values")
                    if (vals != null) {
                        val parsed = mutableListOf<List<String>>()
                        for (r in 0 until vals.length()) {
                            val rowArr = vals.optJSONArray(r) ?: continue
                            val rowList = mutableListOf<String>()
                            for (c in 0 until rowArr.length()) {
                                rowList.add(rowArr.optString(c, ""))
                            }
                            parsed.add(rowList)
                        }
                        rows = parsed
                    }
                } else {
                    val errBody = conn.errorStream?.bufferedReader()?.use { it.readText() } ?: ""
                    if (conn.responseCode == 401) {
                        ServiceLogManager.log("⚠️ Token Google expired (401) — fallback ke CSV publik; buka MaoneAuto untuk refresh login")
                    } else {
                        Log.w(TAG, "Sheets API v4 HTTP ${conn.responseCode}: $errBody")
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Sheets API v4 fallback to public CSV: ${e.message}")
            }
        }

        // 2. Fallback otomatis ke GViz public CSV (jalan 24 jam tanpa token expired)
        if (rows == null) {
            try {
                val sheetParam = if (sheetName.isNotEmpty()) "&sheet=${java.net.URLEncoder.encode(sheetName, "UTF-8")}" else ""
                val url = java.net.URL("https://docs.google.com/spreadsheets/d/$sheetId/gviz/tq?tqx=out:csv$sheetParam")
                val conn = url.openConnection() as java.net.HttpURLConnection
                conn.requestMethod = "GET"
                conn.connectTimeout = 8000
                conn.readTimeout = 8000
                conn.setRequestProperty("User-Agent", "MaoneAuto-Android-Bot")
                if (conn.responseCode in 200..299) {
                    val csv = conn.inputStream.bufferedReader().use { it.readText() }
                    rows = parseCsvRows(csv)
                }
            } catch (e: Exception) {
                Log.e(TAG, "GViz CSV error: ${e.message}")
            }
        }

        if (rows == null || rows.isEmpty()) {
            return if (fallback.isNotEmpty()) formatTags(fallback, sender, incomingMsg) else null
        }

        fun cellMatches(cellVal: String): Boolean {
            val cLower = cellVal.trim().lowercase()
            if (cLower.isEmpty()) return false
            val target = if (reverseMatch) cLower else searchVal
            val query = if (reverseMatch) searchVal else cLower
            return when (matchType) {
                "pattern" -> {
                    if (query.contains("*")) {
                        val esc = query.split("*").joinToString(".*") { Regex.escape(it) }
                        try {
                            Regex("^$esc$", setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)).matches(target)
                        } catch (_: Exception) {
                            target.contains(query)
                        }
                    } else {
                        target.contains(query) || query.contains(target)
                    }
                }
                "similarity" -> {
                    if (target == query) true
                    else {
                        val maxL = maxOf(target.length, query.length)
                        if (maxL == 0) false
                        else {
                            var prev = IntArray(query.length + 1) { it }
                            var curr = IntArray(query.length + 1)
                            for (i in 1..target.length) {
                                curr[0] = i
                                for (j in 1..query.length) {
                                    val cost = if (target[i - 1] == query[j - 1]) 0 else 1
                                    curr[j] = minOf(curr[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost)
                                }
                                val tmp = prev; prev = curr; curr = tmp
                            }
                            (1.0 - prev[query.length].toDouble() / maxL.toDouble()) >= 0.72
                        }
                    }
                }
                else -> target == query
            }
        }

        for (row in rows) {
            if (matchColIdx >= row.size) continue
            if (cellMatches(row[matchColIdx])) {
                val replyCell = if (replyColIdx < row.size) row[replyColIdx].trim() else ""
                if (replyCell.isNotEmpty()) {
                    val merged = template.replace("%sheet_result%", replyCell, ignoreCase = true)
                    return formatTags(merged, sender, incomingMsg)
                }
            }
        }

        return if (fallback.isNotEmpty()) formatTags(fallback, sender, incomingMsg) else null
    }

    private fun queryWebhook(webhookUrl: String, sender: String, message: String): String? {
        val trimmed = webhookUrl.trim()
        if (trimmed.isEmpty()) {
            ServiceLogManager.log("⚠️ URL Webhook kosong di pengaturan")
            return null
        }

        try {
            val policy = android.os.StrictMode.ThreadPolicy.Builder().permitAll().build()
            android.os.StrictMode.setThreadPolicy(policy)
        } catch (_: Exception) {}

        ServiceLogManager.log("🌐 Menghubungi Webhook: $trimmed (pengirim: $sender, pesan: $message)")

        return try {
            val url = java.net.URL(trimmed)
            var conn = url.openConnection() as java.net.HttpURLConnection
            conn.instanceFollowRedirects = false
            conn.requestMethod = "POST"
            conn.connectTimeout = 8000
            conn.readTimeout = 8000
            conn.doOutput = true
            conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8")
            conn.setRequestProperty("Accept", "application/json, text/plain, */*")
            conn.setRequestProperty("User-Agent", "MaoneAuto-Android-Bot")

            val payload = JSONObject().apply {
                put("sender", sender)
                put("message", message)
                put("app", "WhatsApp")
                put("timestamp", SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.getDefault()).format(java.util.Date()))
            }

            conn.outputStream.use { os ->
                os.write(payload.toString().toByteArray(Charsets.UTF_8))
            }

            var responseCode = conn.responseCode
            ServiceLogManager.log("🌐 Webhook respon kode: $responseCode")

            // Handle HTTP 301, 302, 303, 307, 308 Redirect (Google Apps Script Web App mengembalikan 302 ke Echo URL)
            if (responseCode == java.net.HttpURLConnection.HTTP_MOVED_TEMP ||
                responseCode == java.net.HttpURLConnection.HTTP_MOVED_PERM ||
                responseCode == java.net.HttpURLConnection.HTTP_SEE_OTHER ||
                responseCode == 307 || responseCode == 308) {
                val newLocation = conn.getHeaderField("Location")
                if (!newLocation.isNullOrEmpty()) {
                    ServiceLogManager.log("🔄 Mengikuti Webhook Redirect...")
                    conn.disconnect()
                    val redirectUrl = java.net.URL(newLocation)
                    conn = redirectUrl.openConnection() as java.net.HttpURLConnection
                    conn.requestMethod = "GET"
                    conn.connectTimeout = 8000
                    conn.readTimeout = 8000
                    conn.setRequestProperty("Accept", "application/json, text/plain, */*")
                    conn.setRequestProperty("User-Agent", "MaoneAuto-Android-Bot")
                    responseCode = conn.responseCode
                    ServiceLogManager.log("🌐 Webhook respon kode setelah redirect: $responseCode")
                }
            }

            if (responseCode in 200..299) {
                val responseBody = conn.inputStream.bufferedReader().use { it.readText() }.trim()
                ServiceLogManager.log("🌐 Webhook balasan diterima: $responseBody")
                if (responseBody.isNotEmpty()) {
                    try {
                        val json = JSONObject(responseBody)
                        if (json.has("reply")) {
                            return json.optString("reply").trim()
                        }
                    } catch (_: Exception) {
                        return responseBody
                    }
                }
            } else {
                ServiceLogManager.log("❌ Webhook error: status HTTP $responseCode")
            }
            null
        } catch (e: Exception) {
            ServiceLogManager.log("❌ Webhook Exception: ${e.javaClass.simpleName}: ${e.message}")
            Log.e(TAG, "Error querying webhook: ${e.message}", e)
            null
        }
    }

    private fun queryAi(
        sender: String,
        message: String,
        prefs: android.content.SharedPreferences,
        overrideProvider: String = "",
        overrideApiKey: String = "",
        overrideModel: String = "",
        overridePrompt: String = ""
    ): String? {
        val provider = overrideProvider.ifBlank { prefs.getString("flutter.ai_provider", "9router") ?: "9router" }.lowercase()
        val apiKey = overrideApiKey.ifBlank { prefs.getString("flutter.ai_api_key", "") ?: "" }.trim()
        val customPrompt = overridePrompt.ifBlank { prefs.getString("flutter.ai_custom_prompt", "") ?: "" }.trim()
        val systemPrompt = if (customPrompt.isNotBlank()) formatTags(customPrompt, sender, message) else "Anda adalah asisten WhatsApp cerdas MaoneAuto. Jawab pertanyaan pengguna dengan ramah, informatif, ringkas, dan jelas dalam bahasa Indonesia."

        return try {
            if (provider == "gemini") {
                if (apiKey.isBlank()) return null
                val modelName = overrideModel.ifBlank { "gemini-2.5-flash" }.trim()
                val endpoint = "https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent?key=$apiKey"
                val url = java.net.URL(endpoint)
                val conn = url.openConnection() as java.net.HttpURLConnection
                conn.requestMethod = "POST"
                conn.connectTimeout = 12000
                conn.readTimeout = 12000
                conn.doOutput = true
                conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8")

                val payload = JSONObject().apply {
                    val contents = JSONArray().apply {
                        val obj = JSONObject().apply {
                            val parts = JSONArray().apply {
                                put(JSONObject().put("text", "System: $systemPrompt\nPesan dari $sender: $message"))
                            }
                            put("parts", parts)
                        }
                        put(obj)
                    }
                    put("contents", contents)
                }

                conn.outputStream.use { it.write(payload.toString().toByteArray(Charsets.UTF_8)) }
                if (conn.responseCode in 200..299) {
                    val resp = conn.inputStream.bufferedReader().use { it.readText() }
                    val json = JSONObject(resp)
                    val cand = json.optJSONArray("candidates")?.optJSONObject(0)
                    val parts = cand?.optJSONObject("content")?.optJSONArray("parts")
                    val text = parts?.optJSONObject(0)?.optString("text")?.trim()
                    if (!text.isNullOrBlank()) return text
                } else {
                    val err = conn.errorStream?.bufferedReader()?.use { it.readText() } ?: ""
                    Log.e(TAG, "Gemini API Error ${conn.responseCode}: $err")
                }
            } else {
                val useOpenAiOfficial = (provider == "chatgpt" || provider == "openai") && apiKey.isNotBlank()
                val endpoint = if (useOpenAiOfficial) "https://api.openai.com/v1/chat/completions" else "http://127.0.0.1:20128/v1/chat/completions"
                val modelName = overrideModel.ifBlank { if (useOpenAiOfficial) "gpt-4o-mini" else "ag/gemini-3.6-flash-low" }.trim()
                val url = java.net.URL(endpoint)
                val conn = url.openConnection() as java.net.HttpURLConnection
                conn.requestMethod = "POST"
                conn.connectTimeout = 12000
                conn.readTimeout = 12000
                conn.doOutput = true
                conn.setRequestProperty("Content-Type", "application/json; charset=UTF-8")
                val token = if (apiKey.isNotBlank()) apiKey else "sk-4b367e54ce7fe396-pncx8h-438a2784"
                conn.setRequestProperty("Authorization", "Bearer $token")

                val payload = JSONObject().apply {
                    put("model", modelName)
                    val messages = JSONArray().apply {
                        put(JSONObject().apply {
                            put("role", "system")
                            put("content", systemPrompt)
                        })
                        put(JSONObject().apply {
                            put("role", "user")
                            put("content", message)
                        })
                    }
                    put("messages", messages)
                    put("temperature", 0.7)
                    put("max_tokens", 400)
                }

                conn.outputStream.use { it.write(payload.toString().toByteArray(Charsets.UTF_8)) }
                if (conn.responseCode in 200..299) {
                    val resp = conn.inputStream.bufferedReader().use { it.readText() }
                    val json = JSONObject(resp)
                    val choices = json.optJSONArray("choices")
                    val msg = choices?.optJSONObject(0)?.optJSONObject("message")
                    val content = msg?.optString("content")?.trim()
                    if (!content.isNullOrBlank()) return content
                } else {
                    val err = conn.errorStream?.bufferedReader()?.use { it.readText() } ?: ""
                    Log.e(TAG, "9Router API Error ${conn.responseCode}: $err")
                }
            }
            null
        } catch (e: Exception) {
            Log.e(TAG, "Error querying AI: ${e.message}")
            null
        }
    }

    private fun parseKeywordList(rawKeywords: String): List<String> {
        return rawKeywords.split(Regex("//|,|\\||\\n|;"))
            .map { it.replace(Regex("[\"\'?!.]"), "").trim().lowercase() }
            .filter { it.isNotEmpty() }
    }

    private fun matchesContains(text: String, paddedText: String, kw: String): Boolean {
        if (kw == "*" || kw.isBlank()) return false
        val cleanKw = kw.replace(Regex("[\"\'?!.]"), "").trim().lowercase()
        if (cleanKw.isEmpty()) return false

        // 1. Cek kecocokan kata utuh dengan spasi (padded)
        if (paddedText.contains(" $kw ") || paddedText.contains(" $cleanKw ")) return true

        // 2. Word boundary regex: pastikan dipisahkan oleh spasi, simbol, atau batas awal/akhir kalimat
        // Mencegah kata pendek seperti 'ass' memicu kata 'classic', 'as' memicu 'nasabah', 'hi' memicu 'arsip'
        try {
            val boundaryRegex = Regex("(^|\\s|[^\\w])${Regex.escape(cleanKw)}($|\\s|[^\\w])", RegexOption.IGNORE_CASE)
            if (boundaryRegex.containsMatchIn(text)) return true
        } catch (_: Exception) {}

        // 3. Fallback hanya untuk kata kunci panjang (>= 5 huruf)
        if (cleanKw.length >= 5 && text.contains(cleanKw)) return true

        return false
    }

    private fun computeReply(
        sender: String,
        messageText: String,
        prefs: android.content.SharedPreferences,
        isGroup: Boolean = false,
        isTestSimulation: Boolean = false,
        prevContactRecord: ContactRecord? = null,
        chatJid: String = "",
        priorThreadActivityMs: Long = 0L
    ): String? {
        val cleanMsg = messageText.trim()
        if (cleanMsg.isEmpty()) return null

        val normalizedMsg = cleanMsg.replace(Regex("[?!.\\n]"), "").trim().lowercase()
        val compactMsg = cleanMsg.replace(Regex("[ ?!.\\n]"), "").trim().lowercase()
        val paddedMsg = " $normalizedMsg "

        val isAiReplyEnabled = prefs.getBoolean("flutter.ai_reply_enabled", false)
        val aiReplyPersonal = prefs.getBoolean("flutter.ai_reply_personal", true)
        val aiReplyGroup = prefs.getBoolean("flutter.ai_reply_group", false)
        val canAiReply = isAiReplyEnabled && (if (isGroup) aiReplyGroup else aiReplyPersonal)

        val senderKey = resolveSenderKey(sender, chatJid)
        val sessionPrefKey = "flutter.session_$senderKey"
        val sessionProjectPrefKey = "flutter.session_project_$senderKey"
        val currentParent = prefs.getString(sessionPrefKey, null)
            ?: prefs.getString("flutter.session_$sender", "idle") ?: "idle"
        val currentSessionProject = prefs.getString(sessionProjectPrefKey, null)
            ?: prefs.getString("flutter.session_project_$sender", "default_main") ?: "default_main"

        val nowMs = System.currentTimeMillis()
        val welcomeCooldownDays = try {
            prefs.getInt("flutter.welcome_cooldown_days", 30)
        } catch (_: Exception) {
            try { prefs.getLong("flutter.welcome_cooldown_days", 30L).toInt() } catch (_: Exception) { 30 }
        }.coerceAtLeast(1)
        val welcomeCooldownMs = welcomeCooldownDays.toLong() * 24L * 60L * 60L * 1000L
        val db = if (!isTestSimulation) getDb() else null
        val dbRecord = prevContactRecord ?: db?.getContact(senderKey, chatJid)
        val lastChatKey = "flutter.last_chat_ms_$senderKey"
        val legacyLastChatMs = if (senderKey != sender) prefs.getLong("flutter.last_chat_ms_$sender", 0L) else 0L
        val prevChatMs = maxOf(
            dbRecord?.lastChatMs ?: 0L,
            dbRecord?.lastDefaultReplyMs ?: 0L,
            priorThreadActivityMs,
            prefs.getLong(lastChatKey, 0L),
            legacyLastChatMs
        )
        val wasWelcomed = (dbRecord?.welcomed == true) ||
            prefs.getBoolean("flutter.welcomed_$senderKey", false) ||
            (senderKey != sender && prefs.getBoolean("flutter.welcomed_$sender", false))
        if (!isTestSimulation) {
            prefs.edit().putLong(lastChatKey, nowMs).apply()
            if (prevContactRecord == null) {
                db?.recordChatActivity(senderKey, sender, nowMs, chatJid)
            }
        }

        // Baca cache legacy tree nodes jika ada (opsional)
        val treeJsonStr = prefs.getString("flutter.menu_nodes_cache", null)
        val defaultNodes = mutableListOf<JSONObject>()
        if (!treeJsonStr.isNullOrEmpty()) {
            try {
                val nodesArray = JSONArray(treeJsonStr)
                for (i in 0 until nodesArray.length()) {
                    defaultNodes.add(nodesArray.getJSONObject(i))
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error parsing menu nodes cache: ${e.message}")
            }
        }

        // Baca cache multi-proyek menu
        val projectNodesMap = mutableMapOf<String, MutableList<JSONObject>>()
        val projectsJsonStr = prefs.getString("flutter.menu_projects_cache", null)
        if (!projectsJsonStr.isNullOrEmpty()) {
            try {
                val projArray = JSONArray(projectsJsonStr)
                for (i in 0 until projArray.length()) {
                    val projObj = projArray.getJSONObject(i)
                    val projId = projObj.optString("id", "")
                    if (projId.isNotEmpty()) {
                        val projNodes = mutableListOf<JSONObject>()
                        val nodesArray = projObj.optJSONArray("nodes")
                        if (nodesArray != null) {
                            for (j in 0 until nodesArray.length()) {
                                projNodes.add(nodesArray.getJSONObject(j))
                            }
                        }
                        projectNodesMap[projId] = projNodes
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error parsing menu projects cache: ${e.message}")
            }
        }
        if (defaultNodes.isNotEmpty() && !projectNodesMap.containsKey("default_main")) {
            projectNodesMap["default_main"] = defaultNodes
        }

        // Helper untuk mendapatkan nodes berdasarkan project id
        fun getProjectNodes(projId: String?): List<JSONObject> {
            val targetId = if (projId.isNullOrBlank()) "default_main" else projId
            return projectNodesMap[targetId] ?: projectNodesMap["default_main"] ?: defaultNodes
        }

        try {
            // =========================================================================
            // FASE 1: Mesin Aturan Terpadu (1 Perintah / Bercabang Multi-Level ala AutoResponder)
            // Mendukung Exact, Contains, RegEx, Wildcard (*), serta Sub-Aturan (subRules) rekursif
            // =========================================================================
            val lowerCleanMsg = cleanMsg.lowercase()
            val sessionRulePathKey = "flutter.session_rule_path_$senderKey"
            val sessionRuleTsKey = "flutter.session_rule_ts_$senderKey"
            val rawActiveRulePath = prefs.getString(sessionRulePathKey, "") ?: ""
            val sessionRuleTs = prefs.getLong(sessionRuleTsKey, 0L)
            val branchTimeoutMs = 30L * 60L * 1000L // Auto-reset sesi cabang setelah 30 menit tidak aktif
            val activeRulePath = if (rawActiveRulePath.isNotBlank() && sessionRuleTs > 0L && (nowMs - sessionRuleTs) > branchTimeoutMs) {
                prefs.edit().remove(sessionRulePathKey).remove(sessionRuleTsKey).apply()
                ""
            } else {
                rawActiveRulePath
            }
            val keywordJsonStr = prefs.getString("flutter.keyword_replies_cache", null)

            fun resolveRuleMatchType(rule: JSONObject): String {
                val mt = rule.optString("matchType", "").trim().lowercase()
                if (mt == "contains") return "pattern"
                if (mt.isNotEmpty()) return mt
                val rawKw = rule.optString("incomingKeywords", "").trim()
                if (rawKw == "*") return "all"
                return if (rule.optBoolean("isExactMatch", true)) "exact" else "pattern"
            }

            fun levenshteinSimilarity(a: String, b: String): Double {
                if (a == b) return 1.0
                if (a.isEmpty() || b.isEmpty()) return 0.0
                val m = a.length
                val n = b.length
                var prev = IntArray(n + 1) { it }
                var curr = IntArray(n + 1)
                for (i in 1..m) {
                    curr[0] = i
                    for (j in 1..n) {
                        val cost = if (a[i - 1] == b[j - 1]) 0 else 1
                        curr[j] = minOf(
                            curr[j - 1] + 1,
                            prev[j] + 1,
                            prev[j - 1] + cost
                        )
                    }
                    val tmp = prev
                    prev = curr
                    curr = tmp
                }
                val dist = prev[n]
                return 1.0 - (dist.toDouble() / maxOf(m, n).toDouble())
            }

            fun matchesWildcardPattern(text: String, pattern: String): Boolean {
                val p = pattern.trim().lowercase()
                if (p.isEmpty()) return false
                if (!p.contains("*")) {
                    return text.contains(p) || matchesContains(normalizedMsg, paddedMsg, p)
                }
                val escaped = p.split("*").joinToString(".*") { Regex.escape(it) }
                return try {
                    Regex("^$escaped$", setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)).matches(text)
                } catch (_: Exception) {
                    false
                }
            }

            fun hasActiveSubRules(rule: JSONObject): Boolean {
                val subs = rule.optJSONArray("subRules") ?: return false
                for (j in 0 until subs.length()) {
                    if (subs.optJSONObject(j)?.optBoolean("isEnabled", true) == true) return true
                }
                return false
            }

            fun isRulePhoneStateSatisfied(rule: JSONObject): Boolean {
                if (isTestSimulation) return true
                val states = rule.optJSONArray("phoneStates") ?: return true
                if (states.length() == 0) return true
                return try {
                    for (i in 0 until states.length()) {
                        when (states.optString(i, "").lowercase()) {
                            "locked" -> {
                                val pm = getSystemService(Context.POWER_SERVICE) as? android.os.PowerManager
                                val km = getSystemService(Context.KEYGUARD_SERVICE) as? android.app.KeyguardManager
                                val screenOff = pm != null && !pm.isInteractive
                                val keyguardLocked = km != null && km.isKeyguardLocked
                                if (!screenOff && !keyguardLocked) return false
                            }
                            "charging" -> {
                                val intent = registerReceiver(null, android.content.IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                                val status = intent?.getIntExtra(android.os.BatteryManager.EXTRA_STATUS, -1) ?: -1
                                val isCharging = status == android.os.BatteryManager.BATTERY_STATUS_CHARGING ||
                                    status == android.os.BatteryManager.BATTERY_STATUS_FULL
                                if (!isCharging) return false
                            }
                            "silent" -> {
                                val am = getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager
                                val mode = am?.ringerMode ?: android.media.AudioManager.RINGER_MODE_NORMAL
                                if (mode != android.media.AudioManager.RINGER_MODE_SILENT &&
                                    mode != android.media.AudioManager.RINGER_MODE_VIBRATE) return false
                            }
                            "dnd" -> {
                                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? android.app.NotificationManager
                                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M && nm != null) {
                                    if (nm.currentInterruptionFilter == android.app.NotificationManager.INTERRUPTION_FILTER_ALL) {
                                        return false
                                    }
                                }
                            }
                        }
                    }
                    true
                } catch (_: Exception) {
                    true
                }
            }

            fun isRuleWithinTimeWindow(rule: JSONObject): Boolean {
                if (!isRulePhoneStateSatisfied(rule)) return false
                if (!rule.optBoolean("scheduleEnabled", false)) return true
                return try {
                    val cal = Calendar.getInstance()
                    val dow = cal.get(Calendar.DAY_OF_WEEK)
                    val isoDay = if (dow == Calendar.SUNDAY) 7 else dow - 1
                    val daysArr = rule.optJSONArray("scheduleDays")
                    if (daysArr != null && daysArr.length() > 0) {
                        var dayOk = false
                        for (i in 0 until daysArr.length()) {
                            if (daysArr.optInt(i) == isoDay) {
                                dayOk = true
                                break
                            }
                        }
                        if (!dayOk) return false
                    }
                    if (rule.optBoolean("scheduleAllDay", false)) return true

                    val startStr = rule.optString("scheduleStart", "09:00")
                    val endStr = rule.optString("scheduleEnd", "17:00")
                    val sp = startStr.split(":")
                    val ep = endStr.split(":")
                    if (sp.size != 2 || ep.size != 2) return true
                    val startMin = sp[0].toInt() * 60 + sp[1].toInt()
                    val endMin = ep[0].toInt() * 60 + ep[1].toInt()
                    val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
                    if (startMin <= endMin) nowMin in startMin..endMin else (nowMin >= startMin || nowMin <= endMin)
                } catch (_: Exception) {
                    true
                }
            }

            fun matchRuleWithGroups(rule: JSONObject, targetType: String): Pair<Boolean, List<String>> {
                if (!rule.optBoolean("isEnabled", true)) return Pair(false, emptyList())
                val mt = resolveRuleMatchType(rule)
                if (mt != targetType) return Pair(false, emptyList())
                // Cek kondisi "Hanya jika": Siapa (Penerima + Kontak tertentu + Kontak diabaikan), Kapan, Jeda
                val scope = rule.optString("targetScope", "all").lowercase()
                if (scope == "individual" && isGroup) return Pair(false, emptyList())
                if (scope == "group" && !isGroup) return Pair(false, emptyList())
                val ignoredArr = rule.optJSONArray("ignoredContacts")
                if (ignoredArr != null && ignoredArr.length() > 0 && isSenderInList(sender, ignoredArr.toString(), chatJid)) {
                    return Pair(false, emptyList())
                }
                val specificArr = rule.optJSONArray("specificContacts")
                if (specificArr != null && specificArr.length() > 0 && !isSenderInList(sender, specificArr.toString(), chatJid)) {
                    return Pair(false, emptyList())
                }
                if (!isRuleWithinTimeWindow(rule)) return Pair(false, emptyList())
                val cooldownMins = rule.optInt("cooldownMinutes", 0)
                if (cooldownMins > 0 && !isTestSimulation) {
                    val ruleId = rule.optString("id", "")
                    if (ruleId.isNotEmpty()) {
                        val lastRuleMs = prefs.getLong("flutter.rule_cooldown_${ruleId}_$senderKey", 0L)
                        if (lastRuleMs > 0L && (nowMs - lastRuleMs) < cooldownMins.toLong() * 60_000L) {
                            return Pair(false, emptyList())
                        }
                    }
                }
                val rawKeywords = rule.optString("incomingKeywords", "").trim()
                if (rawKeywords.isEmpty()) return Pair(false, emptyList())
                return when (mt) {
                    "all" -> Pair(true, emptyList())
                    "regex" -> try {
                        val match = Regex(rawKeywords, RegexOption.IGNORE_CASE).find(cleanMsg)
                        if (match != null) {
                            Pair(true, match.groupValues)
                        } else {
                            Pair(false, emptyList())
                        }
                    } catch (_: Exception) {
                        Pair(false, emptyList())
                    }
                    "exact" -> {
                        val keywordsList = parseKeywordList(rawKeywords)
                        val ok = keywordsList.any { kw ->
                            val cleanKw = kw.replace(Regex("[ ?!.\\n]"), "")
                            kw != "*" && (
                                kw == lowerCleanMsg ||
                                kw == normalizedMsg ||
                                (cleanKw.isNotEmpty() && cleanKw == compactMsg)
                            )
                        }
                        Pair(ok, emptyList())
                    }
                    "similarity" -> {
                        val keywordsList = parseKeywordList(rawKeywords)
                        val ok = keywordsList.any { kw ->
                            if (kw == "*" || kw.isEmpty()) return@any false
                            val simRaw = levenshteinSimilarity(lowerCleanMsg, kw)
                            val simNorm = levenshteinSimilarity(normalizedMsg, kw.replace(Regex("[?!.\\n]"), "").trim())
                            maxOf(simRaw, simNorm) >= 0.72
                        }
                        Pair(ok, emptyList())
                    }
                    else -> { // "pattern" (dan "contains" legacy)
                        val keywordsList = parseKeywordList(rawKeywords)
                        val ok = keywordsList.any { kw ->
                            kw != "*" && matchesWildcardPattern(lowerCleanMsg, kw)
                        }
                        Pair(ok, emptyList())
                    }
                }
            }

            fun applyRegexGroups(template: String, groups: List<String>): String {
                if (groups.size <= 1) return template
                var out = template
                for (g in groups.size - 1 downTo 1) {
                    out = out.replace("$$g", groups[g])
                }
                return out
            }

            fun findSubRulesByPath(rootArray: JSONArray, path: String): JSONArray? {
                if (path.isBlank()) return null
                val parts = path.split("/").filter { it.isNotBlank() }
                var currentArr: JSONArray? = rootArray
                var foundRule: JSONObject? = null
                for (part in parts) {
                    val arr = currentArr ?: return null
                    var matched: JSONObject? = null
                    for (i in 0 until arr.length()) {
                        val candidate = arr.optJSONObject(i)
                        if (candidate != null && candidate.optString("id", "") == part) {
                            matched = candidate
                            break
                        }
                    }
                    if (matched == null) return null
                    foundRule = matched
                    currentArr = matched.optJSONArray("subRules")
                }
                return foundRule?.optJSONArray("subRules")
            }

            fun executeMatchedRule(rule: JSONObject, newRulePath: String, regexGroups: List<String> = emptyList()): String? {
                val hasSub = hasActiveSubRules(rule)
                val ruleId = rule.optString("id", "")
                val cooldownMins = rule.optInt("cooldownMinutes", 0)
                val ruleDelaySec = rule.optInt("delaySeconds", 0)
                if (ruleDelaySec > 0) {
                    lastMatchedRuleDelaySeconds = ruleDelaySec
                }
                lastMatchedRuleTrigger = rule.optString("incomingKeywords", "").trim().ifEmpty { "*" }

                fun updateRuleSession() {
                    val ed = prefs.edit()
                        .putString(sessionPrefKey, "idle")
                        .remove(sessionProjectPrefKey)
                    val jumpPath = rule.optString("jumpToRulePath", "").trim()
                    if (jumpPath.isNotEmpty()) {
                        ed.putString(sessionRulePathKey, jumpPath)
                        ed.putLong(sessionRuleTsKey, nowMs)
                    } else if (hasSub) {
                        ed.putString(sessionRulePathKey, newRulePath)
                        ed.putLong(sessionRuleTsKey, nowMs)
                    } else {
                        ed.remove(sessionRulePathKey)
                        ed.remove(sessionRuleTsKey)
                    }
                    if (cooldownMins > 0 && ruleId.isNotEmpty() && !isTestSimulation) {
                        ed.putLong("flutter.rule_cooldown_${ruleId}_$senderKey", nowMs)
                    }
                    ed.apply()
                }

                val replySource = rule.optString("replySource", "").lowercase().ifEmpty {
                    when {
                        rule.optBoolean("useWebhook", false) -> "webhook"
                        rule.optBoolean("useGoogleSheets", false) -> "sheets"
                        rule.optBoolean("useAiReply", false) -> "gemini"
                        else -> "text"
                    }
                }

                if (replySource == "ignore") {
                    updateRuleSession()
                    ServiceLogManager.log("🚫 Aturan 'Jangan balas' cocok untuk '$cleanMsg' -> hentikan evaluasi")
                    return IGNORE_RULE_SENTINEL
                }

                val rep = formatTags(applyRegexGroups(rule.optString("replyMessage", ""), regexGroups), sender, cleanMsg)
                if (rule.optBoolean("useMenuReply", false) && !hasSub) {
                    val targetProjId = rule.optString("targetMenuProjectId", "default_main").ifEmpty { "default_main" }
                    val targetNodes = getProjectNodes(targetProjId)
                    if (targetNodes.isNotEmpty()) {
                        prefs.edit()
                            .putString(sessionPrefKey, "parent")
                            .putString(sessionProjectPrefKey, targetProjId)
                            .remove(sessionRulePathKey)
                            .apply()
                        val menuText = renderMenu(targetNodes, "parent")
                        return if (rep.isBlank() || rep.equals("Menu Balas", ignoreCase = true)) menuText else "$rep\n\n$menuText"
                    }
                }
                if (replySource == "sheets") {
                    val sheetReply = queryGoogleSheetForRule(rule, sender, cleanMsg, prefs)
                    if (!sheetReply.isNullOrBlank()) {
                        updateRuleSession()
                        return sheetReply
                    }
                    // Fallback ke cache spreadsheet global jika sheetId aturan kosong
                    val sheetStr = prefs.getString("flutter.spreadsheet_items_cache", null)
                    if (!sheetStr.isNullOrEmpty()) {
                        try {
                            val sheetArr = JSONArray(sheetStr)
                            for (si in 0 until sheetArr.length()) {
                                val item = sheetArr.getJSONObject(si)
                                val kwList = parseKeywordList(item.optString("keyword", ""))
                                if (kwList.any { it == lowerCleanMsg || it == normalizedMsg || lowerCleanMsg.contains(it) }) {
                                    val sRep = formatTags(item.optString("reply", ""), sender, cleanMsg)
                                    if (sRep.isNotBlank()) {
                                        updateRuleSession()
                                        return sRep
                                    }
                                }
                            }
                        } catch (_: Exception) {}
                    }
                    return null
                }
                if (replySource == "webhook") {
                    val ruleUrl = rule.optString("webhookUrl", "").trim()
                    val webhookUrl = ruleUrl.ifEmpty {
                        prefs.getString("flutter.server_webhook_url", "")?.ifEmpty {
                            prefs.getString("server_webhook_url", "") ?: ""
                        } ?: ""
                    }
                    val hookRep = queryWebhook(webhookUrl, sender, cleanMsg)
                    if (!hookRep.isNullOrBlank()) {
                        updateRuleSession()
                        return formatTags(hookRep, sender, cleanMsg)
                    }
                    return null
                }
                if (replySource == "chatgpt" || replySource == "gemini") {
                    val aiRep = queryAi(
                        sender = sender,
                        message = cleanMsg,
                        prefs = prefs,
                        overrideProvider = replySource,
                        overrideApiKey = rule.optString("aiApiKey", ""),
                        overrideModel = rule.optString("aiModel", ""),
                        overridePrompt = rule.optString("aiPrompt", "")
                    )
                    if (!aiRep.isNullOrBlank()) {
                        updateRuleSession()
                        return formatTags(aiRep, sender, cleanMsg)
                    }
                    return null
                }
                updateRuleSession()
                val allParts = mutableListOf<String>()
                if (rep.isNotBlank()) allParts.add(rep)
                val extrasArr = rule.optJSONArray("extraReplies")
                if (extrasArr != null) {
                    for (k in 0 until extrasArr.length()) {
                        val extraRaw = extrasArr.optString(k, "").trim()
                        if (extraRaw.isNotEmpty()) {
                            allParts.add(formatTags(applyRegexGroups(extraRaw, regexGroups), sender, cleanMsg))
                        }
                    }
                }
                if (allParts.isEmpty()) return null
                val multiMode = rule.optString("multiReplyMode", "all").lowercase()
                if (multiMode == "random" && allParts.size > 1) {
                    return allParts.random()
                }
                return allParts.joinToString(MULTI_REPLY_SEP)
            }

            fun evaluateRuleArray(arr: JSONArray, parentPath: String, includeWildcard: Boolean): String? {
                val order = if (includeWildcard) {
                    listOf("exact", "similarity", "pattern", "regex", "all")
                } else {
                    listOf("exact", "similarity", "pattern", "regex")
                }
                for (mt in order) {
                    for (i in 0 until arr.length()) {
                        val rule = arr.optJSONObject(i) ?: continue
                        val (matched, groups) = matchRuleWithGroups(rule, mt)
                        if (matched) {
                            val ruleId = rule.optString("id", "r_$i")
                            val nextPath = if (parentPath.isBlank()) ruleId else "$parentPath/$ruleId"
                            val res = executeMatchedRule(rule, nextPath, groups)
                            if (!res.isNullOrBlank()) return res
                        }
                    }
                }
                return null
            }

            val parsedRootRules: JSONArray? = if (!keywordJsonStr.isNullOrEmpty()) {
                try { JSONArray(keywordJsonStr) } catch (_: Exception) { null }
            } else {
                null
            }

            if (parsedRootRules != null && parsedRootRules.length() > 0) {
                try {
                    // 1A. Cek Aturan Lanjutan (Sub-Rules) jika pengirim sedang berada dalam sesi cabang
                    if (activeRulePath.isNotBlank()) {
                        val activeSubs = findSubRulesByPath(parsedRootRules, activeRulePath)
                        if (activeSubs != null && activeSubs.length() > 0) {
                            val subReply = evaluateRuleArray(activeSubs, activeRulePath, includeWildcard = true)
                            if (!subReply.isNullOrBlank()) {
                                return subReply
                            }
                        }
                    }

                    // 1B. Cek Aturan Utama (Exact -> Contains -> RegEx)
                    val rootReply = evaluateRuleArray(parsedRootRules, "", includeWildcard = false)
                    if (!rootReply.isNullOrBlank()) {
                        return rootReply
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error checking rules: ${e.message}")
                }
            }

            // =========================================================================
            // FASE 2: Sesi Menu Aktif (Hanya jika TIDAK ADA kata kunci yang cocok)
            // =========================================================================
            val sessionNodes = getProjectNodes(currentSessionProject)
            if (currentParent != "idle" && sessionNodes.isNotEmpty()) {
                // 1. Perintah Keluar / Batal
                // 1. Perintah Keluar / Batal (x / batal / keluar / exit)
                if (normalizedMsg == "x" || normalizedMsg == "batal" || normalizedMsg == "keluar" || normalizedMsg == "exit") {
                    prefs.edit()
                        .putString(sessionPrefKey, "idle")
                        .remove(sessionProjectPrefKey)
                        .apply()
                    return "Anda telah keluar dari menu interaktif."
                }

                // 2. Tombol 00 (Kembali ke Menu Utama)
                if (normalizedMsg == "00") {
                    if (currentParent != "parent") {
                        prefs.edit().putString(sessionPrefKey, "parent").apply()
                        return renderMenu(sessionNodes, "parent")
                    } else {
                        prefs.edit()
                            .putString(sessionPrefKey, "idle")
                            .remove(sessionProjectPrefKey)
                            .apply()
                        return "Anda telah keluar dari menu interaktif."
                    }
                }

                // 3. Tombol 0 (Kembali ke Menu Sebelumnya jika di sub-menu, atau Tutup jika di Menu Utama)
                if (normalizedMsg == "0") {
                    if (currentParent != "parent") {
                        val currentNode = sessionNodes.firstOrNull { it.optString("id") == currentParent }
                        val grandParent = currentNode?.optString("parentId")?.ifEmpty { "parent" } ?: "parent"
                        prefs.edit().putString(sessionPrefKey, grandParent).apply()
                        return renderMenu(sessionNodes, grandParent)
                    } else {
                        prefs.edit()
                            .putString(sessionPrefKey, "idle")
                            .remove(sessionProjectPrefKey)
                            .apply()
                        return "Anda telah keluar dari menu interaktif."
                    }
                }

                // Cek teks 'kembali' atau 'back'
                if (normalizedMsg == "kembali" || normalizedMsg == "back") {
                    if (currentParent != "parent") {
                        val currentNode = sessionNodes.firstOrNull { it.optString("id") == currentParent }
                        val grandParent = currentNode?.optString("parentId")?.ifEmpty { "parent" } ?: "parent"
                        prefs.edit().putString(sessionPrefKey, grandParent).apply()
                        return renderMenu(sessionNodes, grandParent)
                    } else {
                        prefs.edit()
                            .putString(sessionPrefKey, "idle")
                            .remove(sessionProjectPrefKey)
                            .apply()
                        return "Anda telah keluar dari menu interaktif."
                    }
                }

                // 4. Cocokkan pilihan dengan opsi di bawah currentParent
                val options = sessionNodes.filter { it.optString("parentId") == currentParent && it.optInt("type") == 2 }
                val numChoice = normalizedMsg.toIntOrNull()
                var matchedOption: JSONObject? = null
                if (numChoice != null && numChoice in 1..options.size) {
                    matchedOption = options[numChoice - 1]
                } else {
                    matchedOption = options.firstOrNull {
                        val optText = it.optString("text").replace(Regex("[?!.\\n]"), "").trim().lowercase()
                        optText == normalizedMsg || optText.contains(normalizedMsg)
                    }
                }

                if (matchedOption != null) {
                    val matchedId = matchedOption.optString("id")
                    val subPrompt = sessionNodes.firstOrNull { it.optString("parentId") == matchedId && it.optInt("type") == 1 }
                    val subOptions = sessionNodes.filter { it.optString("parentId") == matchedId && it.optInt("type") == 2 }

                    if (subOptions.isNotEmpty()) {
                        prefs.edit().putString(sessionPrefKey, matchedId).apply()
                        return renderMenu(sessionNodes, matchedId)
                    } else if (subPrompt != null) {
                        prefs.edit()
                            .putString(sessionPrefKey, "idle")
                            .remove(sessionProjectPrefKey)
                            .apply()
                        val rendered = formatTags(subPrompt.optString("text").trim(), sender, cleanMsg)
                        return rendered
                    } else {
                        prefs.edit()
                            .putString(sessionPrefKey, "idle")
                            .remove(sessionProjectPrefKey)
                            .apply()
                        val rendered = formatTags(matchedOption.optString("text").trim(), sender, cleanMsg)
                        return rendered
                    }
                }

                return "⚠️ *Pilihan tidak ditemukan.*\nSilakan balas dengan *Nomor* opsi yang tertera:\n\n" + renderMenu(sessionNodes, currentParent)
            }

            // B. Cek Balasan Google Spreadsheet (Katalog Lembar Kerja)
            val isSheetEnabled = prefs.getBoolean("flutter.is_spreadsheet_reply_enabled", false)
            val sheetJsonStr = prefs.getString("flutter.spreadsheet_items_cache", null)
            if (isSheetEnabled && !sheetJsonStr.isNullOrEmpty()) {
                try {
                    val sheetArray = JSONArray(sheetJsonStr)
                    var wildcardReply: String? = null

                    // 1. Exact Match di Sheet
                    for (i in 0 until sheetArray.length()) {
                        val item = sheetArray.getJSONObject(i)
                        val rawKw = item.optString("keyword", "").trim()
                        if (rawKw == "*") {
                            wildcardReply = item.optString("reply", "")
                            continue
                        }
                        if (item.optInt("matchOption", 1) != 0) continue

                        val kwList = parseKeywordList(rawKw)
                        val isMatch = kwList.any { kw ->
                            val cleanKw = kw.replace(Regex("[ ?!.\\n]"), "")
                            kw != "*" && (kw == normalizedMsg || (cleanKw.isNotEmpty() && cleanKw == compactMsg))
                        }
                        if (isMatch) {
                            val rep = formatTags(item.optString("reply", ""), sender, cleanMsg)
                            if (rep.isNotBlank()) return rep
                        }
                    }

                    // 2. Contains Match di Sheet
                    for (i in 0 until sheetArray.length()) {
                        val item = sheetArray.getJSONObject(i)
                        val rawKw = item.optString("keyword", "").trim()
                        if (rawKw == "*") {
                            wildcardReply = item.optString("reply", "")
                            continue
                        }
                        if (item.optInt("matchOption", 1) != 1) continue

                        val kwList = parseKeywordList(rawKw)
                        val isMatch = kwList.any { kw ->
                            matchesContains(normalizedMsg, paddedMsg, kw)
                        }
                        if (isMatch) {
                            val rep = formatTags(item.optString("reply", ""), sender, cleanMsg)
                            if (rep.isNotBlank()) return rep
                        }
                    }

                    // 3. Fallback Wildcard (*) dari Spreadsheet (Balas semua jika tidak ada kata kunci spesifik yang cocok)
                    if (!wildcardReply.isNullOrBlank()) {
                        return formatTags(wildcardReply, sender, cleanMsg)
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error checking spreadsheet replies: ${e.message}")
                }
            }

            // C. Wildcard Catch-All (*) dari Aturan Utama (Membalas SEMUA pesan masuk)
            if (parsedRootRules != null && parsedRootRules.length() > 0) {
                try {
                    for (i in 0 until parsedRootRules.length()) {
                        val rule = parsedRootRules.optJSONObject(i) ?: continue
                        val (matched, groups) = matchRuleWithGroups(rule, "all")
                        if (matched) {
                            val ruleId = rule.optString("id", "r_$i")
                            val res = executeMatchedRule(rule, ruleId, groups)
                            if (!res.isNullOrBlank()) return res
                        }
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error checking wildcard keyword reply: ${e.message}")
                }
            }

            // D. Kata kunci default pemanggil menu ("menu", "katalog", "bantuan")
            val defaultMainNodes = getProjectNodes("default_main")
            if (defaultMainNodes.isNotEmpty() && (normalizedMsg == "menu" ||
                normalizedMsg == "katalog" ||
                normalizedMsg == "pilihan" ||
                normalizedMsg == "bantuan")) {
                prefs.edit()
                    .putString(sessionPrefKey, "parent")
                    .putString(sessionProjectPrefKey, "default_main")
                    .apply()
                return renderMenu(defaultMainNodes, "parent")
            }

            // D. Pesan Sambutan untuk kontak baru pertama kali atau setelah jeda sesuai pengaturan (1/5/12 bulan)
            val isWelcomeEnabled = prefs.getBoolean("flutter.welcome_message_enabled", false)
            val welcomeText = prefs.getString("flutter.welcome_message", "") ?: ""
            if (isWelcomeEnabled && welcomeText.isNotBlank()) {
                val isFirstTime = prevChatMs == 0L && !wasWelcomed
                val isInactiveCooldown = prevChatMs > 0L && (nowMs - prevChatMs) >= welcomeCooldownMs
                if (isFirstTime || isInactiveCooldown) {
                    lastMatchedRuleTrigger = "Pesan Sambutan"
                    if (!isTestSimulation) {
                        prefs.edit().putBoolean("flutter.welcomed_$senderKey", true).apply()
                        db?.markWelcomed(senderKey, sender, nowMs, chatJid)
                    }
                    return formatTags(welcomeText, sender, cleanMsg)
                }
                ServiceLogManager.log("🔕 Pesan sambutan dilewati untuk '$sender' (DB key='$senderKey', aktif dalam $welcomeCooldownDays hari terakhir)")
            }

            // E. Balasan AI untuk pesan biasa di luar menu (jika Master Switch Balasan AI diaktifkan & sesuai cakupan Japri/Grup)
            if (canAiReply) {
                val aiRep = queryAi(sender, cleanMsg, prefs)
                if (!aiRep.isNullOrBlank()) {
                    lastMatchedRuleTrigger = "AI Otomatis"
                    return formatTags(aiRep, sender, cleanMsg)
                }
            }

            // Pesan biasa di luar kata kunci/menu/sambutan/AI tidak dibalas (Balasan Default telah dihapus)
            return null
        } catch (e: Exception) {
            Log.e(TAG, "Error in computeReply: ${e.message}")
            ServiceLogManager.log("⚠️ Error computeReply untuk '$sender': ${e.message}")
            return null
        }
    }

    private fun renderMenu(nodes: List<JSONObject>, parentId: String): String {
        val promptNode = nodes.firstOrNull { it.optString("parentId") == parentId && it.optInt("type") == 1 }
        val options = nodes.filter { it.optString("parentId") == parentId && it.optInt("type") == 2 }

        val sb = StringBuilder()
        if (promptNode != null) {
            sb.append(promptNode.optString("text").trim()).append("\n\n")
        }

        for (i in options.indices) {
            val opt = options[i]
            val rawTitle = opt.optString("text").trim()
            val cleanTitle = rawTitle.replaceFirst(Regex("^\\d+\\.\\s*"), "")
            sb.append("${i + 1}. ").append(cleanTitle).append("\n")
        }

        if (parentId != "parent") {
            sb.append("\n0. ↩️ Menu Sebelumnya\n")
            sb.append("00. 🏠 Kembali ke Menu Utama\n")
            sb.append("X. ❌ Tutup Menu")
        } else {
            sb.append("\n0. ❌ Tutup Menu")
        }

        return sb.toString().trim()
    }

    private fun cleanNotificationSender(rawTitle: String): String {
        return rawTitle
            .replace(Regex("[\u200e\u200f\u202a-\u202e\u2066-\u2069\u00a0]"), " ")
            .replace("WA Business:", "")
            .replace("WhatsApp:", "")
            .replace(Regex("\\s+"), " ")
            .trim()
            .replace(Regex("\\s*\\(\\d+(?:\\s+[^)]+)?\\)(?=\\s*:)"), "")
            .replace(Regex("\\s*\\(\\d+(?:\\s+[^)]+)?\\)$"), "")
            .replace(Regex("\\s*[·•]\\s*\\d+\\s+[^:]+$"), "")
            .trim()
    }

    private fun isWithinActiveSchedule(prefs: android.content.SharedPreferences): Boolean {
        if (!prefs.getBoolean("flutter.active_hours_enabled", false)) return true
        return try {
            val cal = Calendar.getInstance()
            val dow = cal.get(Calendar.DAY_OF_WEEK)
            val isoDay = if (dow == Calendar.SUNDAY) 7 else dow - 1
            val daysJson = prefs.getString("flutter.active_days", "[1,2,3,4,5,6,7]") ?: "[1,2,3,4,5,6,7]"
            val arr = JSONArray(daysJson)
            var dayAllowed = arr.length() == 0
            for (i in 0 until arr.length()) {
                if (arr.optInt(i) == isoDay) {
                    dayAllowed = true
                    break
                }
            }
            if (!dayAllowed) return false

            val startStr = prefs.getString("flutter.active_start_time", "17:00") ?: "17:00"
            val endStr = prefs.getString("flutter.active_end_time", "08:00") ?: "08:00"
            val startParts = startStr.split(":")
            val endParts = endStr.split(":")
            if (startParts.size != 2 || endParts.size != 2) return true

            val startMin = startParts[0].toInt() * 60 + startParts[1].toInt()
            val endMin = endParts[0].toInt() * 60 + endParts[1].toInt()
            val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)

            if (startMin <= endMin) {
                nowMin in startMin..endMin
            } else {
                // Jadwal lintas tengah malam (misal 17:00 - 08:00)
                nowMin >= startMin || nowMin <= endMin
            }
        } catch (_: Exception) {
            true
        }
    }

    private fun extractChatJid(sbn: StatusBarNotification, notification: Notification): String {
        val shortcutId = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
            notification.shortcutId?.trim() ?: ""
        } else {
            ""
        }
        if (shortcutId.length >= 6 && !shortcutId.equals("summary", ignoreCase = true)) {
            return shortcutId
        }
        val tag = sbn.tag?.trim() ?: ""
        if (tag.length >= 6 && !tag.equals("summary", ignoreCase = true) && !tag.matches(Regex("^\\d{1,5}$"))) {
            return tag
        }
        return ""
    }

    private fun resolveSenderKey(rawSender: String, chatJid: String): String {
        if (chatJid.isNotBlank()) {
            val jidPhoneMatch = Regex("^(\\d{7,15})@s\\.whatsapp\\.net$", RegexOption.IGNORE_CASE).find(chatJid)
            if (jidPhoneMatch != null) {
                val digits = normalizePhoneDigits(jidPhoneMatch.groupValues[1])
                if (digits.length >= 7) return "phone_$digits"
            }
        }
        return canonicalSenderKey(rawSender)
    }

    private fun canonicalSenderKey(raw: String): String {
        val cleaned = raw
            .replace(Regex("[\u200e\u200f\u202a-\u202e\u2066-\u2069\u00a0]"), " ")
            .replace(Regex("[\u2010-\u2015]"), "-")
            .replace(Regex("\\s+"), " ")
            .trim()
            .removePrefix("~")
            .trim()
            .replace(Regex("\\s*\\(\\d+(?:\\s+[^)]+)?\\)(?=\\s*:)"), "")
            .replace(Regex("\\s*\\(\\d+(?:\\s+[^)]+)?\\)$"), "")
            .replace(Regex("\\s*[·•]\\s*\\d+\\s+[^:]+$"), "")
            .trim()
        if (cleaned.matches(Regex("^[+0-9\\s\\-()]+$"))) {
            val digits = normalizePhoneDigits(cleaned)
            if (digits.length >= 7) return "phone_$digits"
        }
        // Tangani format nomor + nama profil, misal "+62 812-3456-7890 (~Budi)"
        val leadingPhone = Regex("^([+0-9][0-9\\s\\-]{7,20})\\s*\\([^)]+\\)$").find(cleaned)
        if (leadingPhone != null) {
            val digits = normalizePhoneDigits(leadingPhone.groupValues[1])
            if (digits.length >= 7) return "phone_$digits"
        }
        return cleaned.lowercase()
    }

    private fun normalizePhoneDigits(raw: String): String {
        val digits = raw.replace(Regex("[^0-9]"), "")
        if (digits.startsWith("0") && digits.length >= 9) {
            return "62" + digits.substring(1)
        }
        return digits
    }

    private fun isSenderInList(sender: String, listJson: String, chatJid: String = ""): Boolean {
        if (listJson.isBlank() || listJson == "[]") return false
        return try {
            val arr = JSONArray(listJson)
            val senderLower = sender.trim().lowercase()
            val senderDigits = normalizePhoneDigits(sender)
            val jidDigits = Regex("^(\\d{7,15})@s\\.whatsapp\\.net$", RegexOption.IGNORE_CASE)
                .find(chatJid)?.groupValues?.getOrNull(1)?.let { normalizePhoneDigits(it) } ?: ""
            for (i in 0 until arr.length()) {
                val entry = arr.optString(i, "").trim()
                if (entry.isEmpty()) continue

                // dukung format "Nama (+62812...)" maupun "Nama" atau "0812..."
                val namePart = entry.replace(Regex("\\s*\\([^)]*\\)\\s*$"), "").trim().lowercase()
                val phonePart = Regex("\\(([^)]+)\\)").find(entry)?.groupValues?.getOrNull(1) ?: entry

                if (namePart.isNotEmpty() && (senderLower == namePart || (namePart.length >= 3 && senderLower.contains(namePart)))) {
                    return true
                }
                val entryDigits = normalizePhoneDigits(phonePart)
                if (entryDigits.length >= 6 &&
                    ((senderDigits.isNotEmpty() && senderDigits == entryDigits) ||
                        (jidDigits.isNotEmpty() && jidDigits == entryDigits))
                ) {
                    return true
                }
            }
            false
        } catch (_: Exception) {
            false
        }
    }

    private fun isGroupExcluded(cleanSender: String, rawTitle: String, excludedGroupsJson: String): Boolean {
        if (excludedGroupsJson.isBlank() || excludedGroupsJson == "[]") return false
        return try {
            val arr = JSONArray(excludedGroupsJson)
            val senderLower = cleanSender.trim().lowercase()
            val rawLower = rawTitle.trim().lowercase()
            for (i in 0 until arr.length()) {
                val groupName = arr.optString(i, "").trim().lowercase()
                if (groupName.isEmpty()) continue
                if (senderLower == groupName || senderLower.contains(groupName) || rawLower.contains(groupName)) {
                    return true
                }
            }
            false
        } catch (_: Exception) {
            false
        }
    }

    data class ActionInfo(
        val pendingIntent: PendingIntent,
        val remoteInputs: Array<RemoteInput>
    )
}
