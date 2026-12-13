extends VBoxContainer
## Shader Packs Manager with explicit Java vs Bedrock compatibility notice.

var _list_box: VBoxContainer
var _file_dialog: FileDialog


func _ready() -> void:
	_build_ui()
	_render(PackManager.scan_packs("shader"))
	EventBus.packs_updated.connect(func(pt: String, packs: Array) -> void:
		if pt == "shader":
			_render(packs)
	)


func _build_ui() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	add_child(header)

	var title := Label.new()
	title.text = "Shader Packs (Java Edition — Iris / OptiFine)"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var imp_btn := Button.new()
	imp_btn.text = "Import Shader .zip"
	imp_btn.custom_minimum_size = Vector2(160, 44)
	imp_btn.pressed.connect(func() -> void: _file_dialog.popup_centered_ratio(0.75))
	header.add_child(imp_btn)

	var warn_card := PanelContainer.new()
	warn_card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style(ThemeFactory.COLOR_WARNING))
	add_child(warn_card)

	var warn_lbl := Label.new()
	warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	warn_lbl.text = "Compatibility Notice: Java Edition GLSL shaders (Iris/OptiFine) are completely separate from Minecraft Bedrock RenderDragon shaders. On Android, GL4ES does NOT support modern Iris shaders—use a Zink (Vulkan-to-GL) or VirGL backend with a compatible GPU driver."
	warn_card.add_child(warn_lbl)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.zip ; Java Shader Pack"])
	_file_dialog.file_selected.connect(func(p: String) -> void: PackManager.import_pack(p, "shader"))
	add_child(_file_dialog)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)


func _render(packs: Array) -> void:
	for c in _list_box.get_children():
		c.queue_free()
	if packs.is_empty():
		var lbl := Label.new()
		lbl.text = "No shader packs found in %s" % PackManager.get_pack_dir("shader")
		lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
		_list_box.add_child(lbl)
		return
	for p in packs:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style())
		_list_box.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var n := Label.new()
		n.text = "%s [%s]" % [p["display_name"], "ENABLED" if p["enabled"] else "DISABLED"]
		info.add_child(n)

		var note := Label.new()
		note.text = p["compatibility_note"]
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		note.add_theme_color_override("font_color", ThemeFactory.COLOR_WARNING if not p["compatible"] else ThemeFactory.COLOR_MUTED)
		info.add_child(note)

		var tog := Button.new()
		tog.text = "Disable" if p["enabled"] else "Enable"
		tog.custom_minimum_size = Vector2(90, 42)
		tog.pressed.connect(func() -> void: PackManager.toggle_pack(p, "shader"))
		row.add_child(tog)

		var rem := Button.new()
		rem.text = "Remove"
		rem.custom_minimum_size = Vector2(90, 42)
		rem.pressed.connect(func() -> void: PackManager.remove_pack(p, "shader"))
		row.add_child(rem)
