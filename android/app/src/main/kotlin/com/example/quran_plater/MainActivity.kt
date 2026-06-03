package com.example.quran_plater

import android.os.Bundle
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import com.yausername.youtubedl_android.YoutubeDLException
import com.yausername.ffmpeg.FFmpeg
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : AudioServiceActivity() {

    private val TAG = "MainActivity"
    private val CORE_CHANNEL = "com.example.quran_player/ytdl_core"
    private val EVENT_CHANNEL = "com.example.quran_player/ytdl_events"

    private var eventSink: EventChannel.EventSink? = null
    private val mainScope = CoroutineScope(Dispatchers.Main)
    
    private var isInitialized = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. MethodChannel Configuration
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CORE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "initYtDlp" -> {
                    if (isInitialized) {
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    mainScope.launch {
                        val initSuccess = withContext(Dispatchers.IO) {
                            try {
                                YoutubeDL.getInstance().init(applicationContext)
                                FFmpeg.getInstance().init(applicationContext)
                                true
                            } catch (e: Exception) {
                                Log.e(TAG, "Failed to initialize youtubedl-android/FFmpeg: ${e.message}", e)
                                false
                            }
                        }
                        isInitialized = initSuccess
                        result.success(initSuccess)
                    }
                }
                "isYtDlpInitialized" -> {
                    result.success(isInitialized)
                }
                "updateYtDlp" -> {
                    mainScope.launch {
                        val updateResult = withContext(Dispatchers.IO) {
                            try {
                                val status = YoutubeDL.getInstance().updateYoutubeDL(applicationContext, YoutubeDL.UpdateChannel.STABLE)
                                status?.name ?: "UNKNOWN"
                            } catch (e: Exception) {
                                Log.e(TAG, "Failed to update yt-dlp: ${e.message}", e)
                                "ERROR: ${e.message}"
                            }
                        }
                        result.success(updateResult)
                    }
                }
                "fetchMetadata" -> {
                    val url = call.argument<String>("url")
                    if (url == null) {
                        result.error("INVALID_ARGUMENT", "URL is missing", null)
                        return@setMethodCallHandler
                    }
                    
                    mainScope.launch {
                        val metadata = withContext(Dispatchers.IO) {
                            try {
                                val request = YoutubeDLRequest(url).apply {
                                    addOption("--dump-json")
                                    addOption("--no-playlist")
                                }
                                val videoInfo = YoutubeDL.getInstance().getInfo(request)
                                mapOf(
                                    "id" to (videoInfo.id ?: ""),
                                    "title" to (videoInfo.title ?: "تلاوة قرآنية"),
                                    "duration" to (videoInfo.duration.toLong()),
                                    "thumbnail" to (videoInfo.thumbnail ?: ""),
                                    "uploader" to (videoInfo.uploader ?: "قارئ غير معروف"),
                                    "url" to (videoInfo.url ?: url)
                                )
                            } catch (e: YoutubeDLException) {
                                Log.e(TAG, "yt-dlp extract error: ${e.message}")
                                null
                            } catch (e: Exception) {
                                Log.e(TAG, "General extract error: ${e.message}")
                                null
                            }
                        }
                        if (metadata != null) {
                            result.success(metadata)
                        } else {
                            result.error("EXTRACT_FAILED", "فشل استخراج بيانات الرابط. يرجى التأكد من الرابط أو تحديث مكتبة التنزيل.", null)
                        }
                    }
                }
                "startDownload" -> {
                    val videoId = call.argument<String>("videoId")
                    val url = call.argument<String>("url")
                    val saveDir = call.argument<String>("saveDir")
                    val title = call.argument<String>("title")

                    if (videoId == null || url == null || saveDir == null || title == null) {
                        result.error("INVALID_ARGUMENT", "Missing arguments for download", null)
                        return@setMethodCallHandler
                    }

                    try {
                        YtDlpForegroundService.startDownload(applicationContext, videoId, url, saveDir, title)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SERVICE_ERROR", e.message, null)
                    }
                }
                "cancelDownload" -> {
                    val videoId = call.argument<String>("videoId")
                    if (videoId == null) {
                        result.error("INVALID_ARGUMENT", "videoId is missing", null)
                        return@setMethodCallHandler
                    }

                    try {
                        YtDlpForegroundService.cancelDownload(applicationContext, videoId)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SERVICE_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // 2. EventChannel Configuration
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    setupDownloadListener()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    YtDlpForegroundService.downloadListener = null
                }
            }
        )
    }

    private fun setupDownloadListener() {
        YtDlpForegroundService.downloadListener = object : YtDlpForegroundService.YtDlpDownloadListener {
            override fun onProgress(videoId: String, progress: Float, eta: Long, speed: String) {
                runOnUiThread {
                    eventSink?.success(mapOf(
                        "type" to "progress",
                        "videoId" to videoId,
                        "progress" to progress / 100.0, // Scale to 0.0 - 1.0 for Flutter
                        "eta" to eta.toInt(),
                        "speed" to speed
                    ))
                }
            }

            override fun onCompleted(videoId: String, filePath: String) {
                runOnUiThread {
                    eventSink?.success(mapOf(
                        "type" to "completed",
                        "videoId" to videoId,
                        "filePath" to filePath
                    ))
                }
            }

            override fun onError(videoId: String, error: String) {
                runOnUiThread {
                    eventSink?.success(mapOf(
                        "type" to "error",
                        "videoId" to videoId,
                        "error" to error
                    ))
                }
            }
        }
    }

    override fun onDestroy() {
        super.onDestroy()
    }
}
