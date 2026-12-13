extends Node
## Manages Java Edition Resource Packs and Shader Packs (.zip archives).
## Note: Java shaders (Iris/OptiFine GLSL) differ from Bedrock RenderDragon packs.


func get_pack_dir(pack_type: String) -> String:
	var root := str(AppState.device_info.get("game_root_path", ProjectSettings.globalize_path("user://fxnl_minecraft")))
	return "%s/%s" % [root, "resourcepacks" if pack_type == "resource" else "shaderpacks"]


func scan_packs(pack_type: String) -> Array:
	var dir_path := get_pack_dir(pack_type)
	DirAccess.make_dir_recursive_absolute(dir_path)
	var out: Array = []
	var da := DirAccess.open(dir_path)
	if da == null:
		EventBus.packs_updated.emit(pack_type, out)
		return out

	da.list_dir_begin()
	var item := da.get_next()
	while item != "":
		if item != "." and item != "..":
			var enabled := not item.ends_with(".disabled")
			var clean_name := item.trim_suffix(".disabled")
			if clean_name.ends_with(".zip") or da.current_is_dir():
				var full := "%s/%s" % [dir_path, item]
				var compat := _check_pack_compatibility(full, pack_type)
				out.append({
					"file_name": item,
					"display_name": clean_name.trim_suffix(".zip"),
					"path": full,
					"enabled": enabled,
					"compatible": compat.get("compatible", false),
					"compatibility_note": compat.get("note", "")
				})
		item = da.get_next()

	EventBus.packs_updated.emit(pack_type, out)
	return out


func import_pack(source_path: String, pack_type: String) -> bool:
	if not FileAccess.file_exists(source_path):
		return false
	var dest := "%s/%s" % [get_pack_dir(pack_type), source_path.get_file()]
	var err := DirAccess.copy_absolute(source_path, dest)
	if err == OK:
		scan_packs(pack_type)
		return true
	return false


func toggle_pack(pack: Dictionary, pack_type: String) -> bool:
	var path: String = str(pack.get("path", ""))
	var enabled: bool = bool(pack.get("enabled", true))
	var new_path := path + ".disabled" if enabled else path.trim_suffix(".disabled")
	if DirAccess.rename_absolute(path, new_path) == OK:
		scan_packs(pack_type)
		return true
	return false


func remove_pack(pack: Dictionary, pack_type: String) -> bool:
	var path: String = str(pack.get("path", ""))
	if DirAccess.remove_absolute(path) == OK:
		scan_packs(pack_type)
		return true
	return false


func _check_pack_compatibility(path: String, pack_type: String) -> Dictionary:
	if pack_type == "shader":
		var renderer: String = str(SettingsManager.get_value("graphics", "renderer", "gl4es"))
		if renderer == "gl4es":
			return {
				"compatible": false,
				"note": "Java GLSL shaders require Iris/OptiFine and an OpenGL 3.2+ backend (Zink/VirGL). GL4ES has limited shader support on Android."
			}
		return {
			"compatible": true,
			"note": "Java Edition shader pack (requires Iris or OptiFine mod). Bedrock .mcpack shaders are not compatible."
		}
	return {
		"compatible": true,
		"note": "Java Edition Resource Pack (check pack_format in pack.mcmeta)."
	}
