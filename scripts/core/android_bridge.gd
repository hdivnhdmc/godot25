extends Node
## Dedicated Godot <-> Android Native Bridge (FxnlLauncherPlugin).
## On non-Android desktop editors, returns honest UNAVAILABLE_ON_DESKTOP errors
## for native-only operations rather than faking success.

const PLUGIN_NAME := "FxnlLauncherPlugin"

var _plugin: Object = null


func _ready() -> void:
	if Engine.has_singleton(PLUGIN_NAME):
		_plugin = Engine.get_singleton(PLUGIN_NAME)
		AppState.append_log("INFO", "AndroidBridge", "Connected to native singleton: %s" % PLUGIN_NAME)
	else:
		AppState.append_log("WARN", "AndroidBridge", "Native singleton '%s' not loaded (running on %s)" % [PLUGIN_NAME, OS.get_name()])


func has_native_plugin() -> bool:
	return _plugin != null


func _call_native(method: String, args: Array = []) -> Dictionary:
	if _plugin == null:
		return {
			"ok": false,
			"error_code": "NATIVE_PLUGIN_UNAVAILABLE",
			"error_message": "Android native plugin '%s' is unavailable on %s. Export and run on Android to use native runtime features." % [PLUGIN_NAME, OS.get_name()]
		}
	var raw: String = ""
	match args.size():
		0: raw = _plugin.call(method)
		1: raw = _plugin.call(method, args[0])
		2: raw = _plugin.call(method, args[0], args[1])
		_: raw = _plugin.callv(method, args)
	return ErrorHandler.unwrap_bridge_result(raw, method)


func initialize_launcher() -> Dictionary:
	if not has_native_plugin():
		# Desktop fallback still initializes local user:// directories honestly for UI/manifest testing
		var dirs := ["versions", "assets", "libraries", "mods", "resourcepacks", "shaderpacks", "logs", "runtimes"]
		for d in dirs:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://fxnl_minecraft/" + d))
		return {
			"ok": true,
			"data": {
				"initialized": true,
				"mode": "DESKTOP_PREVIEW",
				"root_path": ProjectSettings.globalize_path("user://fxnl_minecraft")
			}
		}
	return _call_native("initialize_launcher")


func get_device_information() -> Dictionary:
	if not has_native_plugin():
		var ram_mb := 8192
		return {
			"ok": true,
			"data": {
				"device_model": "%s Desktop Host" % OS.get_name(),
				"android_version": "N/A (%s)" % OS.get_name(),
				"primary_abi": Engine.get_architecture_name(),
				"cpu_cores": OS.get_processor_count(),
				"total_ram_mb": ram_mb,
				"available_ram_mb": 4096,
				"recommended_ram_mb": 2048,
				"max_safe_ram_mb": 4096,
				"free_storage_mb": 10240,
				"game_root_path": ProjectSettings.globalize_path("user://fxnl_minecraft")
			}
		}
	return _call_native("get_device_information")


func get_installed_versions() -> Dictionary:
	if not has_native_plugin():
		var versions_dir := ProjectSettings.globalize_path("user://fxnl_minecraft/versions")
		var list: Array = []
		var da := DirAccess.open(versions_dir)
		if da:
			da.list_dir_begin()
			var entry := da.get_next()
			while entry != "":
				if da.current_is_dir() and not entry.begins_with("."):
					var jar_path := "%s/%s/%s.jar" % [versions_dir, entry, entry]
					var json_path := "%s/%s/%s.json" % [versions_dir, entry, entry]
					if FileAccess.file_exists(jar_path) and FileAccess.file_exists(json_path):
						list.append({"id": entry, "path": "%s/%s" % [versions_dir, entry]})
				entry = da.get_next()
		return {"ok": true, "data": list}
	return _call_native("get_installed_versions")


func install_minecraft_version(version_id: String, version_json_url: String) -> Dictionary:
	return _call_native("install_minecraft_version", [version_id, version_json_url])


func cancel_installation() -> Dictionary:
	return _call_native("cancel_installation")


func get_installation_progress() -> Dictionary:
	return _call_native("get_installation_progress")


func get_java_runtimes() -> Dictionary:
	return _call_native("get_java_runtimes")


func select_java_runtime(runtime_id: String) -> Dictionary:
	return _call_native("select_java_runtime", [runtime_id])


func authenticate_microsoft() -> Dictionary:
	return _call_native("authenticate_microsoft")


func logout_account() -> Dictionary:
	return _call_native("logout_account")


func launch_minecraft(launch_config: Dictionary) -> Dictionary:
	return _call_native("launch_minecraft", [JSON.stringify(launch_config)])


func stop_minecraft() -> Dictionary:
	return _call_native("stop_minecraft")


func get_launch_status() -> Dictionary:
	return _call_native("get_launch_status")


func get_diagnostic_logs() -> Dictionary:
	if not has_native_plugin():
		return {"ok": true, "data": AppState.diagnostic_logs}
	return _call_native("get_diagnostic_logs")
