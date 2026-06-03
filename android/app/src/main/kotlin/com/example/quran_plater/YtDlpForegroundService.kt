package com.example.quran_plater

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import com.yausername.youtubedl_android.YoutubeDLException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import java.io.File
import java.util.concurrent.ConcurrentHashMap

class YtDlpForegroundService : Service() {

    private val job = SupervisorJob()
    private val scope = CoroutineScope(Dispatchers.IO + job)
    
    private val activeJobs = ConcurrentHashMap<String, Job>()
    private val activeTitles = ConcurrentHashMap<String, String>()

    private lateinit var notificationManager: NotificationManager
    private val channelId = "ytdl_download_channel"
    private val notificationId = 1202

    interface YtDlpDownloadListener {
        fun onProgress(videoId: String, progress: Float, eta: Long, speed: String)
        fun onCompleted(videoId: String, filePath: String)
        fun onError(videoId: String, error: String)
    }

    companion object {
        private const val TAG = "YtDlpService"
        
        const val ACTION_START = "com.example.quran_plater.action.START_DOWNLOAD"
        const val ACTION_CANCEL = "com.example.quran_plater.action.CANCEL_DOWNLOAD"
        
        const val EXTRA_VIDEO_ID = "video_id"
        const val EXTRA_URL = "url"
        const val EXTRA_SAVE_DIR = "save_dir"
        const val EXTRA_TITLE = "title"

        var downloadListener: YtDlpDownloadListener? = null

        fun startDownload(context: Context, videoId: String, url: String, saveDir: String, title: String) {
            val intent = Intent(context, YtDlpForegroundService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_VIDEO_ID, videoId)
                putExtra(EXTRA_URL, url)
                putExtra(EXTRA_SAVE_DIR, saveDir)
                putExtra(EXTRA_TITLE, title)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun cancelDownload(context: Context, videoId: String) {
            val intent = Intent(context, YtDlpForegroundService::class.java).apply {
                action = ACTION_CANCEL
                putExtra(EXTRA_VIDEO_ID, videoId)
            }
            context.startService(intent)
        }
    }

    override fun onCreate() {
        super.onCreate()
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        createNotificationChannel()
        startForeground(notificationId, createNotification("تهيئة التنزيل...", 0, ""))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) return START_NOT_STICKY

        val action = intent.action
        val videoId = intent.getStringExtra(EXTRA_VIDEO_ID) ?: return START_NOT_STICKY

        when (action) {
            ACTION_START -> {
                val url = intent.getStringExtra(EXTRA_URL) ?: return START_NOT_STICKY
                val saveDir = intent.getStringExtra(EXTRA_SAVE_DIR) ?: return START_NOT_STICKY
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "تنزيل صوتي"
                
                activeTitles[videoId] = title
                
                // Cancel existing job if any
                activeJobs[videoId]?.cancel()
                
                // Start download coroutine
                val downloadJob = scope.launch {
                    runDownload(videoId, url, saveDir, title)
                }
                activeJobs[videoId] = downloadJob
            }
            ACTION_CANCEL -> {
                Log.d(TAG, "Cancel requested for videoId: $videoId")
                // 1. Terminate native process
                try {
                    YoutubeDL.getInstance().destroyProcessById(videoId)
                } catch (e: Exception) {
                    Log.e(TAG, "Error destroying process: ${e.message}")
                }
                
                // 2. Cancel Coroutine Job
                activeJobs[videoId]?.cancel()
                activeJobs.remove(videoId)
                val title = activeTitles.remove(videoId) ?: "تنزيل"
                
                downloadListener?.onError(videoId, "تم إلغاء التنزيل")
                
                updateOrStopService()
            }
        }

        return START_NOT_STICKY
    }

    private suspend fun runDownload(videoId: String, url: String, saveDir: String, title: String) {
        try {
            // Verify output directory exists
            val dirFile = File(saveDir)
            if (!dirFile.exists()) {
                dirFile.mkdirs()
            }

            // Design request
            val request = YoutubeDLRequest(url).apply {
                // Audio format selection: best m4a or any bestaudio
                addOption("-f", "bestaudio[ext=m4a]/bestaudio")
                // Output template (e.g. saveDir/videoId.ext)
                addOption("-o", "$saveDir/$videoId.%(ext)s")
                // Prevent downloading playlist if URL points to one
                addOption("--no-playlist")
            }

            Log.d(TAG, "Running yt-dlp download for $videoId to $saveDir")
            
            // Execute yt-dlp command. The process ID is set to videoId
            YoutubeDL.getInstance().execute(request, videoId) { progress, etaInSeconds, line ->
                // Extract speed from line if possible
                val speed = parseSpeedFromLine(line)
                
                // Notify listener
                downloadListener?.onProgress(videoId, progress, etaInSeconds, speed)
                
                // Update notification
                val statusText = "جاري تنزيل: $title"
                val progressText = "${progress.toInt()}% | المتبقي: ${formatEta(etaInSeconds)} | السرعة: $speed"
                notificationManager.notify(notificationId, createNotification(statusText, progress.toInt(), progressText))
            }

            // Complete successfully. Resolve final downloaded file path
            var finalFile: File? = null
            val extensions = listOf("m4a", "webm", "opus", "mp3")
            for (ext in extensions) {
                val f = File(saveDir, "$videoId.$ext")
                if (f.exists()) {
                    finalFile = f
                    break
                }
            }

            if (finalFile != null && finalFile.exists()) {
                Log.d(TAG, "Download completed. File saved at: ${finalFile.absolutePath}")
                downloadListener?.onCompleted(videoId, finalFile.absolutePath)
            } else {
                // If ext didn't match standard, search directory for matching filename pattern
                val matchedFile = dirFile.listFiles()?.firstOrNull { it.name.startsWith(videoId) }
                if (matchedFile != null && matchedFile.exists()) {
                    downloadListener?.onCompleted(videoId, matchedFile.absolutePath)
                } else {
                    throw Exception("فشل العثور على الملف المنزّل محليًا")
                }
            }

        } catch (e: YoutubeDLException) {
            Log.e(TAG, "yt-dlp execution exception: ${e.message}")
            downloadListener?.onError(videoId, e.message ?: "خطأ في استخراج الرابط")
        } catch (e: InterruptedException) {
            Log.d(TAG, "Download process interrupted for $videoId")
            downloadListener?.onError(videoId, "تم إيقاف عملية التنزيل")
        } catch (e: Exception) {
            Log.e(TAG, "General download error: ${e.message}")
            downloadListener?.onError(videoId, e.message ?: "فشل التنزيل")
        } finally {
            activeJobs.remove(videoId)
            activeTitles.remove(videoId)
            updateOrStopService()
        }
    }

    private fun updateOrStopService() {
        if (activeJobs.isEmpty()) {
            Log.d(TAG, "No more active jobs. Stopping foreground service.")
            stopSelf()
        } else {
            // Update notification with the status of another running job
            val nextJobId = activeJobs.keys().nextElement()
            val title = activeTitles[nextJobId] ?: "تنزيل"
            notificationManager.notify(notificationId, createNotification("جاري تنزيل: $title", 0, "التحضير للملف التالي..."))
        }
    }

    private fun parseSpeedFromLine(line: String?): String {
        if (line == null) return "0 B/s"
        // yt-dlp speed regex (e.g. "at 1.23MiB/s" or "at 450.55KiB/s")
        val match = Regex("""at\s+([\d.]+)\s*([a-zA-Z/]+)""").find(line)
        if (match != null) {
            val value = match.groupValues[1]
            val unit = match.groupValues[2]
            return "$value $unit"
        }
        return "جاري التحميل"
    }

    private fun formatEta(seconds: Long): String {
        if (seconds <= 0) return "--:--"
        if (seconds < 60) return "$seconds ثانية"
        val mins = seconds / 60
        val secs = seconds % 60
        return "$mins دقيقة و $secs ثانية"
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "تنزيل التلاوات قرآنية",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "قناة تنزيل التلاوات القرآنية من يوتيوب محلياً"
                setShowBadge(false)
            }
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun createNotification(title: String, progress: Int, contentText: String): Notification {
        val pendingIntent = PendingIntent.getActivity(
            this, 0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        return NotificationCompat.Builder(this, channelId)
            .setContentTitle(title)
            .setContentText(contentText)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setProgress(100, progress, progress == 0 && contentText.isEmpty())
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }

    override fun onDestroy() {
        Log.d(TAG, "Service onDestroy called")
        job.cancel() // Cancel all active coroutines
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
