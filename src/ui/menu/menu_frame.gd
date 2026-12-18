class_name MenuFrame
extends RefCounted
## Builds the mockup frame (dark 9-slice panel, checker header, brown divider, big yellow title
## overlapping the top edge) on a full-rect `stage`. Shared by all menus and the post-race screens.

## Frame geometry in 1920x1080 design pixels (matches the mockups).
const LEFT := 295.0
const RIGHT := 1623.0
const TOP := 187.0
const BOTTOM := 950.0


## Returns the content area (MarginContainer, expands) inside the frame. Needs a ComicTheme on an ancestor.
static func build(stage: Control, title_text: String) -> MarginContainer:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"PanelDark"
	frame.anchor_left = LEFT / 1920.0
	frame.anchor_right = RIGHT / 1920.0
	frame.anchor_top = TOP / 1080.0
	frame.anchor_bottom = BOTTOM / 1080.0
	stage.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	frame.add_child(col)
	var head_pad := MarginContainer.new()
	head_pad.add_theme_constant_override("margin_left", 20)
	head_pad.add_theme_constant_override("margin_right", 20)
	head_pad.add_theme_constant_override("margin_top", 10)
	col.add_child(head_pad)
	var head := HBoxContainer.new()
	head_pad.add_child(head)
	head.add_child(CheckerStrip.new())
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(gap)
	head.add_child(CheckerStrip.new())
	var line_pad := MarginContainer.new()
	line_pad.add_theme_constant_override("margin_left", 14)
	line_pad.add_theme_constant_override("margin_right", 14)
	line_pad.add_theme_constant_override("margin_top", 12)
	col.add_child(line_pad)
	var line := ColorRect.new()
	line.color = ComicTheme.MUD
	line.custom_minimum_size.y = 5
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_pad.add_child(line)
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 16)
	pad.add_theme_constant_override("margin_bottom", 4)
	col.add_child(pad)

	var title := Label.new()
	title.text = title_text.to_upper()
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_constant_override("outline_size", 22)
	title.anchor_right = 1.0
	title.offset_top = 82.0
	title.offset_bottom = 238.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(title)
	return pad
