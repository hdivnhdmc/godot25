extends VBoxContainer
## Download Manager UI showing queue, speed, progress, retry, and cancel controls.

var _list_box: VBoxContainer


func _ready() -> void:
	_build_ui()
	_render(DownloadManager.tasks)
	EventBus.download_queue_updated.connect(_render)


func _build_ui() -> void:
	var title := Label.new()
	title.text = "Download Manager"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_list_box)


func _render(tasks: Array) -> void:
	for c in _list_box.get_children():
		c.queue_free()

	if tasks.is_empty():
		var lbl := Label.new()
		lbl.text = "No active or recent downloads."
		lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
		_list_box.add_child(lbl)
		return

	for t in tasks:
		var task: DownloadTask = t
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
		name_lbl.text = "%s  [%s]" % [task.file_name, task.status]
		info.add_child(name_lbl)

		var detail_lbl := Label.new()
		var pct := (float(task.downloaded_bytes) / float(maxi(task.total_bytes, 1))) * 100.0 if task.total_bytes > 0 else 0.0
		detail_lbl.text = "%s / %s (%.0f%%)  |  %s/s  %s" % [
			FormatUtils.format_bytes(task.downloaded_bytes),
			FormatUtils.format_bytes(task.total_bytes),
			pct,
			FormatUtils.format_bytes(int(task.speed_bps)),
			task.error_message
		]
		detail_lbl.add_theme_color_override("font_color", ThemeFactory.COLOR_MUTED)
		info.add_child(detail_lbl)

		if task.status in ["QUEUED", "DOWNLOADING"]:
			var cancel_b := Button.new()
			cancel_b.text = "Cancel"
			cancel_b.custom_minimum_size = Vector2(90, 42)
			cancel_b.pressed.connect(func() -> void: DownloadManager.cancel_task(task.id))
			row.add_child(cancel_b)
		elif task.status in ["FAILED", "CANCELLED"]:
			var retry_b := Button.new()
			retry_b.text = "Retry"
			retry_b.custom_minimum_size = Vector2(90, 42)
			retry_b.pressed.connect(func() -> void: DownloadManager.retry_task(task.id))
			row.add_child(retry_b)
