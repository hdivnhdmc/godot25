package com.fxnl.launcher

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.StatFs
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class DeviceInfoProvider(private val context: Context) {

    fun collect(gameRootDir: File): JSONObject {
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am.getMemoryInfo(memInfo)

        val totalRamMb = memInfo.totalMem / (1024L * 1024L)
        val availRamMb = memInfo.availMem / (1024L * 1024L)

        val stat = StatFs(gameRootDir.absolutePath)
        val freeStorageMb = (stat.availableBlocksLong * stat.blockSizeLong) / (1024L * 1024L)
        val totalStorageMb = (stat.blockCountLong * stat.blockSizeLong) / (1024L * 1024L)

        val abis = JSONArray()
        Build.SUPPORTED_ABIS.forEach { abis.put(it) }

        val recommendedRamMb = when {
            totalRamMb >= 12288 -> 4096
            totalRamMb >= 8192 -> 3072
            totalRamMb >= 6144 -> 2048
            totalRamMb >= 4096 -> 1536
            else -> 1024
        }

        val maxSafeRamMb = (totalRamMb * 0.55).toInt().coerceAtLeast(1024)

        return JSONObject().apply {
            put("device_model", "${Build.MANUFACTURER} ${Build.MODEL}")
            put("android_version", Build.VERSION.RELEASE)
            put("sdk_int", Build.VERSION.SDK_INT)
            put("primary_abi", Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown")
            put("supported_abis", abis)
            put("cpu_cores", Runtime.getRuntime().availableProcessors())
            put("total_ram_mb", totalRamMb)
            put("available_ram_mb", availRamMb)
            put("low_memory", memInfo.lowMemory)
            put("recommended_ram_mb", recommendedRamMb)
            put("max_safe_ram_mb", maxSafeRamMb)
            put("free_storage_mb", freeStorageMb)
            put("total_storage_mb", totalStorageMb)
            put("game_root_path", gameRootDir.absolutePath)
        }
    }
}
