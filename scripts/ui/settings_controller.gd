extends VBoxContainer
## Unified Settings Screen: General, Java Runtimes, Graphics, Memory, Downloads, Storage, Advanced.

var _tabs: TabContainer


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	add_child(header)

	var title := Label.new()
	title.text = "Launcher Settings"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var reset_btn := Button.new()
	reset_btn.text = "Restore Defaults"
	reset_btn.custom_minimum_size = Vector2(150, 42)
	reset_btn.pressed.connect(func() -> void:
		SettingsManager.restore_defaults()
		get_tree().reload_current_scene()
	)
	header.add_child(reset_btn)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_tabs)

	_build_general_tab()
	_build_java_tab()
	_build_graphics_tab()
	_build_memory_tab()
	_build_downloads_tab()
	_build_storage_tab()
	_build_advanced_tab()


func _make_tab_scroll(tab_name: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = tab_name
	_tabs.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	sc.add_child(vb)
	return vb


func _build_general_tab() -> void:
	var vb := _make_tab_scroll("General")
	_add_info(vb, "Language", str(SettingsManager.get_value("general", "language", "en")))
	_add_info(vb, "Theme", "FXNL Dark Graphite (Purple / Cyan)")
	var scale_row := HBoxContainer.new()
	vb.add_child(scale_row)
	var lbl := Label.new()
	lbl.text = "UI Scale: %.2fx" % float(SettingsManager.get_value("general", "ui_scale", 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_row.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = 0.8
	sl.max_value = 1.4
	sl.step = 0.05
	sl.value = float(SettingsManager.get_value("general", "ui_scale", 1.0))
	sl.custom_minimum_size = Vector2(200, 28)
	sl.value_changed.connect(func(v: float) -> void:
		lbl.text = "UI Scale: %.2fx" % v
		SettingsManager.set_value("general", "ui_scale", v)
	)
	scale_row.add_child(sl)


func _build_java_tab() -> void:
	var vb := _make_tab_scroll("Java Runtimes")
	var req := JavaRuntimeManager.required_java_for_mc(AppState.selected_version_id)
	_add_info(vb, "Compatibility Rule", "Active MC (%s) requires Java %d" % [
		AppState.selected_version_id if not AppState.selected_version_id.is_empty() else "Latest", req
	])

	var refresh_b := Button.new()
	refresh_b.text = "Rescan Local Java Runtimes"
	refresh_b.custom_minimum_size = Vector2(220, 42)
	refresh_b.pressed.connect(func() -> void: JavaRuntimeManager.refresh_runtimes())
	vb.add_child(refresh_b)

	if JavaRuntimeManager.runtimes.is_empty():
		_add_info(vb, "Installed Runtimes", "None detected on device. Install an Adoptium JRE below (Android ARM64).")
	else:
		for rt in JavaRuntimeManager.runtimes:
			var row := HBoxContainer.new()
			vb.add_child(row)
			var l := Label.new()
			l.text = "%s (%s, %s) [%s]" % [rt.name, rt.java_version, rt.architecture, rt.status]
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			var sb := Button.new()
			sb.text = "Selected" if rt.selected else "Select"
			sb.pressed.connect(func() -> void: JavaRuntimeManager.select_runtime(rt.id))
			row.add_child(sb)

	for rec in JavaRuntimeManager.compatibility_matrix.get("recommended_runtimes", []):
		var rrow := HBoxContainer.new()
		vb.add_child(rrow)
		var rl := Label.new()
		rl.text = "%s (%s)" % [rec.get("name", ""), rec.get("arch", "")]
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rrow.add_child(rl)
		var dl := Button.new()
		dl.text = "Download JRE"
		dl.pressed.connect(func() -> void: JavaRuntimeManager.download_recommended_runtime(rec))
		rrow.add_child(dl)


func _build_graphics_tab() -> void:
	var vb := _make_tab_scroll("Graphics")
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	vb.add_child(preset_row)
	var plbl := Label.new()
	plbl.text = "Quality Preset:"
	preset_row.add_child(plbl)
	for p in ["Low", "Balanced", "High"]:
		var b := Button.new()
		b.text = p
		b.pressed.connect(func() -> void: SettingsManager.apply_graphics_preset(p))
		preset_row.add_child(b)

	var rend_row := HBoxContainer.new()
	vb.add_child(rend_row)
	var rlbl := Label.new()
	rlbl.text = "Android Renderer Backend:"
	rlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rend_row.add_child(rlbl)
	var ropt := OptionButton.new()
	var renderers := ["gl4es", "zink_vulkan", "virgl"]
	for r in renderers:
		ropt.add_item(r)
	var cur_r := str(SettingsManager.get_value("graphics", "renderer", "gl4es"))
	ropt.select(maxi(0, renderers.find(cur_r)))
	ropt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.set_value("graphics", "renderer", renderers[idx])
	)
	rend_row.add_child(ropt)

	var vsync_cb := CheckBox.new()
	vsync_cb.text = "Enable VSync"
	vsync_cb.button_pressed = bool(SettingsManager.get_value("graphics", "vsync", true))
	vsync_cb.toggled.connect(func(on: bool) -> void: SettingsManager.set_value("graphics", "vsync", on))
	vb.add_child(vsync_cb)


func _build_memory_tab() -> void:
	var vb := _make_tab_scroll("Memory")
	var total_mb := int(AppState.device_info.get("total_ram_mb", 4096))
	var avail_mb := int(AppState.device_info.get("available_ram_mb", 2048))
	var rec_mb := int(AppState.device_info.get("recommended_ram_mb", 2048))
	var max_safe := int(AppState.device_info.get("max_safe_ram_mb", 2560))

	_add_info(vb, "Device Memory", "Total: %s  |  Available: %s  |  Recommended: %s" % [
		FormatUtils.format_mb(total_mb), FormatUtils.format_mb(avail_mb), FormatUtils.format_mb(rec_mb)
	])

	var alloc_lbl := Label.new()
	var cur_alloc := clampi(int(SettingsManager.get_value("memory", "allocation_mb", rec_mb)), 512, max_safe)
	alloc_lbl.text = "Selected JVM Allocation (-Xmx): %s (Safe Max: %s)" % [FormatUtils.format_mb(cur_alloc), FormatUtils.format_mb(max_safe)]
	vb.add_child(alloc_lbl)

	var sl := HSlider.new()
	sl.min_value = 512
	sl.max_value = max_safe
	sl.step = 128
	sl.value = cur_alloc
	sl.value_changed.connect(func(v: float) -> void:
		var mb := int(v)
		var pressure := "LOW" if mb <= rec_mb else ("MODERATE" if mb <= max_safe * 0.85 else "HIGH")
		alloc_lbl.text = "Selected JVM Allocation (-Xmx): %s | Memory Pressure: %s" % [FormatUtils.format_mb(mb), pressure]
		SettingsManager.set_value("memory", "allocation_mb", mb)
	)
	vb.add_child(sl)

	var rec_btn := Button.new()
	rec_btn.text = "Reset to Recommended (%s)" % FormatUtils.format_mb(rec_mb)
	rec_btn.custom_minimum_size = Vector2(240, 42)
	rec_btn.pressed.connect(func() -> void:
		sl.value = rec_mb
		SettingsManager.set_value("memory", "allocation_mb", rec_mb)
	)
	vb.add_child(rec_btn)


func _build_downloads_tab() -> void:
	var vb := _make_tab_scroll("Downloads")
	var retry_cb := CheckBox.new()
	retry_cb.text = "Automatically retry failed downloads (up to 3x)"
	retry_cb.button_pressed = bool(SettingsManager.get_value("downloads", "auto_retry", true))
	retry_cb.toggled.connect(func(on: bool) -> void: SettingsManager.set_value("downloads", "auto_retry", on))
	vb.add_child(retry_cb)

	var notif_cb := CheckBox.new()
	notif_cb.text = "Show installation progress notifications"
	notif_cb.button_pressed = bool(SettingsManager.get_value("downloads", "notifications", true))
	notif_cb.toggled.connect(func(on: bool) -> void: SettingsManager.set_value("downloads", "notifications", on))
	vb.add_child(notif_cb)


func _build_storage_tab() -> void:
	var vb := _make_tab_scroll("Storage & Files")
	var summary := FileManager.get_directories_summary()
	for label in summary.keys():
		var entry: Dictionary = summary[label]
		_add_info(vb, label, "%s (%s)" % [entry["path"], FormatUtils.format_bytes(int(entry["size_bytes"]))])

	var clear_btn := Button.new()
	clear_btn.text = "Clear Launcher Cache"
	clear_btn.custom_minimum_size = Vector2(200, 42)
	clear_btn.pressed.connect(func() -> void:
		var freed := FileManager.clear_cache()
		AppState.append_log("INFO", "FileManager", "Cleared cache: %s freed" % FormatUtils.format_bytes(freed))
	)
	vb.add_child(clear_btn)


func _build_advanced_tab() -> void:
	var vb := _make_tab_scroll("Advanced")
	var diag_cb := CheckBox.new()
	diag_cb.text = "Enable Verbose Diagnostic Mode"
	diag_cb.button_pressed = bool(SettingsManager.get_value("advanced", "diagnostic_mode", false))
	diag_cb.toggled.connect(func(on: bool) -> void: SettingsManager.set_value("advanced", "diagnostic_mode", on))
	vb.add_child(diag_cb)


func _add_info(parent: VBoxContainer, key: String, val: String) -> void:
	var l := Label.new()
	l.text = "%s: %s" % [key, val]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	parent.add_child(l)
