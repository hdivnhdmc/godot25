extends VBoxContainer
## Logs & Diagnostics screen: device metadata, live log stream, search, copy, and export.

var _search: LineEdit
var _log_view: TextEdit
var _info_lbl: Label


func _ready() -> void:
	_build_ui()
	_refresh_logs()
	EventBus.log_entry_added.connect(func(_l) -> void: _refresh_logs())


func _build_ui() -> void:
	var title := Label.new()
	title.text = "Logs & Diagnostics"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)

	var sys_card := PanelContainer.new()
	sys_card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style())
	add_child(sys_card)

	_info_lbl = Label.new()
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info_lbl.text = "App: %s v%s | Godot: %s | Android: %s | ABI: %s | MC: %s | Java: %s | Renderer: %s | Last Error: %s" % [
		AppState.APP_NAME,
		AppState.APP_VERSION,
		Engine.get_version_info().get("string", "4.x"),
		str(AppState.device_info.get("android_version", OS.get_name())),
		str(AppState.device_info.get("primary_abi", Engine.get_architecture_name())),
		AppState.selected_version_id if not AppState.selected_version_id.is_empty() else "None",
		AppState.selected_java_runtime_id if not AppState.selected_java_runtime_id.is_empty() else "None",
		str(SettingsManager.get_value("graphics", "renderer", "gl4es")),
		AppState.last_launch_error if not AppState.last_launch_error.is_empty() else "None"
	]
	sys_card.add_child(_info_lbl)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	add_child(toolbar)

	_search = LineEdit.new()
	_search.placeholder_text = "Filter logs..."
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t) -> void: _refresh_logs())
	toolbar.add_child(_search)

	var copy_b := Button.new()
	copy_b.text = "Copy Logs"
	copy_b.pressed.connect(func() -> void: DisplayServer.clipboard_set(_log_view.text))
	toolbar.add_child(copy_b)

	var exp_b := Button.new()
	exp_b.text = "Export .log"
	exp_b.pressed.connect(_export_logs)
	toolbar.add_child(exp_b)

	var clr_b := Button.new()
	clr_b.text = "Clear"
	clr_b.pressed.connect(func() -> void:
		AppState.diagnostic_logs.clear()
		_refresh_logs()
	)
	toolbar.add_child(clr_b)

	_log_view = TextEdit.new()
	_log_view.editable = false
	_log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_log_view)


func _refresh_logs() -> void:
	var native_res := AndroidBridge.get_diagnostic_logs()
	var lines: Array = native_res.get("data", AppState.diagnostic_logs) if native_res.get("ok", false) else AppState.diagnostic_logs
	var q := _search.text.strip_edges().to_lower()
	var filtered: PackedStringArray = []
	for line in lines:
		var s := str(line)
		if q.is_empty() or s.to_lower().contains(q):
			filtered.append(s)
	_log_view.text = "\n".join(filtered)
	_log_view.scroll_vertical = _log_view.get_line_count()


func _export_logs() -> void:
	var path := ProjectSettings.globalize_path("user://fxnl_diagnostics_export.log")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(_info_lbl.text + "\n\n" + _log_view.text)
		f.close()
		AppState.append_log("INFO", "Diagnostics", "Exported logs to %s" % path)
