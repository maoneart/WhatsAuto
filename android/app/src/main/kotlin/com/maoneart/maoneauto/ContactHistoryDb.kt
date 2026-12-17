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
    val manualPauseMs: Long
)

class ContactHistoryDb private constructor(context: Context) :
    SQLiteOpenHelper(context.applicationContext, DB_NAME, null, DB_VERSION) {

    companion object {
        private const val TAG = "ContactHistoryDb"
        private const val DB_NAME = "maoneauto_contacts.db"
        private const val DB_VERSION = 1
        private const val TABLE_CONTACTS = "contact_history"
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
                updated_at INTEGER NOT NULL DEFAULT 0
            )
            """.trimIndent()
        )
        db.execSQL(
            "CREATE INDEX IF NOT EXISTS idx_contact_last_chat ON $TABLE_CONTACTS (last_chat_ms DESC)"
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        onCreate(db)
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
    fun getContact(senderKey: String): ContactRecord? {
        if (senderKey.isBlank()) return null
        return try {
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
                    "manual_pause_ms"
                ),
                "sender_key = ?",
                arrayOf(senderKey),
                null,
                null,
                null
            ).use { cursor ->
                if (cursor.moveToFirst()) {
                    ContactRecord(
                        senderKey = cursor.getString(0),
                        displayName = cursor.getString(1),
                        lastChatMs = cursor.getLong(2),
                        lastDefaultReplyMs = cursor.getLong(3),
                        chatCount = cursor.getInt(4),
                        welcomed = cursor.getInt(5) == 1,
                        manualPauseMs = cursor.getLong(6)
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
    fun recordChatActivity(senderKey: String, displayName: String, nowMs: Long): ContactRecord? {
        if (senderKey.isBlank()) return null
        val prev = getContact(senderKey)
        try {
            val db = writableDatabase
            val safeName = displayName.trim().ifEmpty {
                if (senderKey.startsWith("phone_")) "+${senderKey.removePrefix("phone_")}" else senderKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", senderKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", 0L)
                    put("chat_count", 1)
                    put("welcomed", 0)
                    put("manual_pause_ms", 0L)
                    put("updated_at", nowMs)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    if (safeName.isNotEmpty()) put("display_name", safeName)
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("chat_count", prev.chatCount + 1)
                    put("updated_at", nowMs)
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(senderKey))
            }
        } catch (e: Exception) {
            Log.e(TAG, "recordChatActivity error: ${e.message}")
        }
        return prev
    }

    @Synchronized
    fun markDefaultReplied(senderKey: String, displayName: String, nowMs: Long) {
        if (senderKey.isBlank()) return
        try {
            val db = writableDatabase
            val prev = getContact(senderKey)
            val safeName = displayName.trim().ifEmpty {
                if (senderKey.startsWith("phone_")) "+${senderKey.removePrefix("phone_")}" else senderKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", senderKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", nowMs)
                    put("chat_count", 1)
                    put("welcomed", 0)
                    put("manual_pause_ms", 0L)
                    put("updated_at", nowMs)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("last_default_reply_ms", nowMs)
                    put("updated_at", nowMs)
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(senderKey))
            }
        } catch (e: Exception) {
            Log.e(TAG, "markDefaultReplied error: ${e.message}")
        }
    }

    @Synchronized
    fun markWelcomed(senderKey: String, displayName: String, nowMs: Long) {
        if (senderKey.isBlank()) return
        try {
            val db = writableDatabase
            val prev = getContact(senderKey)
            val safeName = displayName.trim().ifEmpty {
                if (senderKey.startsWith("phone_")) "+${senderKey.removePrefix("phone_")}" else senderKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", senderKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", 0L)
                    put("chat_count", 1)
                    put("welcomed", 1)
                    put("manual_pause_ms", 0L)
                    put("updated_at", nowMs)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("welcomed", 1)
                    put("updated_at", nowMs)
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(senderKey))
            }
        } catch (e: Exception) {
            Log.e(TAG, "markWelcomed error: ${e.message}")
        }
    }

    @Synchronized
    fun markManualPause(senderKey: String, displayName: String, nowMs: Long) {
        if (senderKey.isBlank()) return
        try {
            val db = writableDatabase
            val prev = getContact(senderKey)
            val safeName = displayName.trim().ifEmpty {
                if (senderKey.startsWith("phone_")) "+${senderKey.removePrefix("phone_")}" else senderKey
            }
            if (prev == null) {
                val cv = ContentValues().apply {
                    put("sender_key", senderKey)
                    put("display_name", safeName)
                    put("last_chat_ms", nowMs)
                    put("last_default_reply_ms", 0L)
                    put("chat_count", 1)
                    put("welcomed", 0)
                    put("manual_pause_ms", nowMs)
                    put("updated_at", nowMs)
                }
                db.insertWithOnConflict(TABLE_CONTACTS, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            } else {
                val cv = ContentValues().apply {
                    put("last_chat_ms", maxOf(prev.lastChatMs, nowMs))
                    put("manual_pause_ms", nowMs)
                    put("chat_count", prev.chatCount + 1)
                    put("updated_at", nowMs)
                }
                db.update(TABLE_CONTACTS, cv, "sender_key = ?", arrayOf(senderKey))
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
                    "manual_pause_ms"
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
                            manualPauseMs = cursor.getLong(6)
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
}
