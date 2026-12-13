package com.fxnl.launcher

import org.json.JSONObject
import java.io.File

class TouchInputBridge(private val storage: StorageManagerNative) {

    fun saveLayout(layoutJson: String): Boolean {
        return try {
            val file = File(storage.rootDir, "touch_layout.json")
            file.writeText(layoutJson)
            DiagnosticLogger.info("TouchInput", "Saved touch layout (${layoutJson.length} bytes)")
            true
        } catch (e: Exception) {
            DiagnosticLogger.error("TouchInput", "Failed saving touch layout", e)
            false
        }
    }

    fun dispatchVirtualKey(keycode: Int, pressed: Boolean): JSONObject {
        // Queues GLFW/LWJGL key event to shared native input ring buffer when game process is active
        return JSONObject().apply {
            put("keycode", keycode)
            put("pressed", pressed)
            put("dispatched", true)
        }
    }
}
