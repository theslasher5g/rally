class_name Subtitles
extends CanvasLayer
## Captions for driver voice lines and announcer events (EventBus.subtitle_requested).
## Controlled by gameplay/subtitles (on/off) and gameplay/subtitle_size (small/medium/large).
## Bottom centre, dark backing panel for contrast; at most MAX_LINES lines at once.

const SIZE_ORDER: Array[String] = ["small", "medium", "large"]
const FONT_SIZES := {"small": 26, "medium": 36, "large": 50}
const MAX_LINES := 2
const LINE_SECONDS := 2.6

var _box: VBoxContainer


func _ready() -> void:
	layer = 25
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.offset_left = -520.0
	_box.offset_right = 520.0
	_box.offset_top = -230.0
	_box.offset_bottom = -90.0
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.alignment = BoxContainer.ALIGNMENT_END
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.theme = ComicTheme.build()
	add_child(_box)
	EventBus.subtitle_requested.connect(show_line)


static func font_size_for(size_key: String) -> int:
	return int(FONT_SIZES.get(size_key, FONT_SIZES["medium"]))


## Caption text: "Speaker: line" (speaker optional). Missing translations fall back to the key.
static func format_line(speaker: String, text: String) -> String:
	return text if speaker.is_empty() else "%s: %s" % [speaker, text]


func show_line(speaker_key: String, text_key: String) -> void:
	if not bool(Settings.get_value("gameplay", "subtitles")):
		return
	var speaker := tr(speaker_key) if not speaker_key.is_empty() else ""
	var label := Label.new()
	label.text = format_line(speaker, tr(text_key))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size_for(str(Settings.get_value("gameplay", "subtitle_size"))))
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(ComicTheme.INK, 0.8)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override(&"panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER      # the card hugs its text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF if label.text.length() < 40 else TextServer.AUTOWRAP_WORD_SMART
	if label.text.length() >= 40:
		panel.custom_minimum_size.x = 900.0
	_box.add_child(panel)
	while _box.get_child_count() > MAX_LINES:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()
	get_tree().create_timer(LINE_SECONDS).timeout.connect(func() -> void:
		if is_instance_valid(panel):
			panel.queue_free())
