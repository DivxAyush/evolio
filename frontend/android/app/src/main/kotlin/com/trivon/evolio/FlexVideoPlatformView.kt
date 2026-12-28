package com.trivon.evolio

import android.content.Context
import android.graphics.SurfaceTexture
import android.media.MediaPlayer
import android.net.Uri
import android.view.Gravity
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File

class FlexVideoPlatformViewFactory(
    private val messenger: BinaryMessenger
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        @Suppress("UNCHECKED_CAST")
        val params = args as? Map<String, Any?> ?: emptyMap()
        return FlexVideoPlatformView(context, messenger, viewId, params)
    }
}

class FlexVideoPlatformView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    params: Map<String, Any?>
) : PlatformView, TextureView.SurfaceTextureListener {

    private val container = FrameLayout(context)
    private val textureView = TextureView(context)
    private val channel = MethodChannel(messenger, "com.trivon.evolio/video_preview_$viewId")
    private val videoPath: String = (params["videoPath"] as? String) ?: ""
    private var muted: Boolean = (params["muted"] as? Boolean) ?: false
    private var mediaPlayer: MediaPlayer? = null
    private var surface: Surface? = null
    private var videoWidth = 9
    private var videoHeight = 16
    @Volatile
    private var isDisposed = false

    init {
        textureView.surfaceTextureListener = this
        val lp = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT,
            Gravity.CENTER
        )
        container.addView(textureView, lp)
        container.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            applyCenterCropTransform()
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setMuted" -> {
                    muted = call.argument<Boolean>("muted") ?: false
                    val vol = if (muted) 0f else 1f
                    try {
                        mediaPlayer?.setVolume(vol, vol)
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "togglePlayPause" -> {
                    try {
                        val mp = mediaPlayer
                        if (mp != null) {
                            if (mp.isPlaying) {
                                mp.pause()
                                result.success(false)
                            } else {
                                mp.start()
                                result.success(true)
                            }
                        } else {
                            result.success(false)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun getView(): View = container

    override fun dispose() {
        isDisposed = true
        channel.setMethodCallHandler(null)
        releasePlayer()
    }

    override fun onSurfaceTextureAvailable(st: SurfaceTexture, width: Int, height: Int) {
        surface = Surface(st)
        startPlayback()
    }

    override fun onSurfaceTextureSizeChanged(st: SurfaceTexture, width: Int, height: Int) {
        applyCenterCropTransform()
    }

    override fun onSurfaceTextureDestroyed(st: SurfaceTexture): Boolean {
        releasePlayer()
        return true
    }

    override fun onSurfaceTextureUpdated(st: SurfaceTexture) {}

    private fun startPlayback() {
        val targetSurface = surface ?: return
        if (isDisposed || videoPath.isBlank() || !File(videoPath).exists()) return
        releasePlayerKeepSurface()
        try {
            val mp = MediaPlayer()
            mp.setDataSource(container.context, Uri.fromFile(File(videoPath)))
            mp.setSurface(targetSurface)
            mp.isLooping = true
            val vol = if (muted) 0f else 1f
            mp.setVolume(vol, vol)
            mp.setOnErrorListener { player, _, _ ->
                if (mediaPlayer === player) {
                    releasePlayerKeepSurface()
                }
                true
            }
            mp.setOnVideoSizeChangedListener { _, w, h ->
                if (isDisposed) return@setOnVideoSizeChangedListener
                if (w > 0 && h > 0) {
                    videoWidth = w
                    videoHeight = h
                    applyCenterCropTransform()
                }
            }
            mp.setOnPreparedListener {
                if (isDisposed || mediaPlayer !== it) {
                    try { it.release() } catch (_: Exception) {}
                    return@setOnPreparedListener
                }
                videoWidth = it.videoWidth.coerceAtLeast(1)
                videoHeight = it.videoHeight.coerceAtLeast(1)
                applyCenterCropTransform()
                try {
                    it.start()
                } catch (_: Exception) {}
            }
            mp.prepareAsync()
            mediaPlayer = mp
        } catch (_: Exception) {}
    }

    private fun applyCenterCropTransform() {
        val vw = textureView.width.toFloat()
        val vh = textureView.height.toFloat()
        if (vw <= 0f || vh <= 0f || videoWidth <= 0 || videoHeight <= 0) return

        val viewAspect = vw / vh
        val vidAspect = videoWidth.toFloat() / videoHeight.toFloat()
        var scaleX = 1f
        var scaleY = 1f
        if (vidAspect > viewAspect) {
            scaleX = vidAspect / viewAspect
        } else {
            scaleY = viewAspect / vidAspect
        }
        val matrix = android.graphics.Matrix()
        matrix.setScale(scaleX, scaleY, vw / 2f, vh / 2f)
        textureView.setTransform(matrix)
    }

    private fun releasePlayerKeepSurface() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {}
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {}
        mediaPlayer = null
    }

    private fun releasePlayer() {
        releasePlayerKeepSurface()
        try {
            surface?.release()
        } catch (_: Exception) {}
        surface = null
    }
}
