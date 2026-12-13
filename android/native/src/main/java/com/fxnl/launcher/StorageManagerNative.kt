package com.fxnl.launcher

import android.content.Context
import org.json.JSONObject
import java.io.File

class StorageManagerNative(private val context: Context) {
    val rootDir: File by lazy {
        File(context.getExternalFilesDir(null) ?: context.filesDir, "fxnl_minecraft")
    }
    val versionsDir: File get() = File(rootDir, "versions")
    val assetsDir: File get() = File(rootDir, "assets")
    val librariesDir: File get() = File(rootDir, "libraries")
    val modsDir: File get() = File(rootDir, "mods")
    val resourcePacksDir: File get() = File(rootDir, "resourcepacks")
    val shaderPacksDir: File get() = File(rootDir, "shaderpacks")
    val logsDir: File get() = File(rootDir, "logs")
    val runtimesDir: File get() = File(rootDir, "runtimes")
    val nativesDir: File get() = File(rootDir, "natives")
    val cacheDir: File get() = File(rootDir, "cache")

    fun ensureDirectoryTree(): Boolean {
        val dirs = listOf(
            rootDir, versionsDir, assetsDir, librariesDir,
            modsDir, resourcePacksDir, shaderPacksDir,
            logsDir, runtimesDir, nativesDir, cacheDir
        )
        return dirs.all { it.exists() || it.mkdirs() }
    }

    fun getDirectorySummary(): JSONObject {
        val map = mapOf(
            "root" to rootDir,
            "versions" to versionsDir,
            "assets" to assetsDir,
            "libraries" to librariesDir,
            "mods" to modsDir,
            "resourcepacks" to resourcePacksDir,
            "shaderpacks" to shaderPacksDir,
            "logs" to logsDir,
            "runtimes" to runtimesDir
        )
        val result = JSONObject()
        for ((key, dir) in map) {
            val item = JSONObject()
            item.put("path", dir.absolutePath)
            item.put("exists", dir.exists())
            item.put("size_bytes", computeDirSize(dir))
            item.put("file_count", dir.listFiles()?.size ?: 0)
            result.put(key, item)
        }
        return result
    }

    private fun computeDirSize(file: File): Long {
        if (!file.exists()) return 0L
        if (file.isFile) return file.length()
        var total = 0L
        file.listFiles()?.forEach { total += computeDirSize(it) }
        return total
    }
}
