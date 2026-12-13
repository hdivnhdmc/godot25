extends Node
## Manages Java runtime discovery, compatibility validation, and Adoptium runtime downloads.

var runtimes: Array[JavaRuntimeInfo] = []
var compatibility_matrix: Dictionary = {}


func _ready() -> void:
	_load_matrix()


func _load_matrix() -> void:
	var f := FileAccess.open("res://data/java_compatibility_matrix.json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			compatibility_matrix = parsed


func refresh_runtimes() -> void:
	runtimes.clear()
	if not AndroidBridge.has_native_plugin():
		EventBus.java_runtimes_updated.emit(runtimes)
		return
	var res := AndroidBridge.get_java_runtimes()
	if res.get("ok", false) and typeof(res.get("data")) == TYPE_ARRAY:
		for item in res["data"]:
			var r := JavaRuntimeInfo.from_dict(item)
			runtimes.append(r)
			if r.selected:
				AppState.selected_java_runtime_id = r.id
	AppState.java_runtimes = runtimes
	EventBus.java_runtimes_updated.emit(runtimes)


func select_runtime(runtime_id: String) -> bool:
	var res := AndroidBridge.select_java_runtime(runtime_id)
	if res.get("ok", false):
		AppState.selected_java_runtime_id = runtime_id
		SettingsManager.set_value("java", "selected_runtime_id", runtime_id)
		refresh_runtimes()
		EventBus.java_runtime_selected.emit(runtime_id)
		return true
	return false


func required_java_for_mc(mc_version: String) -> int:
	if mc_version.is_empty():
		return 21
	for rule in compatibility_matrix.get("rules", []):
		var min_v: String = str(rule.get("min_mc", "1.0"))
		var max_v: String = str(rule.get("max_mc", "99.99"))
		if FormatUtils.compare_semver(mc_version, min_v) >= 0 and FormatUtils.compare_semver(mc_version, max_v) <= 0:
			return int(rule.get("required_java", 17))
	return 21


func check_compatibility(mc_version: String, runtime: JavaRuntimeInfo) -> Dictionary:
	var req_java := required_java_for_mc(mc_version)
	if runtime == null or runtime.major_version == 0:
		return {
			"compatible": false,
			"required_java": req_java,
			"message": "No valid Java runtime selected. Minecraft %s requires Java %d." % [mc_version, req_java]
		}
	if runtime.major_version < req_java:
		return {
			"compatible": false,
			"required_java": req_java,
			"message": "Incompatible: %s is Java %d, but Minecraft %s requires Java %d." % [runtime.name, runtime.major_version, mc_version, req_java]
		}
	if mc_version.begins_with("1.16") and runtime.major_version > 11:
		return {
			"compatible": false,
			"required_java": 8,
			"message": "Warning: Legacy Minecraft %s is designed for Java 8 (selected Java %d may crash Forge/Nashorn mods)." % [mc_version, runtime.major_version]
		}
	return {
		"compatible": true,
		"required_java": req_java,
		"message": "Compatible: Java %d meets Minecraft %s requirements." % [runtime.major_version, mc_version]
	}


func download_recommended_runtime(rec: Dictionary) -> void:
	var id: String = str(rec.get("id", "temurin"))
	var url: String = str(rec.get("source_url", ""))
	if url.is_empty():
		return
	var root := str(AppState.device_info.get("game_root_path", ProjectSettings.globalize_path("user://fxnl_minecraft")))
	var target := "%s/runtimes/%s.tar.gz" % [root, id]
	DownloadManager.enqueue("%s.tar.gz" % id, url, target)
	AppState.append_log("INFO", "JavaRuntimeManager", "Queued legitimate Adoptium runtime download: %s" % id)
