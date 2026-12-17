package com.maoneart.maoneauto

import android.content.ContentValues
import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.util.Log

data class ContactRecord(
    val senderKey: String,
    val displayName: String,
    val lastChatMs: Long,
    val lastDefaultReplyMs: Long,
    val chatCount: Int,
    val welcomed: Boolean,
    val manualPauseMs: Long,
    val chatJid: String = ""
)

class ContactHistoryDb private constructor(context: Context) :
    SQLiteOpenHelper(context.applicationContext, DB_NAME, null, DB_VERSION) {

    companion object {
        private const val TAG = "ContactHistoryDb"
        private const val DB_NAME = "maoneauto_contacts.db"
        private const val DB_VERSION = 3
        private const val TABLE_CONTACTS = "contact_history"
        private const val TABLE_REPLY_LOGS = "reply_logs"
        private const val PREF_MIGRATED_KEY = "flutter.contact_db_migrated_v1"

        @Volatile
        private var instance: ContactHistoryDb? = null

        fun getInstance(context: Context): ContactHistoryDb {
            return instance ?: synchronized(this) {
                instance ?: ContactHistoryDb(context.applicationContext).also { instance = it }
            }
        }
    }

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS $TABLE_CONTACTS (
                sender_key TEXT PRIMARY KEY,
                display_name TEXT NOT NULL,
                last_chat_ms INTEGER NOT NULL DEFAULT 0,
                last_default_reply_ms INTEGER NOT NULL DEFAULT 0,
                chat_count INTEGER NOT NULL DEFAULT 1,
                welcomed INTEGER NOT NULL DEFAULT 0,
                manual_pause_ms INTEGER NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL DEFAULT 0,
                chat_jid TEXT NOT NULL DEFAULT ''
            )
            """.trimIndent()
        )
        db.execSQL(
            "CREATE INDEX IF NOT EXISTS idx_contact_last_chat ON $TABLE_CONTACTS (last_chat_ms DESC)"
        )
        db.execSQL(
            "CREATE INDEX IF NOT EXISTS idx_contact_jid ON $TABLE_CONTACTS (chat_jid)"
        )
        createReplyLogsTable(db)
    }

    private fun createReplyLogsTable(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS $TABLE_REPLY_LOGS (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp_ms INTEGER NOT NULL,
                sender TEXT NOT NULL,
                incoming_msg TEXT NOT NULL,
                reply_msg TEXT NOT NULL,
                rule_trigger TEXT NOT NULL DEFAULT '',
                app_pkg TEXT NOT NULL DEFAULT 'com.whatsapp'
            )
            """.trimIndent()
        )
        db.execSQL(
            "CREATE INDEX IF NOT EXISTS idx_reply_logs_ts ON $TABLE_REPLY_LOGS (timestamp_ms DESC)"
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            try {
                db.execSQL("ALTER TABLE $TABLE_CONTACTS ADD COLUMN chat_jid TEXT NOT NULL DEFAULT ''")
            } catch (_: Exception) {}
            try {
                db.execSQL("CREATE INDEX IF NOT EXISTS idx_contact_jid ON $TABLE_CONTACTS (chat_jid)")
            } catch (_: Exception) {}
        }
        if (oldVersion < 3) {
            try {
                createReplyLogsTable(db)
            } catch (_: Exception) {}
        }
    }

    @Synchronized
    fun migrateFromPrefsIfNeeded(prefs: SharedPreferences) {
        if (prefs.getBoolean(PREF_MIGRATED_KEY, false)) return
        try {
            val all = prefs.all
            val keys = mutableSetOf<String>()
            for (k in all.keys) {
                when {
                    k.startsWith("flutter.last_chat_ms_") -> keys.add(k.removePrefix("flutter.last_chat_ms_"))
                    k.startsWith("flutter.default_replied_ms_") -> keys.add(k.removePrefix("flutter.default_replied_ms_"))
                    k.startsWith("flutter.welcomed_") -> keys.add(k.removePrefix("flutter.welcomed_"))
                    k.startsWith("flutter.manual_pause_ms_") -> keys.add(k.removePrefix("flutter.manual_pause_ms_"))
                }
            }
            if (keys.isNotEmpty()) {
                val db = writableDatabase
                db.beginTransaction()
                try {
                    val now = System.currentTimeMillis()
                    for (rawKey in keys) {
                        val lastChat = prefs.getLong("flutter.last_chat_ms_$rawKey", 0L)
                        val defaultMs = prefs.getLong("flutter.default_replied_ms_$rawKey", 0L)
                        val welcomed = if (prefs.getBoolean("flutter.welcomed_$rawKey", false)) 1 else 0
                        val manualPause = prefs.getLong("flutter.manual_pause_ms_$rawKey", 0L)
                        val effectiveLast = maxOf(lastChat, defaultMs)
                        if (effectiveLast <= 0L && welcomed == 0 && manualPause <= 0L) continue

                        val displayName = if (rawKey.startsWith("phone_")) "+${rawKey.removePrefix("phone_")}" else rawKey
                        val cv = ContentValues().apply {
                            put("sender_key", rawKey)
                            put("display_name", displayName)
                            put("last_chat_ms", effectiveLast)
                            put("last_default_reply_ms", defaultMs)
                            put("chat_count", 1)
                            put("welcomed", welcomed)
                            put("manual_pause_ms", manualPause)
                            put("updated_at", now)
                            put("chat_jid", "")
                        }
                        db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_IGNORE)
                    }
                    db.setTransactionSuccessful()
                } finally {
                    db.endTransaction()
                }
            }
            prefs.edit().putBoolean(PREF_MIGRATED_KEY, true).apply()
            Log.i(TAG, "Migrated ${keys.size} contacts from SharedPreferences to SQLite")
        } catch (e: Exception) {
            Log.e(TAG, "Migration error: ${e.message}")
        }
    }

    @Synchronized
    fun getContact(senderKey: String, chatJid: String = ""): ContactRecord? {
        if (senderKey.isBlank() && chatJid.isBlank()) return null
        return try {
            val db = readableDatabase
            val selection: String
            val args: Array<String>
            if (chatJid.isNotBlank() && senderKey.isNotBlank()) {
                selection = "sender_key = ? OR chat_jid = ?"
                args = arrayOf(senderKey, chatJid)
            } else if (chatJid.isNotBlank()) {
                selection = "chat_jid = ?"
                args = arrayOf(chatJid)
            } else {
                selection = "sender_key = ?"
                args = arrayOf(senderKey)
            }

            db.query(
                TABLE_CONTACTS,
                arrayOf(
                    "sender_key",
                    "display_name",
                    "last_chat_ms",
                    "last_default_reply_ms",
                    "chat_count",
                    "welcomed",
                    "manual_pause_ms",
                    "chat_jid"
                ),
                selection,
                args,
                null,
                null,
                "last_chat_ms DESC",
                "1"
            ).use { cursor ->
                if (cursor.moveToFirst()) {
                    ContactRecord(
                        senderKey = cursor.getString(0),
                        displayName = cursor.getString(1),
                        lastChatMs = cursor.getLong(2),
                        lastDefaultReplyMs = cursor.getLong(3),
                        chatCount = cursor.getInt(4),
                        welcomed = cursor.getInt(5) == 1,
                        manualPauseMs = cursor.getLong(6),
                        chatJid = cursor.getString(7) ?: ""
                    )
                } else {
                    null
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "getContact error: ${e.message}")
            null
        }
    }

    /**
     * Mencatat aktivitas chat (pesan masuk maupun balasan manual) ke SQLite.
     * Mengembalikan record SEBELUM diperbarui agar logika 7 hari bisa mengecek riwayat sebelumnya dengan akurat.
     */
    @Synchronized
    fun recordChatActivity(
        senderKey: String,
        displayName: String,
        nowMs: Long,
        chatJid: String = ""
    ): ContactRecord? {
        if (senderKey.isBlank() && chatJid.isBlank()) return null
        val prev = getContact(senderKey, chatJid)
        try {
            val db = writableDatabase
            val effectiveKey = prev?.senderKey ?: senderKey.ifBlank { "jid_$chatJid" }
            val safeName = displayName.trim().ifEmpty {
                if (effectiveKey.startsWith("phone_")) "+${effectiveKey.removePrefix("phone_")}" else effectiveKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", effectiveKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", 0L)
                    put("chat_count", 1)
                    put("welcomed", 0)
                    put("manual_pause_ms", 0L)
                    put("updated_at", nowMs)
                    put("chat_jid", chatJid)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    if (safeName.isNotEmpty()) put("display_name", safeName)
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("chat_count", prev.chatCount + 1)
                    put("updated_at", nowMs)
                    if (chatJid.isNotBlank() && prev.chatJid.isBlank()) {
                        put("chat_jid", chatJid)
                    }
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(prev.senderKey))
            }
        } catch (e: Exception) {
            Log.e(TAG, "recordChatActivity error: ${e.message}")
        }
        return prev
    }

    @Synchronized
    fun markDefaultReplied(senderKey: String, displayName: String, nowMs: Long, chatJid: String = "") {
        if (senderKey.isBlank() && chatJid.isBlank()) return
        try {
            val db = writableDatabase
            val prev = getContact(senderKey, chatJid)
            val effectiveKey = prev?.senderKey ?: senderKey.ifBlank { "jid_$chatJid" }
            val safeName = displayName.trim().ifEmpty {
                if (effectiveKey.startsWith("phone_")) "+${effectiveKey.removePrefix("phone_")}" else effectiveKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", effectiveKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", nowMs)
                    put("chat_count", 1)
                    put("welcomed", 0)
                    put("manual_pause_ms", 0L)
                    put("updated_at", nowMs)
                    put("chat_jid", chatJid)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("last_default_reply_ms", nowMs)
                    put("updated_at", nowMs)
                    if (chatJid.isNotBlank() && prev.chatJid.isBlank()) {
                        put("chat_jid", chatJid)
                    }
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(prev.senderKey))
            }
        } catch (e: Exception) {
            Log.e(TAG, "markDefaultReplied error: ${e.message}")
        }
    }

    @Synchronized
    fun markWelcomed(senderKey: String, displayName: String, nowMs: Long, chatJid: String = "") {
        if (senderKey.isBlank() && chatJid.isBlank()) return
        try {
            val db = writableDatabase
            val prev = getContact(senderKey, chatJid)
            val effectiveKey = prev?.senderKey ?: senderKey.ifBlank { "jid_$chatJid" }
            val safeName = displayName.trim().ifEmpty {
                if (effectiveKey.startsWith("phone_")) "+${effectiveKey.removePrefix("phone_")}" else effectiveKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", effectiveKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", 0L)
                    put("chat_count", 1)
                    put("welcomed", 1)
                    put("manual_pause_ms", 0L)
                    put("updated_at", nowMs)
                    put("chat_jid", chatJid)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("welcomed", 1)
                    put("updated_at", nowMs)
                    if (chatJid.isNotBlank() && prev.chatJid.isBlank()) {
                        put("chat_jid", chatJid)
                    }
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(prev.senderKey))
            }
        } catch (e: Exception) {
            Log.e(TAG, "markWelcomed error: ${e.message}")
        }
    }

    @Synchronized
    fun markManualPause(senderKey: String, displayName: String, nowMs: Long, chatJid: String = "") {
        if (senderKey.isBlank() && chatJid.isBlank()) return
        try {
            val db = writableDatabase
            val prev = getContact(senderKey, chatJid)
            val effectiveKey = prev?.senderKey ?: senderKey.ifBlank { "jid_$chatJid" }
            val safeName = displayName.trim().ifEmpty {
                if (effectiveKey.startsWith("phone_")) "+${effectiveKey.removePrefix("phone_")}" else effectiveKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", effectiveKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", 0L)
                    put("chat_count", 1)
                    put("welcomed", 0)
                    put("manual_pause_ms", nowMs)
                    put("updated_at", nowMs)
                    put("chat_jid", chatJid)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("manual_pause_ms", nowMs)
                    put("chat_count", prev.chatCount + 1)
                    put("updated_at", nowMs)
                    if (chatJid.isNotBlank() && prev.chatJid.isBlank()) {
                        put("chat_jid", chatJid)
                    }
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(prev.senderKey))
            }
        } catch (e: Exception) {
            Log.e(TAG, "markManualPause error: ${e.message}")
        }
    }

    @Synchronized
    fun getAllContacts(): List<ContactRecord> {
        val result = mutableListOf<ContactRecord>()
        try {
            val db = readableDatabase
            db.query(
                TABLE_CONTACTS,
                arrayOf(
                    "sender_key",
                    "display_name",
                    "last_chat_ms",
                    "last_default_reply_ms",
                    "chat_count",
                    "welcomed",
                    "manual_pause_ms",
                    "chat_jid"
                ),
                null,
                null,
                null,
                null,
                "last_chat_ms DESC"
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    result.add(
                        ContactRecord(
                            senderKey = cursor.getString(0),
                            displayName = cursor.getString(1),
                            lastChatMs = cursor.getLong(2),
                            lastDefaultReplyMs = cursor.getLong(3),
                            chatCount = cursor.getInt(4),
                            welcomed = cursor.getInt(5) == 1,
                            manualPauseMs = cursor.getLong(6),
                            chatJid = cursor.getString(7) ?: ""
                        )
                    )
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "getAllContacts error: ${e.message}")
        }
        return result
    }

    @Synchronized
    fun deleteContact(senderKey: String) {
        try {
            writableDatabase.delete(TABLE_CONTACTS, "sender_key = ?", arrayOf(senderKey))
        } catch (e: Exception) {
            Log.e(TAG, "deleteContact error: ${e.message}")
        }
    }

    @Synchronized
    fun clearAll() {
        try {
            writableDatabase.delete(TABLE_CONTACTS, null, null)
        } catch (e: Exception) {
            Log.e(TAG, "clearAll error: ${e.message}")
        }
    }

    @Synchronized
    fun insertReplyLog(
        sender: String,
        incomingMsg: String,
        replyMsg: String,
        ruleTrigger: String,
        appPkg: String,
        timestampMs: Long = System.currentTimeMillis()
    ) {
        try {
            val db = writableDatabase
            val cv = ContentValues().apply {
                put("timestamp_ms", timestampMs)
                put("sender", sender.take(120))
                put("incoming_msg", incomingMsg.take(300))
                put("reply_msg", replyMsg.take(400))
                put("rule_trigger", ruleTrigger.take(100))
                put("app_pkg", appPkg)
            }
            db.insert(TABLE_REPLY_LOGS, null, cv)
            // Jaga agar maksimal 500 log terbaru tersimpan
            db.execSQL(
                "DELETE FROM $TABLE_REPLY_LOGS WHERE id NOT IN (SELECT id FROM $TABLE_REPLY_LOGS ORDER BY timestamp_ms DESC LIMIT 500)"
            )
        } catch (e: Exception) {
            Log.e(TAG, "insertReplyLog error: ${e.message}")
        }
    }

    @Synchronized
    fun getReplyLogs(limit: Int = 100): List<Map<String, Any>> {
        val list = mutableListOf<Map<String, Any>>()
        try {
            readableDatabase.query(
                TABLE_REPLY_LOGS,
                arrayOf("id", "timestamp_ms", "sender", "incoming_msg", "reply_msg", "rule_trigger", "app_pkg"),
                null,
                null,
                null,
                null,
                "timestamp_ms DESC",
                limit.toString()
            ).use { c ->
                while (c.moveToNext()) {
                    list.add(
                        mapOf(
                            "id" to c.getLong(0),
                            "timestampMs" to c.getLong(1),
                            "sender" to c.getString(2),
                            "incomingMsg" to c.getString(3),
                            "replyMsg" to c.getString(4),
                            "ruleTrigger" to c.getString(5),
                            "appPkg" to c.getString(6)
                        )
                    )
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "getReplyLogs error: ${e.message}")
        }
        return list
    }

    @Synchronized
    fun getReplyStats(): Map<String, Any> {
        var total = 0
        var today = 0
        var week = 0
        var contacts = 0
        val topRules = mutableListOf<Map<String, Any>>()
        try {
            val db = readableDatabase
            val cal = java.util.Calendar.getInstance().apply {
                set(java.util.Calendar.HOUR_OF_DAY, 0)
                set(java.util.Calendar.MINUTE, 0)
                set(java.util.Calendar.SECOND, 0)
                set(java.util.Calendar.MILLISECOND, 0)
            }
            val startOfToday = cal.timeInMillis
            val startOfWeek = System.currentTimeMillis() - (7L * 24L * 60L * 60L * 1000L)

            db.rawQuery("SELECT COUNT(*) FROM $TABLE_REPLY_LOGS", null).use {
                if (it.moveToFirst()) total = it.getInt(0)
            }
            db.rawQuery("SELECT COUNT(*) FROM $TABLE_REPLY_LOGS WHERE timestamp_ms >= ?", arrayOf(startOfToday.toString())).use {
                if (it.moveToFirst()) today = it.getInt(0)
            }
            db.rawQuery("SELECT COUNT(*) FROM $TABLE_REPLY_LOGS WHERE timestamp_ms >= ?", arrayOf(startOfWeek.toString())).use {
                if (it.moveToFirst()) week = it.getInt(0)
            }
            db.rawQuery("SELECT COUNT(*) FROM $TABLE_CONTACTS", null).use {
                if (it.moveToFirst()) contacts = it.getInt(0)
            }
            db.rawQuery(
                "SELECT rule_trigger, COUNT(*) as cnt FROM $TABLE_REPLY_LOGS WHERE rule_trigger != '' GROUP BY rule_trigger ORDER BY cnt DESC LIMIT 5",
                null
            ).use { c ->
                while (c.moveToNext()) {
                    topRules.add(mapOf("trigger" to c.getString(0), "count" to c.getInt(1)))
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "getReplyStats error: ${e.message}")
        }
        return mapOf(
            "totalReplies" to total,
            "todayReplies" to today,
            "weekReplies" to week,
            "uniqueContacts" to contacts,
            "topRules" to topRules
        )
    }

    @Synchronized
    fun clearReplyLogs() {
        try {
            writableDatabase.delete(TABLE_REPLY_LOGS, null, null)
        } catch (e: Exception) {
            Log.e(TAG, "clearReplyLogs error: ${e.message}")
        }
    }
}
