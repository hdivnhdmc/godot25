extends Control
## Initializes AndroidBridge, device info, installed versions, and transitions to Main Dashboard.

@onready var status_label: Label = $CenterBox/Subtitle
@onready var progress_bar: ProgressBar = $CenterBox/ProgressBar


func _ready() -> void:
	_boot_sequence()


func _boot_sequence() -> void:
	progress_bar.value = 20
	status_label.text = "Connecting to Android native layer..."
	await get_tree().process_frame

	var init_res := AndroidBridge.initialize_launcher()
	if not init_res.get("ok", false):
		status_label.text = "Initialization failed: %s" % str(init_res.get("error_message", "Unknown"))
		return

	var init_data: Dictionary = init_res.get("data", {})
	if init_data.has("active_account") and typeof(init_data["active_account"]) == TYPE_DICTIONARY:
		AppState.active_account = init_data["active_account"]

	progress_bar.value = 45
	status_label.text = "Reading device hardware & memory..."
	var dev_res := AndroidBridge.get_device_information()
	if dev_res.get("ok", false):
		AppState.device_info = dev_res.get("data", {})
		EventBus.device_info_updated.emit(AppState.device_info)

	progress_bar.value = 70
	status_label.text = "Scanning installed versions & Java runtimes..."
	VersionManager.refresh_installed()
	JavaRuntimeManager.refresh_runtimes()
	VersionManager.fetch_official_manifest()

	var default_ver := str(SettingsManager.get_value("general", "default_version", ""))
	if not default_ver.is_empty():
		AppState.selected_version_id = default_ver

	progress_bar.value = 100
	AppState.is_initialized = true
	EventBus.launcher_initialized.emit(true, init_data)
	await get_tree().create_timer(0.35).timeout
	get_tree().change_scene_to_file("res://scenes/main.tscn")
