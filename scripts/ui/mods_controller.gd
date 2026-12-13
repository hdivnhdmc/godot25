extends VBoxContainer
## Mod & Loader Manager (Fabric, Forge, NeoForge, Quilt + installed JAR management).

var _loader_opt: OptionButton
var _loader_status: Label
var _mods_list: VBoxContainer


func _ready() -> void:
	_build_ui()
	ModManager.scan_installed_mods()
	EventBus.mods_updated.connect(func(_m) -> void: _render_mods())


func _build_ui() -> void:
	var title := Label.new()
	title.text = "Mods & Mod Loaders"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)

	var loader_card := PanelContainer.new()
	loader_card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style())
	add_child(loader_card)

	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 10)
	loader_card.add_child(lrow)

	_loader_opt = OptionButton.new()
	for l in ["Fabric", "Forge", "NeoForge", "Quilt"]:
		_loader_opt.add_item(l)
	lrow.add_child(_loader_opt)

	var check_btn := Button.new()
	check_btn.text = "Check Loader Compatibility"
	check_btn.custom_minimum_size = Vector2(210, 44)
	check_btn.pressed.connect(_check_loader)
	lrow.add_child(check_btn)

	_loader_status = Label.new()
	_loader_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loader_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_loader_status.text = "Select a loader to query official builds for the active Minecraft version."
	lrow.add_child(_loader_status)

	var scan_btn := Button.new()
	scan_btn.text = "Rescan Mods Folder"
	scan_btn.custom_minimum_size = Vector2(180, 44)
	scan_btn.pressed.connect(func() -> void: ModManager.scan_installed_mods())
	add_child(scan_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	_mods_list = VBoxContainer.new()
	_mods_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mods_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_mods_list)


func _check_loader() -> void:
	var mc_ver := AppState.selected_version_id if not AppState.selected_version_id.is_empty() else "1.21.4"
	var loader_name := _loader_opt.get_item_text(_loader_opt.selected)
	_loader_status.text = "Querying %s builds for %s..." % [loader_name, mc_ver]
	ModManager.fetch_loader_versions(loader_name, mc_ver, func(ok: bool, builds: Array, err: String) -> void:
		if not ok:
			_loader_status.text = "Incompatible / Unavailable: %s" % err
		else:
			_loader_status.text = "%s supports %s (%d builds found, latest: %s)" % [loader_name, mc_ver, builds.size(), str(builds[0])]
	)


func _render_mods() -> void:
	for c in _mods_list.get_children():
		c.queue_free()
	if ModManager.installed_mods.is_empty():
		var lbl := Label.new()
		lbl.text = "No mod .jar files found in %s" % ModManager.get_mods_dir()
		lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
		_mods_list.add_child(lbl)
		return
	for m in ModManager.installed_mods:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style())
		_mods_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var lbl := Label.new()
		var warn_text := " | " + ", ".join(m.warnings) if not m.warnings.is_empty() else ""
		lbl.text = "%s [%s]%s" % [m.display_name, "ENABLED" if m.enabled else "DISABLED", warn_text]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var tog := Button.new()
		tog.text = "Disable" if m.enabled else "Enable"
		tog.custom_minimum_size = Vector2(90, 42)
		tog.pressed.connect(func() -> void: ModManager.toggle_mod(m))
		row.add_child(tog)

		var rem := Button.new()
		rem.text = "Remove"
		rem.custom_minimum_size = Vector2(90, 42)
		rem.pressed.connect(func() -> void: ModManager.remove_mod(m))
		row.add_child(rem)
