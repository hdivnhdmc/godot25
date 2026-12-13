extends ScrollContainer
## Home Dashboard: Hero banner with PLAY button, real-time status cards, and quick actions.

@onready var root: VBoxContainer = $Root

var _play_btn: Button
var _status_label: Label
var _cards_grid: GridContainer


func _ready() -> void:
	_build_ui()
	_refresh()
	EventBus.version_selected.connect(func(_v) -> void: _refresh())
	EventBus.installed_versions_updated.connect(func(_a) -> void: _refresh())
	EventBus.java_runtimes_updated.connect(func(_a) -> void: _refresh())
	EventBus.account_updated.connect(func(_a) -> void: _refresh())
	EventBus.account_logged_out.connect(_refresh)
	EventBus.launch_state_changed.connect(func(_s, _d) -> void: _refresh())


func _build_ui() -> void:
	# Hero Banner
	var hero := PanelContainer.new()
	hero.custom_minimum_size = Vector2(0, 230)
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_card_style(Color("#A855F7")))
	root.add_child(hero)

	var bg := TextureRect.new()
	bg.texture = load("res://assets/backgrounds/hero_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(1, 1, 1, 0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero.add_child(bg)

	var hero_hbox := HBoxContainer.new()
	hero_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_hbox.add_theme_constant_override("separation", 20)
	hero.add_child(hero_hbox)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 8)
	hero_hbox.add_child(left)

	var edition_lbl := Label.new()
	edition_lbl.text = "MINECRAFT: JAVA EDITION"
	edition_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_CYAN)
	edition_lbl.add_theme_font_size_override("font_size", 13)
	left.add_child(edition_lbl)

	var ver_lbl := Label.new()
	ver_lbl.name = "HeroVersion"
	ver_lbl.text = "Select a Version"
	ver_lbl.add_theme_font_size_override("font_size", 28)
	left.add_child(ver_lbl)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status_label.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
	left.add_child(_status_label)

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_hbox.add_child(right)

	_play_btn = Button.new()
	_play_btn.custom_minimum_size = Vector2(210, 62)
	_play_btn.add_theme_font_size_override("font_size", 20)
	_play_btn.add_theme_stylebox_override("normal", ThemeFactory.make_play_button_style())
	_play_btn.pressed.connect(func() -> void: LaunchManager.start_launch())
	right.add_child(_play_btn)

	# Dashboard Cards Grid
	_cards_grid = GridContainer.new()
	_cards_grid.columns = 3 if get_viewport_rect().size.x >= 960 else 2
	_cards_grid.add_theme_constant_override("h_separation", 14)
	_cards_grid.add_theme_constant_override("v_separation", 14)
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(_cards_grid)


func _refresh() -> void:
	var ver_id := AppState.selected_version_id
	var hero_ver := root.find_child("HeroVersion", true, false) as Label
	if hero_ver:
		hero_ver.text = ("Minecraft %s" % ver_id) if not ver_id.is_empty() else "No Version Selected"

	var installed := AppState.installed_versions.has(ver_id)
	var acc_text := AccountManager.get_username() if AccountManager.is_authenticated() else "Not Signed In"
	var rt_text := AppState.selected_java_runtime_id if not AppState.selected_java_runtime_id.is_empty() else "None Selected"
	_status_label.text = "Account: %s  |  Install: %s  |  Java: %s" % [
		acc_text,
		"Installed" if installed else "Not Installed",
		rt_text
	]
	_play_btn.text = LaunchState.label_for(AppState.launch_state)

	for child in _cards_grid.get_children():
		child.queue_free()

	var ram_total := int(AppState.device_info.get("total_ram_mb", 0))
	var ram_avail := int(AppState.device_info.get("available_ram_mb", 0))
	var free_storage := int(AppState.device_info.get("free_storage_mb", 0))
	var renderer := str(SettingsManager.get_value("graphics", "renderer", "gl4es"))
	var fps_lim := int(SettingsManager.get_value("graphics", "fps_limit", 60))

	_add_card("Selected Version", ver_id if not ver_id.is_empty() else "None", "Installed" if installed else "Install in Versions", "versions")
	_add_card("Java Runtime", rt_text, "Req: Java %d" % JavaRuntimeManager.required_java_for_mc(ver_id), "settings")
	_add_card("Device Memory", FormatUtils.format_mb(ram_avail) + " free", "Total: %s" % FormatUtils.format_mb(ram_total), "settings")
	_add_card("Storage Free", FormatUtils.format_mb(free_storage), "App-scoped storage", "settings")
	_add_card("Account Status", acc_text, "Offline Local Profile" if AccountManager.is_offline() else ("Microsoft OAuth PKCE" if AccountManager.is_authenticated() else "Tap to sign in"), "accounts")
	_add_card("Graphics", renderer.to_upper(), "%s | %d FPS" % [str(SettingsManager.get_value("graphics", "preset", "Balanced")), fps_lim], "settings")


func _add_card(title: String, primary: String, subtitle: String, nav_target: String) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", ThemeFactory.make_card_style())
	_cards_grid.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var t := Label.new()
	t.text = title.to_upper()
	t.add_theme_font_size_override("font_size", 12)
	t.add_theme_color_override("font_color", ThemeFactory.COLOR_CYAN)
	vbox.add_child(t)

	var p := Label.new()
	p.text = primary
	p.add_theme_font_size_override("font_size", 18)
	vbox.add_child(p)

	var s := Label.new()
	s.text = subtitle
	s.add_theme_font_size_override("font_size", 13)
	s.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
	vbox.add_child(s)

	var btn := Button.new()
	btn.text = "Open"
	btn.custom_minimum_size = Vector2(0, 36)
	btn.pressed.connect(func() -> void: EventBus.navigation_requested.emit(nav_target))
	vbox.add_child(btn)
