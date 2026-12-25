package com.unboxy.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Giữ app sống khi đang giải nén mà người dùng rời đi hoặc tắt màn hình.
 *
 * Việc giải nén vẫn chạy trong isolate của Dart. Dịch vụ này chỉ báo cho
 * Android đừng tắt tiến trình, giữ CPU thức và hiện tiến độ.
 */
class ExtractionService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_START) {
            val notification = buildNotification(this, currentTitle, currentPercent)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            if (wakeLock == null) {
                wakeLock = getSystemService(PowerManager::class.java)
                    .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "unboxy:extract")
                    .apply { acquire(MAX_WAKE_MILLIS) }
            }
        } else {
            finish(startId)
        }
        return START_NOT_STICKY
    }

    /** Android 15 giới hạn 6 giờ mỗi ngày; không dừng khi được gọi thì app bị sập. */
    override fun onTimeout(startId: Int, fgsType: Int) = finish(startId)

    private fun finish(startId: Int) {
        releaseWakeLock()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf(startId)
    }

    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }

    private fun releaseWakeLock() {
        wakeLock?.takeIf { it.isHeld }?.release()
        wakeLock = null
    }

    companion object {
        private const val ACTION_START = "start"
        private const val ACTION_STOP = "stop"
        private const val CHANNEL_ID = "extraction"
        private const val NOTIFICATION_ID = 1
        private const val RESULT_CHANNEL_ID = "result"
        private const val RESULT_ID = 2
        private const val MAX_WAKE_MILLIS = 6 * 60 * 60 * 1000L

        // Chỉ dùng trên luồng chính.
        private var running = false
        private var currentTitle = ""
        private var currentPercent = 0

        fun start(context: Context, title: String) {
            currentTitle = title
            currentPercent = 0
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    context.getString(R.string.extraction_channel),
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
            context.startForegroundService(intent(context, ACTION_START))
            running = true
        }

        fun update(context: Context, percent: Int) {
            if (!running) return
            currentPercent = percent
            context.getSystemService(NotificationManager::class.java)
                .notify(NOTIFICATION_ID, buildNotification(context, currentTitle, percent))
        }

        /**
         * Dừng bằng một lệnh xếp sau lệnh start, thay vì stopService(): file nhỏ
         * giải nén xong trước khi dịch vụ kịp gọi startForeground() sẽ làm app sập.
         */
        fun stop(context: Context) {
            if (!running) return
            running = false
            context.startService(intent(context, ACTION_STOP))
        }

        /** Báo kết quả khi người dùng không ở trong app. */
        fun showResult(context: Context, title: String, text: String) {
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(
                    RESULT_CHANNEL_ID,
                    context.getString(R.string.result_channel),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
            manager.notify(
                RESULT_ID,
                Notification.Builder(context, RESULT_CHANNEL_ID)
                    .setSmallIcon(R.drawable.ic_extracting)
                    .setContentTitle(title)
                    .setContentText(text)
                    .setStyle(Notification.BigTextStyle().bigText(text))
                    .setAutoCancel(true)
                    .setContentIntent(openApp(context))
                    .build(),
            )
        }

        fun clearResult(context: Context) =
            context.getSystemService(NotificationManager::class.java).cancel(RESULT_ID)

        private fun openApp(context: Context) = PendingIntent.getActivity(
            context,
            0,
            context.packageManager.getLaunchIntentForPackage(context.packageName),
            PendingIntent.FLAG_IMMUTABLE,
        )

        private fun intent(context: Context, action: String) =
            Intent(context, ExtractionService::class.java).setAction(action)

        private fun buildNotification(
            context: Context,
            title: String,
            percent: Int,
        ): Notification = Notification.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_extracting)
            .setContentTitle(title)
            .setContentText("$percent%")
            .setProgress(100, percent, percent == 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setContentIntent(openApp(context))
            .build()
    }
}
