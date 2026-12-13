package com.fxnl.launcher

import org.json.JSONObject
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.util.UUID
import java.util.concurrent.Executors

class MinecraftLaunchEngine(
    private val storage: StorageManagerNative,
    private val javaManager: JavaRuntimeManagerNative,
    private val authManager: MicrosoftAuthManager
) {
    private val executor = Executors.newSingleThreadExecutor()
    @Volatile private var currentProcess: Process? = null
    @Volatile private var state: String = "IDLE"
    @Volatile private var lastError: String = ""
    @Volatile private var activeVersion: String = ""

    fun launch(config: JSONObject): Pair<Boolean, String> {
        val versionId = config.optString("version_id")
        val ramMb = config.optInt("ram_mb", 2048).coerceIn(512, 8192)
        val renderer = config.optString("renderer", "gl4es")
        val width = config.optInt("width", 1280)
        val height = config.optInt("height", 720)
        val accountType = config.optString("account_type", "msa")

        if (versionId.isEmpty()) {
            return fail("INVALID_VERSION", "No Minecraft version selected")
        }

        val versionDir = File(storage.versionsDir, versionId)
        val versionJar = File(versionDir, "$versionId.jar")
        val versionJsonFile = File(versionDir, "$versionId.json")
        if (!versionJar.exists() || !versionJsonFile.exists()) {
            return fail("MISSING_GAME_FILES", "Minecraft $versionId is not installed (missing jar or json)")
        }

        val username: String
        val uuid: String
        val accessToken: String
        val mcUserType: String

        if (accountType == "offline") {
            val offName = config.optString("offline_username", "").trim()
            if (offName.length < 3 || offName.length > 16) {
                return fail("INVALID_OFFLINE_USERNAME", "Offline username must be 3-16 characters")
            }
            username = offName
            uuid = config.optString("offline_uuid", UUID.nameUUIDFromBytes("OfflinePlayer:$offName".toByteArray()).toString())
            accessToken = "0"
            mcUserType = "legacy"
        } else {
            val account = authManager.getActiveAccountPublic()
                ?: return fail("NOT_AUTHENTICATED", "Sign in with a licensed Microsoft account or select an Offline Profile")
            if (account.optBoolean("expired", true)) {
                return fail("SESSION_EXPIRED", "Microsoft/Minecraft session expired; please sign in again")
            }
            accessToken = authManager.getActiveAccessToken()
                ?: return fail("MISSING_TOKEN", "Access token unavailable; re-authenticate required")
            username = account.getString("username")
            uuid = account.getString("uuid")
            mcUserType = "msa"
        }

        val runtimeDir = javaManager.getSelectedRuntimePath()
            ?: return fail("MISSING_JAVA_RUNTIME", "No valid Java runtime selected")

        val javaBin = File(runtimeDir, "bin/java")
        val libJvm = javaManager.findLibJvm(runtimeDir)
        if (!javaBin.exists() || libJvm == null) {
            return fail("INVALID_JAVA_RUNTIME", "Selected Java runtime is incomplete (missing bin/java or libjvm.so)")
        }

        val rendererLib = File(runtimeDir.parentFile, "renderers/$renderer/libgl4es.so")
        if (!rendererLib.exists()) {
            return fail(
                "MISSING_RENDERER_BRIDGE",
                "Android OpenGL-to-GLES bridge ($renderer) not found at ${rendererLib.absolutePath}. " +
                    "Install the native runtime/renderer bundle before launching."
            )
        }

        state = "PREPARING_GAME"
        activeVersion = versionId
        lastError = ""

        val classpath = buildClasspath(versionJsonFile, versionJar)
        val mainClass = JSONObject(versionJsonFile.readText()).optString("mainClass", "net.minecraft.client.main.Main")

        val cmd = mutableListOf(
            javaBin.absolutePath,
            "-Xms512M",
            "-Xmx${ramMb}M",
            "-Djava.library.path=${storage.nativesDir.absolutePath}",
            "-Dorg.lwjgl.opengl.libname=${rendererLib.absolutePath}",
            "-cp", classpath,
            mainClass,
            "--username", username,
            "--uuid", uuid,
            "--accessToken", accessToken,
            "--userType", mcUserType,
            "--version", versionId,
            "--gameDir", storage.rootDir.absolutePath,
            "--assetsDir", storage.assetsDir.absolutePath,
            "--width", width.toString(),
            "--height", height.toString()
        )

        state = "LAUNCHING"
        DiagnosticLogger.info("LaunchEngine", "Starting JVM process for Minecraft $versionId (${ramMb}MB, $renderer, $mcUserType)")

        executor.submit {
            try {
                val pb = ProcessBuilder(cmd)
                pb.directory(storage.rootDir)
                pb.redirectErrorStream(true)
                pb.environment()["LD_LIBRARY_PATH"] = "${runtimeDir.absolutePath}/lib/aarch64:${rendererLib.parent}"
                pb.environment()["LIBGL_ES"] = "3"
                val proc = pb.start()
                currentProcess = proc
                state = "GAME_RUNNING"

                BufferedReader(InputStreamReader(proc.inputStream)).use { reader ->
                    var line: String?
                    while (reader.readLine().also { line = it } != null) {
                        DiagnosticLogger.info("MC_STDOUT", line ?: "")
                    }
                }
                val exitCode = proc.waitFor()
                state = if (exitCode == 0) "GAME_CLOSED" else "LAUNCH_FAILED"
                if (exitCode != 0) {
                    lastError = "Minecraft exited with non-zero code $exitCode"
                    DiagnosticLogger.error("LaunchEngine", lastError)
                } else {
                    DiagnosticLogger.info("LaunchEngine", "Minecraft exited cleanly (code 0)")
                }
            } catch (e: Exception) {
                state = "LAUNCH_FAILED"
                lastError = e.message ?: "Failed to start JVM process"
                DiagnosticLogger.error("LaunchEngine", "Process execution failed", e)
            } finally {
                currentProcess = null
            }
        }

        return true to "Minecraft $versionId launch sequence started"
    }

    fun stop(): Boolean {
        val proc = currentProcess ?: return false
        proc.destroy()
        currentProcess = null
        state = "GAME_CLOSED"
        DiagnosticLogger.warn("LaunchEngine", "Stopped running Minecraft process")
        return true
    }

    fun getStatus(): JSONObject {
        return JSONObject().apply {
            put("state", state)
            put("version_id", activeVersion)
            put("running", currentProcess?.isAlive == true)
            put("last_error", lastError)
        }
    }

    private fun buildClasspath(versionJsonFile: File, versionJar: File): String {
        val entries = mutableListOf<String>()
        val json = JSONObject(versionJsonFile.readText())
        val libs = json.optJSONArray("libraries")
        if (libs != null) {
            for (i in 0 until libs.length()) {
                val path = libs.getJSONObject(i)
                    .optJSONObject("downloads")
                    ?.optJSONObject("artifact")
                    ?.optString("path", "") ?: ""
                if (path.isNotEmpty()) {
                    val file = File(storage.librariesDir, path)
                    if (file.exists()) entries.add(file.absolutePath)
                }
            }
        }
        entries.add(versionJar.absolutePath)
        return entries.joinToString(File.pathSeparator)
    }

    private fun fail(code: String, msg: String): Pair<Boolean, String> {
        state = "LAUNCH_FAILED"
        lastError = "$code: $msg"
        DiagnosticLogger.error("LaunchEngine", lastError)
        return false to msg
    }
}
