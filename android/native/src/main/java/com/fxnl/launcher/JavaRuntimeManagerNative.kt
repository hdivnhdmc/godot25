package com.fxnl.launcher

import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class JavaRuntimeManagerNative(private val storage: StorageManagerNative) {

    private var selectedRuntimeId: String = ""

    fun discoverRuntimes(): JSONArray {
        val list = JSONArray()
        val runtimesRoot = storage.runtimesDir
        if (!runtimesRoot.exists()) return list

        runtimesRoot.listFiles()?.filter { it.isDirectory }?.forEach { dir ->
            val javaBin = File(dir, "bin/java")
            val releaseFile = File(dir, "release")
            val libJvm = findLibJvm(dir)
            val isValid = javaBin.exists() && libJvm != null

            var javaVersion = "unknown"
            var majorVersion = 0
            var arch = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"

            if (releaseFile.exists()) {
                val props = parseReleaseFile(releaseFile)
                javaVersion = props["JAVA_VERSION"] ?: "unknown"
                majorVersion = parseMajorVersion(javaVersion)
                arch = props["OS_ARCH"] ?: arch
            }

            val item = JSONObject().apply {
                put("id", dir.name)
                put("name", "Java $majorVersion (${dir.name})")
                put("java_version", javaVersion)
                put("major_version", majorVersion)
                put("architecture", arch)
                put("path", dir.absolutePath)
                put("has_java_bin", javaBin.exists())
                put("has_libjvm", libJvm != null)
                put("status", if (isValid) "READY" else "INCOMPLETE")
                put("selected", dir.name == selectedRuntimeId)
            }
            list.put(item)
        }
        return list
    }

    fun selectRuntime(runtimeId: String): Pair<Boolean, String> {
        val dir = File(storage.runtimesDir, runtimeId)
        if (!dir.exists() || !dir.isDirectory) {
            return false to "Runtime directory not found: $runtimeId"
        }
        val libJvm = findLibJvm(dir)
        val javaBin = File(dir, "bin/java")
        if (!javaBin.exists() && libJvm == null) {
            return false to "Runtime '$runtimeId' is missing bin/java and libjvm.so"
        }
        selectedRuntimeId = runtimeId
        DiagnosticLogger.info("JavaRuntime", "Selected Java runtime: $runtimeId")
        return true to dir.absolutePath
    }

    fun getSelectedRuntimePath(): File? {
        if (selectedRuntimeId.isEmpty()) return null
        val dir = File(storage.runtimesDir, selectedRuntimeId)
        return if (dir.exists()) dir else null
    }

    fun getSelectedRuntimeId(): String = selectedRuntimeId

    fun findLibJvm(runtimeDir: File): File? {
        val candidates = listOf(
            File(runtimeDir, "lib/aarch64/server/libjvm.so"),
            File(runtimeDir, "lib/server/libjvm.so"),
            File(runtimeDir, "jre/lib/aarch64/server/libjvm.so"),
            File(runtimeDir, "lib/arm64/server/libjvm.so")
        )
        return candidates.firstOrNull { it.exists() }
    }

    private fun parseReleaseFile(file: File): Map<String, String> {
        val map = mutableMapOf<String, String>()
        file.readLines().forEach { line ->
            val idx = line.indexOf('=')
            if (idx > 0) {
                val k = line.substring(0, idx).trim()
                val v = line.substring(idx + 1).trim().trim('"')
                map[k] = v
            }
        }
        return map
    }

    private fun parseMajorVersion(version: String): Int {
        val clean = version.trim('"')
        return if (clean.startsWith("1.")) {
            clean.removePrefix("1.").substringBefore('.').toIntOrNull() ?: 8
        } else {
            clean.substringBefore('.').substringBefore('_').toIntOrNull() ?: 0
        }
    }
}
