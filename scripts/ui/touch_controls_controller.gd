extends VBoxContainer
## Interactive Touch Controls Layout Editor (position, size, opacity, sensitivity, reset).

var _canvas: Panel
var _layout: Dictionary = {}
var _opacity_slider: HSlider
var _sens_slider: HSlider
var _status_lbl: Label


func _ready() -> void:
	_load_layout()
	_build_ui()
	_render_buttons()


func _load_layout() -> void:
	var user_path := "user://touch_layout.json"
	var src_path := user_path if FileAccess.file_exists(user_path) else "res://data/default_touch_layout.json"
	var f := FileAccess.open(src_path, FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			_layout = parsed


func _build_ui() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	add_child(header)

	var title := Label.new()
	title.text = "Touch Controls Overlay Editor"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var reset_btn := Button.new()
	reset_btn.text = "Reset Layout"
	reset_btn.custom_minimum_size = Vector2(120, 42)
	reset_btn.pressed.connect(_reset_default)
	header.add_child(reset_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Layout"
	save_btn.custom_minimum_size = Vector2(120, 42)
	save_btn.pressed.connect(_save_layout)
	header.add_child(save_btn)

	var sliders := HBoxContainer.new()
	sliders.add_theme_constant_override("separation", 18)
	add_child(sliders)

	var op_lbl := Label.new()
	op_lbl.text = "Opacity:"
	sliders.add_child(op_lbl)
	_opacity_slider = HSlider.new()
	_opacity_slider.min_value = 0.2
	_opacity_slider.max_value = 1.0
	_opacity_slider.step = 0.05
	_opacity_slider.value = float(_layout.get("global_opacity", 0.72))
	_opacity_slider.custom_minimum_size = Vector2(160, 28)
	_opacity_slider.value_changed.connect(func(v: float) -> void:
		_layout["global_opacity"] = v
		_render_buttons()
	)
	sliders.add_child(_opacity_slider)

	var s_lbl := Label.new()
	s_lbl.text = "Sensitivity:"
	sliders.add_child(s_lbl)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.25
	_sens_slider.max_value = 3.0
	_sens_slider.step = 0.05
	_sens_slider.value = float(_layout.get("sensitivity", 1.0))
	_sens_slider.custom_minimum_size = Vector2(160, 28)
	_sens_slider.value_changed.connect(func(v: float) -> void: _layout["sensitivity"] = v)
	sliders.add_child(_sens_slider)

	_status_lbl = Label.new()
	_status_lbl.text = "Drag buttons below to reposition; native input maps to TouchInputBridge."
	_status_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
	add_child(_status_lbl)

	_canvas = Panel.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.add_theme_stylebox_override("panel", ThemeFactory.make_card_style(ThemeFactory.COLOR_PURPLE))
	add_child(_canvas)


func _render_buttons() -> void:
	for c in _canvas.get_children():
		c.queue_free()
	await get_tree().process_frame
	var csize := _canvas.size
	var op := float(_layout.get("global_opacity", 0.72))
	for btn_data in _layout.get("buttons", []):
		var b := Button.new()
		var sz := float(btn_data.get("size", 64))
		b.text = str(btn_data.get("label", ""))
		b.custom_minimum_size = Vector2(sz, sz)
		b.size = Vector2(sz, sz)
		b.modulate = Color(1, 1, 1, op)
		b.position = Vector2(float(btn_data.get("x_norm", 0.5)) * csize.x - sz * 0.5, float(btn_data.get("y_norm", 0.5)) * csize.y - sz * 0.5)
		b.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventScreenDrag or (ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
				b.position += ev.relative
				btn_data["x_norm"] = clampf((b.position.x + sz * 0.5) / maxf(csize.x, 1.0), 0.05, 0.95)
				btn_data["y_norm"] = clampf((b.position.y + sz * 0.5) / maxf(csize.y, 1.0), 0.05, 0.95)
		)
		_canvas.add_child(b)


func _save_layout() -> void:
	var f := FileAccess.open("user://touch_layout.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_layout, "\t"))
		f.close()
	_status_lbl.text = "Saved touch layout to user://touch_layout.json"


func _reset_default() -> void:
	var f := FileAccess.open("res://data/default_touch_layout.json", FileAccess.READ)
	if f:
		_layout = JSON.parse_string(f.get_as_text())
		_opacity_slider.value = float(_layout.get("global_opacity", 0.72))
		_sens_slider.value = float(_layout.get("sensitivity", 1.0))
		_render_buttons()
		_status_lbl.text = "Reset touch layout to defaults."
