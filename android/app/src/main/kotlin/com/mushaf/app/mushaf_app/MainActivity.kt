package com.mushaf.app.mushaf_app

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.content.FileProvider
import com.google.android.play.core.review.ReviewManagerFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private var audioChannel: MethodChannel? = null
    private var systemChannel: MethodChannel? = null
    private var mediaPlayer: MediaPlayer? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var currentPlaybackId: Int = 0
    private val mainHandler = Handler(Looper.getMainLooper())
    private val videoExecutor = Executors.newSingleThreadExecutor()
    private val videoCancelled = AtomicBoolean(false)
    private var pendingImagePickerResult: MethodChannel.Result? = null
    private val requestCodePickImage = 4102
    private var pendingNotificationTarget: Map<String, Int>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureNotificationIntent(intent, notifyFlutterImmediately = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureNotificationIntent(intent, notifyFlutterImmediately = true)
    }

    private fun captureNotificationIntent(intent: Intent?, notifyFlutterImmediately: Boolean) {
        if (intent == null) return
        val page = intent.getIntExtra(KhatmaReminderReceiver.EXTRA_TARGET_PAGE, -1)
        if (page in 1..604) {
            val surahId = intent.getIntExtra(KhatmaReminderReceiver.EXTRA_SURAH_ID, 0)
            val payload = mapOf("page" to page, "surahId" to surahId)
            pendingNotificationTarget = payload
            intent.removeExtra(KhatmaReminderReceiver.EXTRA_TARGET_PAGE)
            intent.removeExtra(KhatmaReminderReceiver.EXTRA_SURAH_ID)
            if (notifyFlutterImmediately) {
                mainHandler.post {
                    systemChannel?.invokeMethod("onNotificationPageTap", payload)
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        tts = TextToSpeech(this, this)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mushaf.app/audio")
        audioChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "playFile" -> {
                    val path = call.argument<String>("path")
                    val playbackId = call.argument<Int>("playbackId") ?: 0
                    if (path == null) {
                        result.error("INVALID_ARGS", "Missing file path", null)
                        return@setMethodCallHandler
                    }
                    stopActivePlayback()
                    currentPlaybackId = playbackId
                    try {
                        val mp = MediaPlayer()
                        mp.setDataSource(path)
                        mp.setOnCompletionListener {
                            val finishedId = currentPlaybackId
                            mainHandler.post {
                                audioChannel?.invokeMethod(
                                    "onPlaybackCompleted",
                                    mapOf("playbackId" to finishedId, "success" to true)
                                )
                            }
                        }
                        mp.setOnErrorListener { _, _, _ ->
                            val finishedId = currentPlaybackId
                            mainHandler.post {
                                audioChannel?.invokeMethod(
                                    "onPlaybackCompleted",
                                    mapOf("playbackId" to finishedId, "success" to false)
                                )
                            }
                            true
                        }
                        mp.prepare()
                        mp.start()
                        mediaPlayer = mp
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("PLAY_ERROR", e.localizedMessage, null)
                    }
                }
                "speakArabic" -> {
                    val text = call.argument<String>("text")
                    val playbackId = call.argument<Int>("playbackId") ?: 0
                    if (text == null) {
                        result.error("INVALID_ARGS", "Missing text", null)
                        return@setMethodCallHandler
                    }
                    stopActivePlayback()
                    currentPlaybackId = playbackId
                    if (ttsReady && tts != null) {
                        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, playbackId.toString())
                        result.success(true)
                    } else {
                        result.error("TTS_UNAVAILABLE", "Arabic TTS not ready", null)
                    }
                }
                "stop" -> {
                    stopActivePlayback()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        val sysChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mushaf.app/system")
        systemChannel = sysChannel
        sysChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "scheduleKhatmaReminder" -> {
                    val title = call.argument<String>("title") ?: "مصحف الختمة"
                    val body = call.argument<String>("body") ?: ""
                    val delaySeconds = (call.argument<Int>("delaySeconds") ?: 86400).coerceAtLeast(60)
                    if (Build.VERSION.SDK_INT >= 33) {
                        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 2401)
                        }
                    }
                    scheduleAndroidKhatmaReminder(title, body, delaySeconds)
                    result.success(true)
                }
                "cancelKhatmaReminder" -> {
                    cancelAndroidKhatmaReminder()
                    result.success(true)
                }
                "scheduleSurahReminder" -> {
                    val reminderId = call.argument<String>("id")
                    val title = call.argument<String>("title") ?: "مصحف الختمة"
                    val body = call.argument<String>("body") ?: ""
                    val hour = call.argument<Int>("hour") ?: 22
                    val minute = call.argument<Int>("minute") ?: 0
                    val weekday = call.argument<Int>("weekday") ?: -1
                    val targetPage = call.argument<Int>("targetPage") ?: 1
                    val surahId = call.argument<Int>("surahId") ?: 0
                    val snooze30Label = call.argument<String>("snooze30Label") ?: "Snooze 30m"
                    val snooze60Label = call.argument<String>("snooze60Label") ?: "Snooze 1h"
                    if (reminderId.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    if (Build.VERSION.SDK_INT >= 33) {
                        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 2402)
                        }
                    }
                    KhatmaReminderReceiver.scheduleSurahAlarm(
                        context = this,
                        reminderId = reminderId,
                        title = title,
                        body = body,
                        hour = hour,
                        minute = minute,
                        weekday = weekday,
                        targetPage = targetPage,
                        surahId = surahId,
                        snooze30Label = snooze30Label,
                        snooze60Label = snooze60Label
                    )
                    result.success(true)
                }
                "cancelSurahReminder" -> {
                    val reminderId = call.argument<String>("id")
                    if (!reminderId.isNullOrBlank()) {
                        KhatmaReminderReceiver.cancelSurahAlarm(this, reminderId)
                    }
                    result.success(true)
                }
                "snoozeSurahReminder" -> {
                    val reminderId = call.argument<String>("id")
                    val title = call.argument<String>("title") ?: "مصحف الختمة"
                    val body = call.argument<String>("body") ?: ""
                    val delayMinutes = call.argument<Int>("delayMinutes") ?: 30
                    val targetPage = call.argument<Int>("targetPage") ?: 1
                    val surahId = call.argument<Int>("surahId") ?: 0
                    val snooze30Label = call.argument<String>("snooze30Label") ?: "Snooze 30m"
                    val snooze60Label = call.argument<String>("snooze60Label") ?: "Snooze 1h"
                    if (reminderId.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    if (Build.VERSION.SDK_INT >= 33) {
                        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 2403)
                        }
                    }
                    KhatmaReminderReceiver.scheduleSurahSnooze(
                        context = this,
                        reminderId = reminderId,
                        title = title,
                        body = body,
                        delayMinutes = delayMinutes,
                        targetPage = targetPage,
                        surahId = surahId,
                        snooze30Label = snooze30Label,
                        snooze60Label = snooze60Label
                    )
                    result.success(true)
                }
                "consumePendingNotificationPage" -> {
                    val target = pendingNotificationTarget
                    pendingNotificationTarget = null
                    result.success(target)
                }
                "shareText" -> {
                    val text = call.argument<String>("text")
                    if (text.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(sendIntent, null))
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "shareImage" -> {
                    val path = call.argument<String>("path")
                    val caption = call.argument<String>("caption")
                    if (path.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val ok = shareMediaFileViaProvider(
                        srcPath = path,
                        targetFileName = "Khatma_Mushaf_${System.currentTimeMillis()}.png",
                        mimeType = "image/png",
                        caption = caption
                    )
                    result.success(ok)
                }
                "createAndShareRecitationVideo" -> {
                    val imagePath = call.argument<String>("imagePath")
                    val audioPaths = call.argument<List<String>>("audioPaths")
                    val caption = call.argument<String>("caption")
                    if (imagePath.isNullOrBlank() || audioPaths.isNullOrEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    videoCancelled.set(false)
                    videoExecutor.execute {
                        val shareDir = prepareSharedMediaDir()
                        val outFile = File(shareDir, "Khatma_Mushaf_Recitation_${System.currentTimeMillis()}.mp4")
                        val exporter = RecitationVideoExporter()
                        val ok = exporter.buildRecitationVideo(
                            imagePath = imagePath,
                            audioPaths = audioPaths,
                            outputFile = outFile,
                            isCancelled = { videoCancelled.get() },
                            onProgress = { progress ->
                                mainHandler.post {
                                    systemChannel?.invokeMethod(
                                        "onVideoProgress",
                                        mapOf("progress" to progress)
                                    )
                                }
                            }
                        )
                        mainHandler.post {
                            if (ok && !videoCancelled.get() && outFile.exists()) {
                                val shared = launchShareIntentForFile(
                                    file = outFile,
                                    mimeType = "video/mp4",
                                    caption = caption
                                )
                                result.success(shared)
                            } else {
                                outFile.delete()
                                result.success(false)
                            }
                        }
                    }
                }
                "cancelRecitationVideo" -> {
                    videoCancelled.set(true)
                    result.success(true)
                }
                "pickBackgroundImage" -> {
                    launchBackgroundImagePicker(result)
                }
                "requestInAppReview" -> {
                    requestPlayInAppReview(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun requestPlayInAppReview(result: MethodChannel.Result) {
        try {
            val manager = ReviewManagerFactory.create(this)
            val request = manager.requestReviewFlow()
            request.addOnCompleteListener { task ->
                if (task.isSuccessful) {
                    val reviewInfo = task.result
                    val flow = manager.launchReviewFlow(this, reviewInfo)
                    flow.addOnCompleteListener {
                        result.success(true)
                    }
                } else {
                    result.success(false)
                }
            }
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun launchBackgroundImagePicker(result: MethodChannel.Result) {
        pendingImagePickerResult?.success(null)
        pendingImagePickerResult = result
        try {
            val intent = if (Build.VERSION.SDK_INT >= 33) {
                Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                    type = "image/*"
                }
            } else {
                Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = "image/*"
                    addCategory(Intent.CATEGORY_OPENABLE)
                }
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, requestCodePickImage)
        } catch (_: Exception) {
            pendingImagePickerResult = null
            result.success(null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == requestCodePickImage) {
            val cb = pendingImagePickerResult
            pendingImagePickerResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                cb?.success(null)
                return
            }
            val uri = data.data!!
            videoExecutor.execute {
                val savedPath = copyAndResizePickedImage(uri)
                mainHandler.post { cb?.success(savedPath) }
            }
        }
    }

    private fun copyAndResizePickedImage(uri: Uri): String? {
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            contentResolver.openInputStream(uri)?.use { stream ->
                BitmapFactory.decodeStream(stream, null, bounds)
            }
            val maxDim = 1600
            var sampleSize = 1
            while ((bounds.outWidth / sampleSize) > maxDim * 2 || (bounds.outHeight / sampleSize) > maxDim * 2) {
                sampleSize *= 2
            }
            val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val decoded = contentResolver.openInputStream(uri)?.use { stream ->
                BitmapFactory.decodeStream(stream, null, decodeOpts)
            } ?: return null

            val scale = minOf(1.0f, maxDim.toFloat() / maxOf(decoded.width, decoded.height, 1).toFloat())
            val finalBitmap = if (scale < 0.99f) {
                val w = maxOf(1, (decoded.width * scale).toInt())
                val h = maxOf(1, (decoded.height * scale).toInt())
                Bitmap.createScaledBitmap(decoded, w, h, true).also {
                    if (it !== decoded) decoded.recycle()
                }
            } else {
                decoded
            }

            val shareDir = prepareSharedMediaDir()
            val outFile = File(shareDir, "picked_share_bg_${System.currentTimeMillis()}.jpg")
            FileOutputStream(outFile).use { fos ->
                finalBitmap.compress(Bitmap.CompressFormat.JPEG, 88, fos)
            }
            finalBitmap.recycle()
            outFile.absolutePath
        } catch (_: Exception) {
            null
        }
    }

    private fun prepareSharedMediaDir(): File {
        val dir = File(cacheDir, "shared_media")
        if (!dir.exists()) dir.mkdirs()
        val cutoff = System.currentTimeMillis() - 60L * 60L * 1000L
        dir.listFiles()?.forEach { f ->
            if (f.lastModified() < cutoff) {
                f.delete()
            }
        }
        return dir
    }

    private fun shareMediaFileViaProvider(
        srcPath: String,
        targetFileName: String,
        mimeType: String,
        caption: String?
    ): Boolean {
        return try {
            val srcFile = File(srcPath)
            if (!srcFile.exists()) return false
            val shareDir = prepareSharedMediaDir()
            val outFile = File(shareDir, targetFileName)
            srcFile.copyTo(outFile, overwrite = true)
            launchShareIntentForFile(outFile, mimeType, caption)
        } catch (_: Exception) {
            false
        }
    }

    private fun launchShareIntentForFile(
        file: File,
        mimeType: String,
        caption: String?
    ): Boolean {
        return try {
            val authority = "$packageName.fileprovider"
            val uri = FileProvider.getUriForFile(this, authority, file)
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                if (!caption.isNullOrBlank()) {
                    putExtra(Intent.EXTRA_TEXT, caption)
                }
                clipData = ClipData.newRawUri(file.name, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(sendIntent, null).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun scheduleAndroidKhatmaReminder(title: String, body: String, delaySeconds: Int) {
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(this, KhatmaReminderReceiver::class.java).apply {
                putExtra("title", title)
                putExtra("body", body)
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pi = PendingIntent.getBroadcast(this, 2401, intent, flags)
            val triggerAt = System.currentTimeMillis() + (delaySeconds.toLong() * 1000L)
            am.setInexactRepeating(
                AlarmManager.RTC_WAKEUP,
                triggerAt,
                AlarmManager.INTERVAL_DAY,
                pi
            )
        } catch (_: Exception) {}
    }

    private fun cancelAndroidKhatmaReminder() {
        try {
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(this, KhatmaReminderReceiver::class.java)
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pi = PendingIntent.getBroadcast(this, 2401, intent, flags)
            am.cancel(pi)
        } catch (_: Exception) {}
    }

    private fun stopActivePlayback() {
        try {
            mediaPlayer?.let {
                if (it.isPlaying) {
                    it.stop()
                }
                it.release()
            }
        } catch (_: Exception) {}
        mediaPlayer = null
        tts?.stop()
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale("ar")
            tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) {
                    val finishedId = currentPlaybackId
                    mainHandler.post {
                        audioChannel?.invokeMethod(
                            "onPlaybackCompleted",
                            mapOf("playbackId" to finishedId, "success" to true)
                        )
                    }
                }
                override fun onError(utteranceId: String?) {
                    val finishedId = currentPlaybackId
                    mainHandler.post {
                        audioChannel?.invokeMethod(
                            "onPlaybackCompleted",
                            mapOf("playbackId" to finishedId, "success" to false)
                        )
                    }
                }
            })
            ttsReady = true
        }
    }

    override fun onDestroy() {
        videoCancelled.set(true)
        videoExecutor.shutdownNow()
        stopActivePlayback()
        tts?.shutdown()
        super.onDestroy()
    }
}
