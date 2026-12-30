package com.example

import android.content.pm.ActivityInfo
import android.os.Bundle
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import org.godotengine.godot.GodotActivity

class MainActivity : GodotActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        applyImmersiveLandscape()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            applyImmersiveLandscape()
        }
    }

    override fun getCommandLine(): MutableList<String> {
        // Renderer choice saved by the in-game settings (user://rendering_method.txt).
        // Default is GL Compatibility: the safe first launch on any device.
        val choice = try {
            java.io.File(filesDir, "rendering_method.txt").readText().trim()
        } catch (e: Exception) {
            ""
        }
        return if (choice == "mobile") {
            mutableListOf("--rendering-method", "mobile", "--rendering-driver", "vulkan")
        } else {
            mutableListOf("--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3")
        }
    }

    private fun applyImmersiveLandscape() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.systemBarsBehavior =
            WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(WindowInsetsCompat.Type.systemBars())
    }
}
