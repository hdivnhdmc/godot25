package com.fxnl.launcher

import android.content.Intent
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class FxnlLauncherPlugin(godot: Godot) : GodotPlugin(godot) {

    private lateinit var storage: StorageManagerNative
    private lateinit var deviceInfo: DeviceInfoProvider
    private lateinit var javaManager: JavaRuntimeManagerNative
    private lateinit var authManager: MicrosoftAuthManager
    private lateinit var installer: MinecraftInstallerNative
    private lateinit var launchEngine: MinecraftLaunchEngine
    private lateinit var touchBridge: TouchInputBridge
    private var initialized = false

    override fun getPluginName(): String = "FxnlLauncherPlugin"

    override fun onMainResume() {
        super.onMainResume()
        val intent = activity?.intent ?: return
        val data = intent.data ?: return
        if (initialized && data.scheme == "fxnl" && data.host == "auth") {
            intent.data = null
            Thread {
                authManager.handleRedirectCallback(data)
            }.start()
        }
    }

    @UsedByGodot
    fun initialize_launcher(): String {
        return try {
            val ctx = activity ?: return BridgeResult.error("NO_ACTIVITY", "Android Activity unavailable")
            storage = StorageManagerNative(ctx)
            if (!storage.ensureDirectoryTree()) {
                return BridgeResult.error("STORAGE_INIT_FAILED", "Failed to create launcher directories")
            }
            DiagnosticLogger.init(storage.logsDir)
            deviceInfo = DeviceInfoProvider(ctx)
            javaManager = JavaRuntimeManagerNative(storage)
            authManager = MicrosoftAuthManager(ctx)
            installer = MinecraftInstallerNative(storage)
            launchEngine = MinecraftLaunchEngine(storage, javaManager, authManager)
            touchBridge = TouchInputBridge(storage)
            initialized = true

            val payload = JSONObject().apply {
                put("initialized", true)
                put("directories", storage.getDirectorySummary())
                put("active_account", authManager.getActiveAccountPublic() ?: JSONObject.NULL)
            }
            BridgeResult.ok(payload)
        } catch (e: Exception) {
            BridgeResult.error("INIT_EXCEPTION", e.message ?: "Initialization error")
        }
    }

    @UsedByGodot
    fun get_device_information(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        return BridgeResult.ok(deviceInfo.collect(storage.rootDir))
    }

    @UsedByGodot
    fun get_installed_versions(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        val arr = JSONArray()
        storage.versionsDir.listFiles()?.filter { it.isDirectory }?.forEach { dir ->
            val jar = File(dir, "${dir.name}.jar")
            val json = File(dir, "${dir.name}.json")
            if (jar.exists() && json.exists()) {
                arr.put(JSONObject().apply {
                    put("id", dir.name)
                    put("jar_size_bytes", jar.length())
                    put("path", dir.absolutePath)
                })
            }
        }
        return BridgeResult.ok(arr)
    }

    @UsedByGodot
    fun install_minecraft_version(versionId: String, versionJsonUrl: String): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        val (ok, msg) = installer.startInstall(versionId, versionJsonUrl)
        return if (ok) BridgeResult.ok(JSONObject().put("message", msg))
        else BridgeResult.error("INSTALL_START_FAILED", msg)
    }

    @UsedByGodot
    fun cancel_installation(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        return BridgeResult.ok(JSONObject().put("cancelled", installer.cancel()))
    }

    @UsedByGodot
    fun get_installation_progress(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        return BridgeResult.ok(installer.getProgress())
    }

    @UsedByGodot
    fun get_java_runtimes(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        return BridgeResult.ok(javaManager.discoverRuntimes())
    }

    @UsedByGodot
    fun select_java_runtime(runtimeId: String): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        val (ok, msg) = javaManager.selectRuntime(runtimeId)
        return if (ok) BridgeResult.ok(JSONObject().put("selected_path", msg))
        else BridgeResult.error("RUNTIME_SELECT_FAILED", msg)
    }

    @UsedByGodot
    fun authenticate_microsoft(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        val res = authManager.startPkceBrowserFlow(activity)
        return if (res.optBoolean("started", false)) BridgeResult.ok(res)
        else BridgeResult.error("AUTH_START_FAILED", res.optString("error", "Failed to start OAuth flow"))
    }

    @UsedByGodot
    fun logout_account(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        return BridgeResult.ok(JSONObject().put("logged_out", authManager.logout()))
    }

    @UsedByGodot
    fun launch_minecraft(launchConfigJson: String): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        val config = try {
            JSONObject(launchConfigJson)
        } catch (e: Exception) {
            return BridgeResult.error("INVALID_CONFIG", "Malformed launch config JSON")
        }
        val (ok, msg) = launchEngine.launch(config)
        return if (ok) BridgeResult.ok(JSONObject().put("message", msg))
        else BridgeResult.error("LAUNCH_FAILED", msg)
    }

    @UsedByGodot
    fun stop_minecraft(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        val stopped = launchEngine.stop()
        return if (stopped) BridgeResult.ok(JSONObject().put("stopped", true))
        else BridgeResult.error("NOT_RUNNING", "No active Minecraft process to stop")
    }

    @UsedByGodot
    fun get_launch_status(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        return BridgeResult.ok(launchEngine.getStatus())
    }

    @UsedByGodot
    fun get_diagnostic_logs(): String {
        if (!initialized) return BridgeResult.error("NOT_INITIALIZED", "Call initialize_launcher() first")
        val arr = JSONArray()
        DiagnosticLogger.getLogs().forEach { arr.put(it) }
        return BridgeResult.ok(arr)
    }
}
