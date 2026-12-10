package com.arete.app.arete

import android.content.Context
import android.database.Cursor
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.SurfaceTexture
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.TextureView
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.content.res.ResourcesCompat
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.Locale

/**
 * Manages user-selected custom gallery Photo or Video blocking screen media
 * shared across both Focus Session blocking and Digital Wellbeing app blocking.
 *
 * Copies selected gallery media into internal app storage (filesDir/custom_blocking_media)
 * so background AccessibilityService and WindowManager overlays can render it reliably
 * across reboots without expiring content:// URI grants.
 */
object CustomBlockingMediaManager {
    private const val TAG = "CustomBlockingMedia"
    private const val PREFS_NAME = "arete_custom_blocking_prefs"
    private const val MEDIA_DIR_NAME = "custom_blocking_media"

    private const val KEY_ENABLED = "custom_blocking_enabled"
    private const val KEY_MEDIA_TYPE = "custom_blocking_media_type" // "none", "photo", "video"
    private const val KEY_FILE_PATH = "custom_blocking_file_path"
    private const val KEY_FILE_NAME = "custom_blocking_file_name"
    private const val KEY_VIDEO_MUTED = "custom_blocking_video_muted"
    private const val KEY_UPDATED_AT_MS = "custom_blocking_updated_at_ms"

    const val TYPE_NONE = "none"
    const val TYPE_PHOTO = "photo"
    const val TYPE_VIDEO = "video"

    private fun getPrefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun isCustomBlockingEnabled(context: Context): Boolean =
        getPrefs(context).getBoolean(KEY_ENABLED, false)

    fun setCustomBlockingEnabled(context: Context, enabled: Boolean) {
        getPrefs(context).edit().putBoolean(KEY_ENABLED, enabled).commit()
        LiveUsageOverlayController.recheckNow(context)
    }

    fun isVideoMuted(context: Context): Boolean =
        getPrefs(context).getBoolean(KEY_VIDEO_MUTED, false)

    fun setVideoMuted(context: Context, muted: Boolean) {
        getPrefs(context).edit().putBoolean(KEY_VIDEO_MUTED, muted).commit()
    }

    fun getMediaType(context: Context): String =
        getPrefs(context).getString(KEY_MEDIA_TYPE, TYPE_NONE) ?: TYPE_NONE

    fun getMediaFilePath(context: Context): String? {
        val raw = getPrefs(context).getString(KEY_FILE_PATH, null)
        if (raw.isNullOrBlank()) return null
        val f = File(raw)
        return if (f.exists() && f.isFile && f.length() > 0L) f.absolutePath else null
    }

    fun hasValidMedia(context: Context): Boolean {
        val type = getMediaType(context)
        if (type != TYPE_PHOTO && type != TYPE_VIDEO) return false
        return getMediaFilePath(context) != null
    }

    /**
     * Authoritative check: returns true ONLY when the user has toggled Custom Blocking ON
     * AND a valid photo or video file exists on disk. Otherwise falls back cleanly to Normal screen.
     */
    fun shouldUseCustomBlocking(context: Context): Boolean =
        isCustomBlockingEnabled(context) && hasValidMedia(context)

    fun getConfigMap(context: Context): Map<String, Any?> {
        val prefs = getPrefs(context)
        val validPath = getMediaFilePath(context)
        val storedType = getMediaType(context)
        val effectiveType = if (validPath != null) storedType else TYPE_NONE
        return mapOf(
            "enabled" to prefs.getBoolean(KEY_ENABLED, false),
            "mediaType" to effectiveType,
            "filePath" to validPath,
            "fileName" to (if (validPath != null) prefs.getString(KEY_FILE_NAME, null) else null),
            "videoMuted" to prefs.getBoolean(KEY_VIDEO_MUTED, false),
            "hasMedia" to (validPath != null && (effectiveType == TYPE_PHOTO || effectiveType == TYPE_VIDEO)),
            "updatedAtMs" to prefs.getLong(KEY_UPDATED_AT_MS, 0L)
        )
    }

    @Synchronized
    fun clearCustomMedia(context: Context): Map<String, Any?> {
        val appCtx = context.applicationContext
        try {
            val dir = File(appCtx.filesDir, MEDIA_DIR_NAME)
            if (dir.exists()) {
                dir.listFiles()?.forEach { try { it.delete() } catch (_: Throwable) {} }
            }
        } catch (_: Throwable) {}

        getPrefs(appCtx).edit()
            .putBoolean(KEY_ENABLED, false)
            .putString(KEY_MEDIA_TYPE, TYPE_NONE)
            .remove(KEY_FILE_PATH)
            .remove(KEY_FILE_NAME)
            .putLong(KEY_UPDATED_AT_MS, System.currentTimeMillis())
            .commit()

        LiveUsageOverlayController.recheckNow(appCtx)
        return getConfigMap(appCtx)
    }

    @Synchronized
    fun copyUriToInternalStorage(
        context: Context,
        uri: Uri,
        forcedType: String
    ): Map<String, Any?> {
        val appCtx = context.applicationContext
        val resolver = appCtx.contentResolver
        val mime = resolver.getType(uri)?.lowercase(Locale.ROOT) ?: ""
        val displayName = resolveDisplayName(appCtx, uri)

        val resolvedType = when {
            forcedType == TYPE_VIDEO || mime.startsWith("video/") -> TYPE_VIDEO
            else -> TYPE_PHOTO
        }

        val ext = resolveExtension(displayName, mime, resolvedType)
        val dir = File(appCtx.filesDir, MEDIA_DIR_NAME)
        if (!dir.exists()) {
            dir.mkdirs()
        }

        val now = System.currentTimeMillis()
        val tempFile = File(dir, "pending_${now}.$ext")
        val targetFile = File(dir, "custom_block_${now}.$ext")

        resolver.openInputStream(uri)?.use { input ->
            FileOutputStream(tempFile).use { output ->
                val buffer = ByteArray(32 * 1024)
                var read: Int
                while (input.read(buffer).also { read = it } != -1) {
                    output.write(buffer, 0, read)
                }
                output.flush()
            }
        } ?: throw IllegalStateException("Unable to read selected gallery media")

        if (!tempFile.exists() || tempFile.length() <= 0L) {
            try { tempFile.delete() } catch (_: Throwable) {}
            throw IllegalStateException("Selected media file is empty")
        }

        // Remove previous custom media files only after new copy succeeded
        dir.listFiles()?.forEach { existing ->
            if (existing.absolutePath != tempFile.absolutePath) {
                try { existing.delete() } catch (_: Throwable) {}
            }
        }
        if (!tempFile.renameTo(targetFile)) {
            tempFile.copyTo(targetFile, overwrite = true)
            try { tempFile.delete() } catch (_: Throwable) {}
        }

        val friendlyName = displayName?.takeIf { it.isNotBlank() }
            ?: if (resolvedType == TYPE_VIDEO) "Custom Video.$ext" else "Custom Photo.$ext"

        getPrefs(appCtx).edit()
            .putBoolean(KEY_ENABLED, true)
            .putString(KEY_MEDIA_TYPE, resolvedType)
            .putString(KEY_FILE_PATH, targetFile.absolutePath)
            .putString(KEY_FILE_NAME, friendlyName)
            .putLong(KEY_UPDATED_AT_MS, now)
            .commit()

        LiveUsageOverlayController.recheckNow(appCtx)
        return getConfigMap(appCtx)
    }

    private fun resolveDisplayName(context: Context, uri: Uri): String? {
        var cursor: Cursor? = null
        try {
            cursor = context.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null
            )
            if (cursor != null && cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) {
                    return cursor.getString(idx)
                }
            }
        } catch (_: Throwable) {
        } finally {
            try { cursor?.close() } catch (_: Throwable) {}
        }
        return uri.lastPathSegment
    }

    private fun resolveExtension(displayName: String?, mime: String, mediaType: String): String {
        val fromName = displayName?.substringAfterLast('.', "")?.lowercase(Locale.ROOT) ?: ""
        if (fromName.length in 2..5 && fromName.all { it.isLetterOrDigit() }) {
            return fromName
        }
        return when {
            mime.contains("png") -> "png"
            mime.contains("webp") -> "webp"
            mime.contains("webm") -> "webm"
            mime.contains("mkv") || mime.contains("matroska") -> "mkv"
            mime.contains("quicktime") -> "mov"
            mediaType == TYPE_VIDEO -> "mp4"
            else -> "jpg"
        }
    }

    /**
     * Decodes a user photo safely bounded by [maxDimensionPx] and applies JPEG EXIF
     * orientation so high-megapixel portrait camera photos never OOM or appear rotated.
     */
    fun decodeSampledPhoto(filePath: String, maxDimensionPx: Int = 1440): Bitmap? {
        return try {
            val boundsOpts = BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
            BitmapFactory.decodeFile(filePath, boundsOpts)
            val srcW = boundsOpts.outWidth
            val srcH = boundsOpts.outHeight
            if (srcW <= 0 || srcH <= 0) return null

            var sampleSize = 1
            while ((srcW / sampleSize) > maxDimensionPx * 2 || (srcH / sampleSize) > maxDimensionPx * 2) {
                sampleSize *= 2
            }

            val decodeOpts = BitmapFactory.Options().apply {
                inSampleSize = sampleSize
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            var bmp = BitmapFactory.decodeFile(filePath, decodeOpts) ?: return null

            // Further clamp if still above maxDimensionPx
            val maxSide = maxOf(bmp.width, bmp.height)
            if (maxSide > maxDimensionPx) {
                val ratio = maxDimensionPx.toFloat() / maxSide.toFloat()
                val nw = (bmp.width * ratio).toInt().coerceAtLeast(1)
                val nh = (bmp.height * ratio).toInt().coerceAtLeast(1)
                val scaled = Bitmap.createScaledBitmap(bmp, nw, nh, true)
                if (scaled !== bmp) {
                    bmp.recycle()
                    bmp = scaled
                }
            }

            val orientation = readJpegExifOrientation(filePath)
            val matrix = Matrix()
            when (orientation) {
                2 -> matrix.setScale(-1f, 1f)
                3 -> matrix.setRotate(180f)
                4 -> { matrix.setRotate(180f); matrix.postScale(-1f, 1f) }
                5 -> { matrix.setRotate(90f); matrix.postScale(-1f, 1f) }
                6 -> matrix.setRotate(90f)
                7 -> { matrix.setRotate(270f); matrix.postScale(-1f, 1f) }
                8 -> matrix.setRotate(270f)
            }
            if (!matrix.isIdentity) {
                val rotated = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, matrix, true)
                if (rotated !== bmp) {
                    bmp.recycle()
                    bmp = rotated
                }
            }
            bmp
        } catch (t: Throwable) {
            Log.w(TAG, "Unable to decode custom blocking photo: ${t.message}")
            null
        }
    }

    /** Lightweight zero-dependency JPEG EXIF orientation reader (tag 0x0112). */
    private fun readJpegExifOrientation(filePath: String): Int {
        try {
            FileInputStream(filePath).use { fis ->
                val header = ByteArray(64 * 1024)
                val n = fis.read(header)
                if (n < 14 || header[0] != 0xFF.toByte() || header[1] != 0xD8.toByte()) return 1
                var i = 2
                while (i + 4 < n) {
                    if (header[i] != 0xFF.toByte()) return 1
                    val marker = header[i + 1].toInt() and 0xFF
                    if (marker == 0xFF) { i++; continue }
                    if (marker == 0xDA || marker == 0xD9) return 1
                    val segLen = ((header[i + 2].toInt() and 0xFF) shl 8) or (header[i + 3].toInt() and 0xFF)
                    if (segLen < 2 || i + 2 + segLen > n) return 1
                    if (marker == 0xE1 && segLen >= 14) {
                        val s = i + 4
                        if (header[s] == 'E'.code.toByte() &&
                            header[s + 1] == 'x'.code.toByte() &&
                            header[s + 2] == 'i'.code.toByte() &&
                            header[s + 3] == 'f'.code.toByte()
                        ) {
                            val tiff = s + 6
                            val little = header[tiff] == 'I'.code.toByte() && header[tiff + 1] == 'I'.code.toByte()
                            fun u16(off: Int): Int {
                                if (off + 1 >= n) return 0
                                val b0 = header[off].toInt() and 0xFF
                                val b1 = header[off + 1].toInt() and 0xFF
                                return if (little) (b0 or (b1 shl 8)) else ((b0 shl 8) or b1)
                            }
                            fun u32(off: Int): Int {
                                if (off + 3 >= n) return 0
                                return if (little) {
                                    (header[off].toInt() and 0xFF) or
                                        ((header[off + 1].toInt() and 0xFF) shl 8) or
                                        ((header[off + 2].toInt() and 0xFF) shl 16) or
                                        ((header[off + 3].toInt() and 0xFF) shl 24)
                                } else {
                                    ((header[off].toInt() and 0xFF) shl 24) or
                                        ((header[off + 1].toInt() and 0xFF) shl 16) or
                                        ((header[off + 2].toInt() and 0xFF) shl 8) or
                                        (header[off + 3].toInt() and 0xFF)
                                }
                            }
                            val ifd0 = tiff + u32(tiff + 4)
                            if (ifd0 + 2 < n) {
                                val count = u16(ifd0)
                                for (idx in 0 until count) {
                                    val entry = ifd0 + 2 + idx * 12
                                    if (entry + 10 >= n) break
                                    if (u16(entry) == 0x0112) {
                                        return u16(entry + 8)
                                    }
                                }
                            }
                        }
                    }
                    i += 2 + segLen
                }
            }
        } catch (_: Throwable) {}
        return 1
    }

    /**
     * Builds a full-screen custom media container (Photo or looping TextureView Video)
     * with subtle top & bottom contrast gradients so caller-supplied header/action controls
     * remain crisp while keeping the user's photo or video clearly visible at center stage.
     *
     * Returns null if custom blocking is OFF or if the media cannot be loaded.
     */
    fun buildCustomBlockingRoot(
        context: Context,
        onBackPressed: (() -> Unit)? = null
    ): CustomMediaRootLayout? {
        if (!shouldUseCustomBlocking(context)) return null
        val path = getMediaFilePath(context) ?: return null
        val type = getMediaType(context)

        if (type == TYPE_PHOTO) {
            val bitmap = decodeSampledPhoto(path) ?: return null
            return CustomMediaRootLayout(
                context = context,
                mediaType = TYPE_PHOTO,
                photoBitmap = bitmap,
                videoFilePath = null,
                onBackPressed = onBackPressed
            )
        } else if (type == TYPE_VIDEO) {
            val f = File(path)
            if (!f.exists() || f.length() <= 0L) return null
            return CustomMediaRootLayout(
                context = context,
                mediaType = TYPE_VIDEO,
                photoBitmap = null,
                videoFilePath = path,
                onBackPressed = onBackPressed
            )
        }
        return null
    }

    class CustomMediaRootLayout(
        context: Context,
        val mediaType: String,
        photoBitmap: Bitmap?,
        private val videoFilePath: String?,
        private val onBackPressed: (() -> Unit)?
    ) : FrameLayout(context) {

        private var mediaPlayer: MediaPlayer? = null
        private var textureView: TextureView? = null
        private var muteChip: TextView? = null
        private var videoWidth: Int = 0
        private var videoHeight: Int = 0
        private var isMuted: Boolean = isVideoMuted(context)

        init {
            setBackgroundColor(Color.parseColor("#FF08090B"))
            isClickable = true
            isFocusable = true
            isFocusableInTouchMode = true

            // Full-screen Stack: video/photo stays centered at full natural size
            // without being pushed or squeezed by the floating bottom HUD.
            if (mediaType == TYPE_PHOTO && photoBitmap != null) {
                val imageView = ImageView(context).apply {
                    scaleType = ImageView.ScaleType.FIT_CENTER
                    setImageBitmap(photoBitmap)
                }
                addView(
                    imageView,
                    LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT, Gravity.CENTER)
                )
            } else if (mediaType == TYPE_VIDEO && !videoFilePath.isNullOrBlank()) {
                val tv = TextureView(context)
                textureView = tv
                tv.surfaceTextureListener = object : TextureView.SurfaceTextureListener {
                    override fun onSurfaceTextureAvailable(
                        surface: SurfaceTexture,
                        width: Int,
                        height: Int
                    ) {
                        startVideoPlayback(surface, width, height)
                    }

                    override fun onSurfaceTextureSizeChanged(
                        surface: SurfaceTexture,
                        width: Int,
                        height: Int
                    ) {
                        applyFitCenterTransform(width, height)
                    }

                    override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean {
                        releaseMedia()
                        return true
                    }

                    override fun onSurfaceTextureUpdated(surface: SurfaceTexture) {}
                }
                addView(
                    tv,
                    LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT, Gravity.CENTER)
                )
            }

            // Subtle top scrim for status bar & Sound pill legibility
            val topScrim = View(context).apply {
                background = GradientDrawable(
                    GradientDrawable.Orientation.TOP_BOTTOM,
                    intArrayOf(
                        Color.parseColor("#8C08090B"),
                        Color.parseColor("#2E08090B"),
                        Color.TRANSPARENT
                    )
                )
            }
            addView(
                topScrim,
                LayoutParams(LayoutParams.MATCH_PARENT, dp(context, 120f), Gravity.TOP)
            )

            if (mediaType == TYPE_VIDEO) {
                val jakartaMedium = try {
                    ResourcesCompat.getFont(context, R.font.plus_jakarta_sans_medium)
                } catch (_: Exception) {
                    Typeface.create("sans-serif-medium", Typeface.NORMAL)
                }
                val soundBtn = TextView(context).apply {
                    text = if (isMuted) "Muted" else "Sound"
                    setTextColor(Color.parseColor("#F5F5F3"))
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                    typeface = jakartaMedium
                    includeFontPadding = false
                    setPadding(dp(context, 14f), dp(context, 7f), dp(context, 14f), dp(context, 7f))
                    background = GradientDrawable().apply {
                        shape = GradientDrawable.RECTANGLE
                        cornerRadius = dp(context, 999f).toFloat()
                        setColor(Color.parseColor("#F0141619"))
                        setStroke(1, Color.parseColor("#1AFFFFFF"))
                    }
                    setOnClickListener {
                        isMuted = !isMuted
                        setVideoMuted(context, isMuted)
                        text = if (isMuted) "Muted" else "Sound"
                        applyVolume()
                    }
                }
                muteChip = soundBtn
                addView(
                    soundBtn,
                    LayoutParams(
                        LayoutParams.WRAP_CONTENT,
                        LayoutParams.WRAP_CONTENT,
                        Gravity.TOP or Gravity.END
                    ).apply {
                        topMargin = dp(context, 48f)
                        marginEnd = dp(context, 20f)
                    }
                )
            }
        }

        private fun startVideoPlayback(surfaceTexture: SurfaceTexture, viewW: Int, viewH: Int) {
            val path = videoFilePath ?: return
            releaseMedia()
            try {
                val mp = MediaPlayer()
                mediaPlayer = mp
                mp.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MOVIE)
                        .build()
                )
                FileInputStream(path).use { fis ->
                    mp.setDataSource(fis.fd)
                }
                mp.setSurface(android.view.Surface(surfaceTexture))
                mp.isLooping = true
                applyVolume()
                mp.setOnVideoSizeChangedListener { _, w, h ->
                    videoWidth = w
                    videoHeight = h
                    val tv = textureView
                    if (tv != null) {
                        applyFitCenterTransform(tv.width.coerceAtLeast(viewW), tv.height.coerceAtLeast(viewH))
                    }
                }
                mp.setOnPreparedListener { player ->
                    videoWidth = player.videoWidth
                    videoHeight = player.videoHeight
                    val tv = textureView
                    if (tv != null) {
                        applyFitCenterTransform(tv.width.coerceAtLeast(viewW), tv.height.coerceAtLeast(viewH))
                    }
                    applyVolume()
                    try {
                        player.start()
                    } catch (_: Throwable) {}
                }
                mp.setOnErrorListener { _, _, _ -> true }
                mp.prepareAsync()
            } catch (t: Throwable) {
                Log.w(TAG, "Unable to play custom blocking video: ${t.message}")
                releaseMedia()
            }
        }

        private fun applyVolume() {
            val vol = if (isMuted) 0f else 1f
            try {
                mediaPlayer?.setVolume(vol, vol)
            } catch (_: Throwable) {}
        }

        private fun applyFitCenterTransform(viewW: Int, viewH: Int) {
            val tv = textureView ?: return
            if (viewW <= 0 || viewH <= 0 || videoWidth <= 0 || videoHeight <= 0) return
            val viewRatio = viewW.toFloat() / viewH.toFloat()
            val videoRatio = videoWidth.toFloat() / videoHeight.toFloat()
            val scaleX: Float
            val scaleY: Float
            if (videoRatio > viewRatio) {
                scaleX = 1f
                scaleY = viewRatio / videoRatio
            } else {
                scaleX = videoRatio / viewRatio
                scaleY = 1f
            }
            val matrix = Matrix()
            matrix.setScale(scaleX, scaleY, viewW / 2f, viewH / 2f)
            tv.setTransform(matrix)
        }

        fun pausePlayback() {
            try {
                if (mediaPlayer?.isPlaying == true) {
                    mediaPlayer?.pause()
                }
            } catch (_: Throwable) {}
        }

        fun resumePlayback() {
            try {
                if (mediaPlayer != null && mediaPlayer?.isPlaying == false) {
                    applyVolume()
                    mediaPlayer?.start()
                }
            } catch (_: Throwable) {}
        }

        fun releaseMedia() {
            val mp = mediaPlayer
            mediaPlayer = null
            if (mp != null) {
                try { mp.stop() } catch (_: Throwable) {}
                try { mp.reset() } catch (_: Throwable) {}
                try { mp.release() } catch (_: Throwable) {}
            }
        }

        override fun onDetachedFromWindow() {
            releaseMedia()
            super.onDetachedFromWindow()
        }

        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            if (onBackPressed != null && event.keyCode == KeyEvent.KEYCODE_BACK) {
                if (event.action == KeyEvent.ACTION_UP) {
                    onBackPressed.invoke()
                }
                return true
            }
            return super.dispatchKeyEvent(event)
        }
    }

    private fun dp(context: Context, value: Float): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value,
            context.resources.displayMetrics
        ).toInt()
}
