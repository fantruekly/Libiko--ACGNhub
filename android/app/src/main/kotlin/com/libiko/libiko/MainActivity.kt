package com.libiko.libiko

import android.os.Build
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var playbackWindowChannel: MethodChannel? = null
    private var playbackImmersive = false
    private var previousLegacyFlags: Int? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        playbackWindowChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "libiko/playback_window",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method != "setImmersive") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val enabled = call.arguments as? Boolean
                if (enabled == null) {
                    result.error("invalid_argument", "Expected an immersive mode boolean", null)
                    return@setMethodCallHandler
                }
                playbackImmersive = enabled
                updatePlaybackSystemBars()
                result.success(null)
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        playbackWindowChannel?.setMethodCallHandler(null)
        playbackWindowChannel = null
        if (playbackImmersive) {
            playbackImmersive = false
            updatePlaybackSystemBars()
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onPostResume() {
        super.onPostResume()
        if (playbackImmersive) updatePlaybackSystemBars()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && playbackImmersive) updatePlaybackSystemBars()
    }

    @Suppress("DEPRECATION")
    private fun updatePlaybackSystemBars() {
        // Immersive playback works with Android's enforced edge-to-edge layout.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bars = WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars()
            window.insetsController?.apply {
                if (playbackImmersive) {
                    systemBarsBehavior =
                        WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                    hide(bars)
                } else {
                    systemBarsBehavior = WindowInsetsController.BEHAVIOR_DEFAULT
                    show(bars)
                }
            }
            return
        }

        val decor = window.decorView
        val flags = decor.systemUiVisibility
        val playbackFlags = View.SYSTEM_UI_FLAG_FULLSCREEN or
            View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
            View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
        if (playbackImmersive) {
            if (previousLegacyFlags == null) previousLegacyFlags = flags and playbackFlags
            decor.systemUiVisibility = flags or playbackFlags
        } else {
            val restore = previousLegacyFlags ?: return
            decor.systemUiVisibility = (flags and playbackFlags.inv()) or restore
            previousLegacyFlags = null
        }
    }
}
