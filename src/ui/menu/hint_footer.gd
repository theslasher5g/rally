class_name HintFooter
extends Control
## Bottom strip of every framed menu: round input badge + "Back" on the left, "Confirm" on the right,
## optional centred hint text. Badges show A/B for a gamepad and Esc/Enter on keyboard. The back
## hint is clickable so mouse users always have a way out.

signal back_pressed
signal confirm_pressed

## Localization key of the centred hint. "<KEY>_PAD" replaces it while a gamepad is used.
var center_key := ""
## Localization key of the confirm hint; `show_back` = false hides the back hint (results screen).
var confirm_key := "MENU_HINT_CONFIRM"
var show_back := true
var _back_badge: Badge
var _ok_badge: Badge
var _center: Label


## Round (or pill) input badge drawn in code: coloured disc, dark ring, dark letter.
class Badge extends Control:
	var label := "A"
	var color := ComicTheme.TEAL

	func _get_minimum_size() -> Vector2:
		return Vector2(64.0 if label.length() <= 1 else 120.0, 64.0)

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.border_color = ComicTheme.INK
		sb.set_border_width_all(5)
		sb.set_corner_radius_all(32)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var font := get_theme_default_font()
		var fs := 34 if label.length() <= 1 else 26
		var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		draw_string(font, Vector2((size.x - ts.x) / 2.0, (size.y + ts.y * 0.55) / 2.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ComicTheme.INK)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.17
	anchor_right = 0.83
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -104.0
	offset_bottom = -22.0
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	_back_badge = _hint(row, "MENU_HINT_BACK", Color(ComicTheme.RED), back_pressed)
	_back_badge.get_parent().visible = show_back
	var mid := Label.new()
	_center = mid
	mid.theme_type_variation = &"HintLabel"
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)
	_ok_badge = _hint(row, confirm_key, ComicTheme.TEAL, confirm_pressed)
	_apply_device()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _apply_device())


## Badges follow the device the player touched last.
func _input(event: InputEvent) -> void:
	if InputGlyphs.track(event):
		_apply_device()


func _hint(row: HBoxContainer, key: String, color: Color, click: Signal) -> Badge:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	# Only hints that something listens to are clickable (the confirm hint of a menu is not).
	var clickable := not click.get_connections().is_empty()
	h.mouse_filter = Control.MOUSE_FILTER_STOP if clickable else Control.MOUSE_FILTER_IGNORE
	if clickable:
		h.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		h.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				click.emit())
	var b := Badge.new()
	b.color = color
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(b)
	var l := Label.new()
	l.text = tr(key)
	l.add_theme_font_override("font", get_theme_font("font", "Button"))
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_constant_override("outline_size", 10)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	row.add_child(h)
	return b


func _apply_device() -> void:
	var pad := InputGlyphs.using_pad()
	var pad_key := center_key + "_PAD"
	_center.text = "" if center_key == "" else tr(pad_key if pad and tr(pad_key) != pad_key else center_key)
	_back_badge.label = "B" if pad else "Esc"
	_ok_badge.label = "A" if pad else "Enter"
	for b in [_back_badge, _ok_badge]:
		b.update_minimum_size()
		b.queue_redraw()
