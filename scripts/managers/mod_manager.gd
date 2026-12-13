extends Node
## Manages mod loaders (Fabric, Forge, NeoForge, Quilt) and installed mod JARs.

var installed_mods: Array[ModEntry] = []
var loader_versions_cache: Dictionary = {}


func get_mods_dir() -> String:
	var root := str(AppState.device_info.get("game_root_path", ProjectSettings.globalize_path("user://fxnl_minecraft")))
	return "%s/mods" % root


func scan_installed_mods() -> void:
	installed_mods.clear()
	var dir_path := get_mods_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)
	var da := DirAccess.open(dir_path)
	if da == null:
		EventBus.mods_updated.emit(installed_mods)
		return

	var seen_names := {}
	da.list_dir_begin()
	var f := da.get_next()
	while f != "":
		if not da.current_is_dir() and (f.ends_with(".jar") or f.ends_with(".jar.disabled")):
			var m := ModEntry.new()
			m.file_name = f
			m.enabled = f.ends_with(".jar")
			m.file_path = "%s/%s" % [dir_path, f]
			m.display_name = f.replace(".jar.disabled", "").replace(".jar", "")
			var base_key := m.display_name.split("-")[0].to_lower()
			if seen_names.has(base_key):
				m.warnings.append("Possible duplicate mod: '%s'" % base_key)
			seen_names[base_key] = true
			installed_mods.append(m)
		f = da.get_next()
	EventBus.mods_updated.emit(installed_mods)


func toggle_mod(mod_entry: ModEntry) -> bool:
	var new_path := ""
	if mod_entry.enabled:
		new_path = mod_entry.file_path + ".disabled"
	else:
		new_path = mod_entry.file_path.trim_suffix(".disabled")
	var err := DirAccess.rename_absolute(mod_entry.file_path, new_path)
	if err == OK:
		scan_installed_mods()
		return true
	return false


func remove_mod(mod_entry: ModEntry) -> bool:
	var err := DirAccess.remove_absolute(mod_entry.file_path)
	if err == OK:
		scan_installed_mods()
		return true
	return false


func fetch_loader_versions(loader_name: String, mc_version: String, callback: Callable) -> void:
	match loader_name:
		"Fabric":
			LoaderApiService.fetch_fabric_loaders(self, mc_version, func(ok: bool, data, err: String) -> void:
				if not ok or typeof(data) != TYPE_ARRAY:
					callback.call(false, [], err if not err.is_empty() else "Fabric does not support %s" % mc_version)
					return
				var out: Array = []
				for item in data:
					out.append(str(item.get("loader", {}).get("version", "")))
				callback.call(true, out, "")
			)
		"Quilt":
			LoaderApiService.fetch_quilt_loaders(self, mc_version, func(ok: bool, data, err: String) -> void:
				if not ok or typeof(data) != TYPE_ARRAY:
					callback.call(false, [], err if not err.is_empty() else "Quilt does not support %s" % mc_version)
					return
				var out: Array = []
				for item in data:
					out.append(str(item.get("loader", {}).get("version", "")))
				callback.call(true, out, "")
			)
		"Forge":
			LoaderApiService.fetch_forge_promos(self, func(ok: bool, data, err: String) -> void:
				if not ok or typeof(data) != TYPE_DICTIONARY:
					callback.call(false, [], err)
					return
				var promos: Dictionary = data.get("promos", {})
				var out: Array = []
				for k in promos.keys():
					if str(k).begins_with(mc_version + "-"):
						out.append("%s (%s)" % [str(promos[k]), str(k)])
				if out.is_empty():
					callback.call(false, [], "No Forge builds listed for %s" % mc_version)
				else:
					callback.call(true, out, "")
			)
		"NeoForge":
			LoaderApiService.fetch_neoforge_versions(self, func(ok: bool, data, err: String) -> void:
				if not ok or typeof(data) != TYPE_DICTIONARY:
					callback.call(false, [], err)
					return
				var vers: Array = data.get("versions", [])
				var prefix := mc_version.substr(2) + "." if mc_version.begins_with("1.") else ""
				var out: Array = []
				for v in vers:
					if prefix.is_empty() or str(v).begins_with(prefix):
						out.append(str(v))
				out.reverse()
				if out.is_empty():
					callback.call(false, [], "NeoForge only supports 1.20.1+ (none found for %s)" % mc_version)
				else:
					callback.call(true, out.slice(0, 20), "")
			)
