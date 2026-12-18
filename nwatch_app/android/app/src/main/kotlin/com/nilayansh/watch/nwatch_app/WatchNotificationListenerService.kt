package com.nilayansh.watch.nwatch_app

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaSessionManager
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.EventChannel

class WatchNotificationListenerService : NotificationListenerService() {
    companion object {
        @Volatile
        var eventSink: EventChannel.EventSink? = null
        private val mainHandler = Handler(Looper.getMainLooper())
        private val recentNotifs = LinkedHashMap<String, Long>()
        private const val DEDUPE_WINDOW_MS = 5000L

        fun emit(payload: Map<String, Any>) {
            mainHandler.post {
                eventSink?.success(payload)
            }
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (pkg == applicationContext.packageName) return

        val notif = sbn.notification ?: return
        val extras = notif.extras

        // Check for media session updates first (Spotify, YouTube, etc.)
        if (notif.extras?.containsKey(Notification.EXTRA_MEDIA_SESSION) == true) {
            pushActiveMediaInfo()
            return
        }

        // Skip ongoing silent notifications (progress bars, foreground service badges)
        val flags = notif.flags
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return
        if ((flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val title = extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val text = extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
            ?: extras?.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
            ?: ""

        if (title.isEmpty() && text.isEmpty()) return

        // Deduplicate rapid re-posts from Android (e.g. summary/badge/silent updates)
        val nowMs = System.currentTimeMillis()
        val sig = "$pkg|$title|$text"
        synchronized(recentNotifs) {
            val prev = recentNotifs[sig]
            if (prev != null && nowMs - prev < DEDUPE_WINDOW_MS) {
                return
            }
            recentNotifs[sig] = nowMs
            if (recentNotifs.size > 32) {
                val oldestKey = recentNotifs.entries.firstOrNull()?.key
                if (oldestKey != null) recentNotifs.remove(oldestKey)
            }
        }

        val pm = applicationContext.packageManager
        val appLabel = try {
            val ai = pm.getApplicationInfo(pkg, 0)
            pm.getApplicationLabel(ai).toString()
        } catch (_: Exception) {
            pkg
        }

        val catCode = when (notif.category) {
            Notification.CATEGORY_CALL -> 1
            Notification.CATEGORY_MISSED_CALL -> 2
            Notification.CATEGORY_MESSAGE -> 4
            Notification.CATEGORY_EMAIL -> 6
            Notification.CATEGORY_EVENT -> 5
            else -> 0
        }

        emit(
            mapOf(
                "type" to "notification",
                "packageName" to pkg,
                "appName" to appLabel,
                "title" to title,
                "message" to text,
                "category" to catCode
            )
        )
    }

    private fun pushActiveMediaInfo() {
        try {
            val msm = getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager ?: return
            val comp = ComponentName(this, WatchNotificationListenerService::class.java)
            val controllers = msm.getActiveSessions(comp)
            val controller = controllers.firstOrNull() ?: return
            val meta = controller.metadata ?: return
            val title = meta.getString(MediaMetadata.METADATA_KEY_TITLE) ?: ""
            val artist = meta.getString(MediaMetadata.METADATA_KEY_ARTIST)
                ?: meta.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)
                ?: ""
            if (title.isNotEmpty()) {
                emit(
                    mapOf(
                        "type" to "media",
                        "title" to title,
                        "artist" to artist
                    )
                )
            }
        } catch (_: Exception) {
        }
    }
}
