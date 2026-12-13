extends Node
## Persistent launcher settings using ConfigFile in user://fxnl_settings.cfg.

const SETTINGS_PATH := "user://fxnl_settings.cfg"

var data: Dictionary = {
	"general": {
		"language": "en",
		"theme": "fxnl_dark",
		"startup_view": "home",
		"default_version": "",
		"ui_scale": 1.0
	},
	"java": {
		"selected_runtime_id": "",
		"jvm_args": "-XX:+UseG1GC -XX:+UnlockExperimentalVMOptions"
	},
	"graphics": {
		"preset": "Balanced",
		"renderer": "gl4es",
		"resolution_width": 1280,
		"resolution_height": 720,
		"resolution_scale": 1.0,
		"quality": "Fancy",
		"vsync": true,
		"fps_limit": 60,
		"fullscreen": true
	},
	"memory": {
		"allocation_mb": 2048
	},
	"downloads": {
		"max_concurrency": 3,
		"auto_retry": true,
		"max_retries": 3,
		"notifications": true
	},
	"storage": {
		"custom_game_dir": ""
	},
	"advanced": {
		"diagnostic_mode": false,
		"debug_logs": true
	}
}


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		save_settings()
		return
	for section in data.keys():
		if cfg.has_section(section):
			for key in data[section].keys():
				if cfg.has_section_key(section, key):
					data[section][key] = cfg.get_value(section, key)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for section in data.keys():
		for key in data[section].keys():
			cfg.set_value(section, key, data[section][key])
	cfg.save(SETTINGS_PATH)
	EventBus.settings_changed.emit("all")


func get_value(section: String, key: String, default_val = null):
	return data.get(section, {}).get(key, default_val)


func set_value(section: String, key: String, val) -> void:
	if not data.has(section):
		data[section] = {}
	data[section][key] = val
	save_settings()


func apply_graphics_preset(preset_name: String) -> void:
	match preset_name:
		"Low":
			data["graphics"]["preset"] = "Low"
			data["graphics"]["resolution_scale"] = 0.65
			data["graphics"]["quality"] = "Fast"
			data["graphics"]["fps_limit"] = 30
			data["graphics"]["vsync"] = false
		"Balanced":
			data["graphics"]["preset"] = "Balanced"
			data["graphics"]["resolution_scale"] = 0.85
			data["graphics"]["quality"] = "Fancy"
			data["graphics"]["fps_limit"] = 60
			data["graphics"]["vsync"] = true
		"High":
			data["graphics"]["preset"] = "High"
			data["graphics"]["resolution_scale"] = 1.0
			data["graphics"]["quality"] = "Fabulous"
			data["graphics"]["fps_limit"] = 120
			data["graphics"]["vsync"] = false
		_:
			data["graphics"]["preset"] = "Custom"
	save_settings()


func restore_defaults() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	data["memory"]["allocation_mb"] = int(AppState.device_info.get("recommended_ram_mb", 2048))
	apply_graphics_preset("Balanced")
	save_settings()
