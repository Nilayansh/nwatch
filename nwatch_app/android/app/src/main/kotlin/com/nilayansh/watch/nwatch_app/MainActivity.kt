package com.nilayansh.watch.nwatch_app

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.BatteryManager
import android.os.SystemClock
import android.provider.Settings
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.nilayansh.watch/bridge"
    private val eventChannelName = "com.nilayansh.watch/events"
    private var activeRingtone: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    WatchNotificationListenerService.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    WatchNotificationListenerService.eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationAccessEnabled" -> {
                        val flat = Settings.Secure.getString(
                            contentResolver,
                            "enabled_notification_listeners"
                        ) ?: ""
                        result.success(flat.contains(packageName))
                    }
                    "openNotificationAccessSettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }
                    "getInstalledApps" -> {
                        Thread {
                            val pm = packageManager
                            val intent = Intent(Intent.ACTION_MAIN, null)
                            intent.addCategory(Intent.CATEGORY_LAUNCHER)
                            val resolveInfos = pm.queryIntentActivities(intent, 0)
                            val apps = resolveInfos
                                .mapNotNull { ri ->
                                    val pkg = ri.activityInfo?.packageName ?: return@mapNotNull null
                                    if (pkg == packageName) return@mapNotNull null
                                    val label = ri.loadLabel(pm)?.toString() ?: pkg
                                    mapOf("packageName" to pkg, "appName" to label)
                                }
                                .distinctBy { it["packageName"] }
                                .sortedBy { (it["appName"] ?: "").lowercase() }
                            runOnUiThread { result.success(apps) }
                        }.start()
                    }
                    "getPhoneBattery" -> {
                        val bm = getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
                        val pct = bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: -1
                        result.success(pct)
                    }
                    "ringFindPhone" -> {
                        try {
                            activeRingtone?.stop()
                            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                            val rt = RingtoneManager.getRingtone(applicationContext, uri)
                            rt?.audioAttributes = AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()
                            rt?.play()
                            activeRingtone = rt
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "stopFindPhone" -> {
                        activeRingtone?.stop()
                        activeRingtone = null
                        result.success(true)
                    }
                    "sendMediaControl" -> {
                        val code = call.argument<Int>("code") ?: 0
                        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        if (am != null) {
                            when (code) {
                                3, 4, 5 -> {
                                    val keyCode = when (code) {
                                        3 -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
                                        4 -> KeyEvent.KEYCODE_MEDIA_NEXT
                                        else -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
                                    }
                                    val now = SystemClock.uptimeMillis()
                                    am.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
                                    am.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_UP, keyCode, 0))
                                }
                                6 -> am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_RAISE, AudioManager.FLAG_SHOW_UI)
                                7 -> am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_LOWER, AudioManager.FLAG_SHOW_UI)
                                8 -> am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_TOGGLE_MUTE, AudioManager.FLAG_SHOW_UI)
                            }
                        }
                        result.success(true)
                    }
                    "getCoarseLocation" -> {
                        try {
                            val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                            val loc = lm?.getLastKnownLocation(LocationManager.NETWORK_PROVIDER)
                                ?: lm?.getLastKnownLocation(LocationManager.GPS_PROVIDER)
                                ?: lm?.getLastKnownLocation(LocationManager.PASSIVE_PROVIDER)
                            if (loc != null) {
                                result.success(mapOf("lat" to loc.latitude, "lon" to loc.longitude))
                            } else {
                                result.success(null)
                            }
                        } catch (_: SecurityException) {
                            result.success(null)
                        } catch (_: Exception) {
                            result.success(null)
                        }
                    }
                    "isLockAdminEnabled" -> {
                        val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
                        val admin = ComponentName(this, NWatchDeviceAdminReceiver::class.java)
                        result.success(dpm?.isAdminActive(admin) == true)
                    }
                    "requestLockAdmin" -> {
                        val admin = ComponentName(this, NWatchDeviceAdminReceiver::class.java)
                        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                            putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, admin)
                            putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, "Allows your NWatch to lock your phone screen remotely.")
                        }
                        startActivity(intent)
                        result.success(true)
                    }
                    "lockDevice" -> {
                        val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
                        val admin = ComponentName(this, NWatchDeviceAdminReceiver::class.java)
                        if (dpm != null && dpm.isAdminActive(admin)) {
                            dpm.lockNow()
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
