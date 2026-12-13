extends VBoxContainer
## Minecraft Version Manager UI: Release, Snapshot, Historical, Installed, Recent.

var _category := "Release"
var _search_input: LineEdit
var _list_box: VBoxContainer
var _progress_bar: ProgressBar
var _progress_lbl: Label
var _cancel_btn: Button


func _ready() -> void:
	_build_ui()
	_render_versions()
	EventBus.version_manifest_updated.connect(func(_v) -> void: _render_versions())
	EventBus.installed_versions_updated.connect(func(_a) -> void: _render_versions())
	EventBus.installation_progress_updated.connect(_on_install_progress)


func _build_ui() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	add_child(header)

	var title := Label.new()
	title.text = "Minecraft Versions (Official Mojang Manifest)"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var refresh_btn := Button.new()
	refresh_btn.text = "Refresh Manifest"
	refresh_btn.custom_minimum_size = Vector2(150, 44)
	refresh_btn.pressed.connect(func() -> void: VersionManager.fetch_official_manifest())
	header.add_child(refresh_btn)

	# Filter Bar
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	add_child(filter_row)

	for cat in ["Release", "Snapshot", "Historical", "Installed", "Recent"]:
		var b := Button.new()
		b.text = cat
		b.custom_minimum_size = Vector2(96, 42)
		b.pressed.connect(func() -> void:
			_category = cat
			_render_versions()
		)
		filter_row.add_child(b)

	_search_input = LineEdit.new()
	_search_input.placeholder_text = "Search version (e.g. 1.21.4)..."
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.text_changed.connect(func(_t) -> void: _render_versions())
	filter_row.add_child(_search_input)

	# Progress Banner
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	add_child(prog_row)

	_progress_lbl = Label.new()
	_progress_lbl.text = "Idle"
	_progress_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_row.add_child(_progress_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(220, 16)
	prog_row.add_child(_progress_bar)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.disabled = true
	_cancel_btn.pressed.connect(func() -> void: VersionManager.cancel_installation())
	prog_row.add_child(_cancel_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)


func _render_versions() -> void:
	for c in _list_box.get_children():
		c.queue_free()

	var filtered := VersionManager.filter_versions(_category, _search_input.text)
	if filtered.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No versions matched '%s'. Tap Refresh Manifest if offline." % _category
		empty_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
		_list_box.add_child(empty_lbl)
		return

	var limit := mini(filtered.size(), 60)
	for i in range(limit):
		var v: MinecraftVersion = filtered[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style())
		_list_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "Minecraft %s  [%s]" % [v.id, v.type.to_upper()]
		name_lbl.add_theme_font_size_override("font_size", 16)
		info.add_child(name_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = "Status: %s  |  Loader: %s  |  Req Java: %d" % [
			"Installed" if v.installed else "Available",
			v.loader,
			JavaRuntimeManager.required_java_for_mc(v.id)
		]
		sub_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
		info.add_child(sub_lbl)

		var select_btn := Button.new()
		select_btn.text = "Selected" if AppState.selected_version_id == v.id else "Select"
		select_btn.custom_minimum_size = Vector2(90, 44)
		select_btn.pressed.connect(func() -> void:
			VersionManager.select_version(v.id)
			_render_versions()
		)
		row.add_child(select_btn)

		if not v.installed:
			var inst_btn := Button.new()
			inst_btn.text = "Install"
			inst_btn.custom_minimum_size = Vector2(100, 44)
			inst_btn.pressed.connect(func() -> void: VersionManager.install_version(v))
			row.add_child(inst_btn)
		else:
			var play_btn := Button.new()
			play_btn.text = "Launch"
			play_btn.custom_minimum_size = Vector2(100, 44)
			play_btn.pressed.connect(func() -> void:
				VersionManager.select_version(v.id)
				LaunchManager.start_launch()
			)
			row.add_child(play_btn)

			var del_btn := Button.new()
			del_btn.text = "Delete"
			del_btn.custom_minimum_size = Vector2(90, 44)
			del_btn.pressed.connect(func() -> void: VersionManager.delete_version(v.id))
			row.add_child(del_btn)


func _on_install_progress(prog: Dictionary) -> void:
	var active := bool(prog.get("installing", false))
	_cancel_btn.disabled = not active
	_progress_bar.value = float(prog.get("progress_percent", 0.0))
	_progress_lbl.text = "%s: %s (%d/%d)" % [
		str(prog.get("version_id", "")),
		str(prog.get("stage", "IDLE")),
		int(prog.get("completed_files", 0)),
		int(prog.get("total_files", 1))
	]
