package tm.demiryol.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat

/**
 * Keeps the Flutter process (and its SSE/timer based ticket monitor) alive while
 * the app is in the background or has been swiped away. The service itself does
 * no networking: it only holds a user-visible foreground notification and a
 * partial wake lock so Android does not freeze or sleep the isolate that owns
 * the monitor.
 */
class MonitorService : Service() {
    companion object {
        const val CHANNEL_ID = "monitor_service_v1"
        const val NOTIFICATION_ID = 9010
        const val EXTRA_ROUTE = "route"
        const val EXTRA_INTERVAL = "interval"
        const val WAKE_LOCK_TAG = "habardar:ticket-monitor"
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        acquireWakeLock()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val route = intent?.getStringExtra(EXTRA_ROUTE) ?: ""
        val interval = intent?.getIntExtra(EXTRA_INTERVAL, 30) ?: 30
        createChannel()
        startForeground(NOTIFICATION_ID, buildNotification(route, interval))
        acquireWakeLock()
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // A tracker is still running when the user swipes the app away, so stay
        // alive: no super call, no stopSelf. Android can still restart us later;
        // START_STICKY covers that case.
    }

    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        val powerManager = getSystemService(PowerManager::class.java) ?: return
        wakeLock = powerManager
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, WAKE_LOCK_TAG)
            .apply {
                setReferenceCounted(false)
                acquire()
            }
    }

    private fun releaseWakeLock() {
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Bilet gözegçiligi",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Işjeň bilet gözegçiligi işleýärkä görkezilýär"
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(route: String, interval: Int): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val contentIntent = launchIntent?.let {
            PendingIntent.getActivity(
                this,
                0,
                it,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
        val text = if (route.isEmpty()) {
            "$interval sekuntda barlanýar"
        } else {
            "$route · $interval sekuntda barlanýar"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Demirýol gözegçiligi işleýär")
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_stat_alarm)
            .setOngoing(true)
            .setShowWhen(false)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .apply { if (contentIntent != null) setContentIntent(contentIntent) }
            .build()
    }
}
