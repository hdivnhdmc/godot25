extends Node
## Orchestrates full Minecraft Java Edition launch verification and native execution.

var _status_timer: Timer = null


func _ready() -> void:
	_status_timer = Timer.new()
	_status_timer.wait_time = 1.0
	_status_timer.timeout.connect(_poll_launch_status)
	add_child(_status_timer)


func start_launch() -> void:
	if AppState.launch_state == LaunchState.GAME_RUNNING:
		stop_launch()
		return

	_set_state(LaunchState.CHECKING_FILES, "Verifying selected Minecraft version and files...")
	var ver_id := AppState.selected_version_id
	if ver_id.is_empty():
		_fail("NO_VERSION", "No Minecraft version selected.", "Select or install a version in Versions.")
		return
	if not AppState.installed_versions.has(ver_id):
		_fail("NOT_INSTALLED", "Minecraft %s is not installed locally." % ver_id, "Install %s in the Versions tab first." % ver_id)
		return

	if not AccountManager.is_authenticated():
		_fail("NOT_AUTHENTICATED", "No active account.", "Sign in with Microsoft or create an Offline Profile in Accounts.")
		return

	_set_state(LaunchState.PREPARING_JAVA, "Validating Java runtime compatibility...")
	var selected_rt: JavaRuntimeInfo = null
	for r in JavaRuntimeManager.runtimes:
		if r.id == AppState.selected_java_runtime_id:
			selected_rt = r
			break
	var compat := JavaRuntimeManager.check_compatibility(ver_id, selected_rt)
	if not bool(compat.get("compatible", false)):
		_fail("INCOMPATIBLE_JAVA", str(compat.get("message", "Incompatible Java runtime")), "Select or install Java %d in Java Runtimes." % int(compat.get("required_java", 21)))
		return

	_set_state(LaunchState.PREPARING_GAME, "Configuring renderer and memory allocation...")
	var config := {
		"version_id": ver_id,
		"ram_mb": int(SettingsManager.get_value("memory", "allocation_mb", 2048)),
		"renderer": str(SettingsManager.get_value("graphics", "renderer", "gl4es")),
		"width": int(SettingsManager.get_value("graphics", "resolution_width", 1280)),
		"height": int(SettingsManager.get_value("graphics", "resolution_height", 720)),
		"account_type": "offline" if AccountManager.is_offline() else "msa",
		"offline_username": AccountManager.get_username() if AccountManager.is_offline() else "",
		"offline_uuid": str(AppState.active_account.get("uuid", "")) if AccountManager.is_offline() else ""
	}

	_set_state(LaunchState.LAUNCHING, "Invoking Android native launch engine...")
	var res := AndroidBridge.launch_minecraft(config)
	if not res.get("ok", false):
		_fail(str(res.get("error_code", "LAUNCH_FAILED")), str(res.get("error_message", "Launch failed")), "Review Diagnostics & Logs for missing native runtime or renderer components.")
		return

	_status_timer.start()


func stop_launch() -> void:
	AndroidBridge.stop_minecraft()
	_status_timer.stop()
	_set_state(LaunchState.GAME_CLOSED, "Game process stopped by user.")


func _poll_launch_status() -> void:
	var res := AndroidBridge.get_launch_status()
	if not res.get("ok", false):
		_status_timer.stop()
		return
	var data: Dictionary = res.get("data", {})
	var st: String = str(data.get("state", "IDLE"))
	match st:
		"GAME_RUNNING":
			_set_state(LaunchState.GAME_RUNNING, "Minecraft %s is running." % str(data.get("version_id", "")))
		"GAME_CLOSED":
			_status_timer.stop()
			_set_state(LaunchState.GAME_CLOSED, "Minecraft exited cleanly.")
		"LAUNCH_FAILED":
			_status_timer.stop()
			_fail("PROCESS_CRASHED", str(data.get("last_error", "Minecraft crashed")), "Check Logs & Diagnostics.")


func _set_state(state: String, details: String) -> void:
	AppState.launch_state = state
	AppState.append_log("INFO", "LaunchManager", "%s — %s" % [state, details])
	EventBus.launch_state_changed.emit(state, details)


func _fail(code: String, message: String, recovery: String) -> void:
	AppState.last_launch_error = message
	AppState.launch_state = LaunchState.LAUNCH_FAILED
	ErrorHandler.report(code, "Launch Failed", message, recovery)
	EventBus.launch_state_changed.emit(LaunchState.LAUNCH_FAILED, message)
