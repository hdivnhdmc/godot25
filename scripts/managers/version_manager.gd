extends Node
## Manages Minecraft: Java Edition versions via live Mojang Piston Meta manifest.

var versions: Array[MinecraftVersion] = []
var installed_ids: Array = []
var _progress_timer: Timer = null
var _gd_install_active: bool = false
var _gd_install_version: String = ""
var _gd_active_jar_task: DownloadTask = null


func _ready() -> void:
	_progress_timer = Timer.new()
	_progress_timer.wait_time = 0.5
	_progress_timer.timeout.connect(_poll_native_install_progress)
	add_child(_progress_timer)
	EventBus.download_queue_updated.connect(_on_download_queue_updated)


func refresh_installed() -> void:
	var res := AndroidBridge.get_installed_versions()
	installed_ids.clear()
	if res.get("ok", false) and typeof(res.get("data")) == TYPE_ARRAY:
		for item in res["data"]:
			installed_ids.append(str(item.get("id", "")))
	AppState.installed_versions = installed_ids.duplicate()
	for v in versions:
		v.installed = installed_ids.has(v.id)
	EventBus.installed_versions_updated.emit(installed_ids)


func fetch_official_manifest() -> void:
	AppState.append_log("INFO", "VersionManager", "Fetching official Mojang version_manifest_v2.json...")
	MojangApiService.fetch_manifest(self, func(ok: bool, data: Dictionary, err: String) -> void:
		if not ok:
			ErrorHandler.report("MANIFEST_FETCH_FAILED", "Version Manifest Unavailable", err, "Check internet connection and tap Refresh.")
			return
		versions.clear()
		for raw_v in data.get("versions", []):
			versions.append(MinecraftVersion.from_manifest_dict(raw_v, installed_ids))
		AppState.available_versions = versions
		if AppState.selected_version_id.is_empty():
			var latest_release: String = str(data.get("latest", {}).get("release", ""))
			if not latest_release.is_empty():
				select_version(latest_release)
		AppState.append_log("INFO", "VersionManager", "Loaded %d official Minecraft versions" % versions.size())
		EventBus.version_manifest_updated.emit(versions)
	)


func select_version(version_id: String) -> void:
	AppState.selected_version_id = version_id
	SettingsManager.set_value("general", "default_version", version_id)
	EventBus.version_selected.emit(version_id)


func install_version(v: MinecraftVersion) -> void:
	var free_mb: int = int(AppState.device_info.get("free_storage_mb", 0))
	if free_mb > 0 and free_mb < 600:
		ErrorHandler.report("INSUFFICIENT_STORAGE", "Insufficient Storage", "At least 600 MB free space is recommended to install Minecraft %s." % v.id, "Free device storage or clear launcher cache.")
		return

	if AndroidBridge.has_native_plugin():
		var res := AndroidBridge.install_minecraft_version(v.id, v.url)
		if res.get("ok", false):
			_progress_timer.start()
	else:
		_start_gdscript_install(v)


func _start_gdscript_install(v: MinecraftVersion) -> void:
	if _gd_install_active:
		ErrorHandler.report("INSTALL_BUSY", "Installation In Progress", "Already downloading Minecraft %s." % _gd_install_version, "Wait or cancel the current download.")
		return
	_gd_install_active = true
	_gd_install_version = v.id
	EventBus.installation_progress_updated.emit({
		"version_id": v.id,
		"installing": true,
		"stage": "FETCHING_METADATA",
		"completed_files": 0,
		"total_files": 2,
		"progress_percent": 10.0
	})

	var req := HTTPRequest.new()
	req.timeout = 20.0
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if not _gd_install_active:
			return
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_gd_install_active = false
			ErrorHandler.report("METADATA_ERROR", "Download Failed", "Failed to fetch %s.json (HTTP %d)" % [v.id, code], "Check internet and retry.")
			EventBus.installation_progress_updated.emit({"version_id": v.id, "installing": false, "stage": "FAILED", "progress_percent": 0.0})
			return

		var ver_dir := ProjectSettings.globalize_path("user://fxnl_minecraft/versions/%s" % v.id)
		DirAccess.make_dir_recursive_absolute(ver_dir)
		var json_text := body.get_string_from_utf8()
		var jf := FileAccess.open("%s/%s.json" % [ver_dir, v.id], FileAccess.WRITE)
		if jf:
			jf.store_string(json_text)
			jf.close()

		var parsed = JSON.parse_string(json_text)
		var client_dl: Dictionary = parsed.get("downloads", {}).get("client", {}) if typeof(parsed) == TYPE_DICTIONARY else {}
		var client_url := str(client_dl.get("url", ""))
		var client_sha1 := str(client_dl.get("sha1", ""))
		if client_url.is_empty():
			_gd_install_active = false
			ErrorHandler.report("INVALID_METADATA", "Invalid Version JSON", "No client JAR URL found in %s.json" % v.id, "Try another version.")
			return

		var jar_target := "%s/%s.jar" % [ver_dir, v.id]
		_gd_active_jar_task = DownloadManager.enqueue("%s.jar" % v.id, client_url, jar_target, client_sha1)
		EventBus.installation_progress_updated.emit({
			"version_id": v.id,
			"installing": true,
			"stage": "DOWNLOADING_CLIENT_JAR",
			"completed_files": 1,
			"total_files": 2,
			"progress_percent": 35.0
		})
	)
	req.request(v.url)


func _on_download_queue_updated(_tasks: Array) -> void:
	if not _gd_install_active or _gd_active_jar_task == null:
		return
	var t := _gd_active_jar_task
	if t.status == "DOWNLOADING":
		var pct := 35.0
		if t.total_bytes > 0:
			pct = 35.0 + (float(t.downloaded_bytes) / float(t.total_bytes)) * 65.0
		EventBus.installation_progress_updated.emit({
			"version_id": _gd_install_version,
			"installing": true,
			"stage": "DOWNLOADING_CLIENT_JAR",
			"completed_files": 1,
			"total_files": 2,
			"progress_percent": pct
		})
	elif t.status == "COMPLETED":
		_gd_install_active = false
		_gd_active_jar_task = null
		refresh_installed()
		EventBus.installation_progress_updated.emit({
			"version_id": _gd_install_version,
			"installing": false,
			"stage": "COMPLETED",
			"completed_files": 2,
			"total_files": 2,
			"progress_percent": 100.0
		})
	elif t.status in ["FAILED", "CANCELLED"]:
		_gd_install_active = false
		_gd_active_jar_task = null
		EventBus.installation_progress_updated.emit({
			"version_id": _gd_install_version,
			"installing": false,
			"stage": t.status,
			"completed_files": 1,
			"total_files": 2,
			"progress_percent": 0.0
		})


func cancel_installation() -> void:
	if AndroidBridge.has_native_plugin():
		AndroidBridge.cancel_installation()
		_progress_timer.stop()
	else:
		_gd_install_active = false
		if _gd_active_jar_task != null:
			DownloadManager.cancel_task(_gd_active_jar_task.id)
			_gd_active_jar_task = null


func delete_version(version_id: String) -> bool:
	var root := str(AppState.device_info.get("game_root_path", ProjectSettings.globalize_path("user://fxnl_minecraft")))
	var dir_path := "%s/versions/%s" % [root, version_id]
	if not DirAccess.dir_exists_absolute(dir_path):
		return false
	_remove_dir_recursive(dir_path)
	refresh_installed()
	AppState.append_log("INFO", "VersionManager", "Deleted installed version %s" % version_id)
	return true


func _poll_native_install_progress() -> void:
	var res := AndroidBridge.get_installation_progress()
	if res.get("ok", false):
		var prog: Dictionary = res.get("data", {})
		EventBus.installation_progress_updated.emit(prog)
		if not bool(prog.get("installing", false)):
			_progress_timer.stop()
			refresh_installed()


func filter_versions(category: String, search_text: String = "") -> Array[MinecraftVersion]:
	var out: Array[MinecraftVersion] = []
	var q := search_text.strip_edges().to_lower()
	for v in versions:
		var cat_ok := false
		match category:
			"Release": cat_ok = (v.type == "release")
			"Snapshot": cat_ok = (v.type == "snapshot")
			"Historical": cat_ok = (v.type in ["old_beta", "old_alpha"])
			"Installed": cat_ok = v.installed
			"Recent": cat_ok = AppState.recent_versions.has(v.id)
			_: cat_ok = true
		if not cat_ok:
			continue
		if not q.is_empty() and not v.id.to_lower().contains(q):
			continue
		out.append(v)
	return out


func _remove_dir_recursive(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	var item := da.get_next()
	while item != "":
		if item != "." and item != "..":
			var full := "%s/%s" % [path, item]
			if da.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		item = da.get_next()
	DirAccess.remove_absolute(path)
