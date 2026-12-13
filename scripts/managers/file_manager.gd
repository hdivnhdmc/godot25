extends Node
## Manages launcher-owned directories and storage usage reporting.


func get_directories_summary() -> Dictionary:
	var root := str(AppState.device_info.get("game_root_path", ProjectSettings.globalize_path("user://fxnl_minecraft")))
	var dirs := {
		"Game Root": root,
		"Versions": "%s/versions" % root,
		"Assets": "%s/assets" % root,
		"Libraries": "%s/libraries" % root,
		"Mods": "%s/mods" % root,
		"Resource Packs": "%s/resourcepacks" % root,
		"Shader Packs": "%s/shaderpacks" % root,
		"Logs": "%s/logs" % root,
		"Runtimes": "%s/runtimes" % root
	}
	var out := {}
	for label in dirs.keys():
		var p: String = dirs[label]
		DirAccess.make_dir_recursive_absolute(p)
		out[label] = {
			"path": p,
			"size_bytes": _dir_size(p)
		}
	return out


func clear_cache() -> int:
	var root := str(AppState.device_info.get("game_root_path", ProjectSettings.globalize_path("user://fxnl_minecraft")))
	var cache_dir := "%s/cache" % root
	var freed := _dir_size(cache_dir)
	var da := DirAccess.open(cache_dir)
	if da:
		da.list_dir_begin()
		var item := da.get_next()
		while item != "":
			if item != "." and item != "..":
				DirAccess.remove_absolute("%s/%s" % [cache_dir, item])
			item = da.get_next()
	return freed


func _dir_size(path: String) -> int:
	var total := 0
	var da := DirAccess.open(path)
	if da == null:
		return 0
	da.list_dir_begin()
	var item := da.get_next()
	while item != "":
		if item != "." and item != "..":
			var full := "%s/%s" % [path, item]
			if da.current_is_dir():
				total += _dir_size(full)
			else:
				var f := FileAccess.open(full, FileAccess.READ)
				if f:
					total += f.get_length()
					f.close()
		item = da.get_next()
	return total
