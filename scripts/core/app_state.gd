extends Node
## Central reactive application state for FXNL Minecraft Launcher.

const APP_NAME := "FXNL Minecraft Launcher"
const APP_VERSION := "1.0.0"
const DEVELOPER := "Mohsen"

var is_android: bool = OS.get_name() == "Android"
var is_initialized: bool = false
var current_section: String = "home"

var device_info: Dictionary = {}
var selected_version_id: String = ""
var selected_java_runtime_id: String = ""
var active_account: Dictionary = {}
var launch_state: String = "READY_TO_PLAY"
var last_launch_error: String = ""

var installed_versions: Array = []
var available_versions: Array = []
var recent_versions: Array = []
var java_runtimes: Array = []
var diagnostic_logs: Array[String] = []


func append_log(level: String, source: String, message: String) -> void:
	var ts := Time.get_datetime_string_from_system(false, true)
	var line := "[%s] [%s] [%s] %s" % [ts, level, source, message]
	diagnostic_logs.append(line)
	if diagnostic_logs.size() > 1500:
		diagnostic_logs.remove_at(0)
	EventBus.log_entry_added.emit(line)
