class_name ComicTheme
extends RefCounted
## Builds the shared comic menu theme: thick black outlines, hard shadows, mud-brown panels
## and yellow focus highlights. Uses final UI textures from the manifest when present and
## falls back to flat styleboxes otherwise.

const INK := Color("201931")
const MUD := Color("713d2d")
const MUD_LIGHT := Color("4a3349")
const PAPER := Color("fff2cd")
const YELLOW := Color("ffce30")
const RED := Color("f54a27")
const TEAL := Color("39dbdc")
const DISABLED := Color("8d8590")
## Fixed 9-slice border of all panel/button/row textures from Astra's UI kit (assets/ui/README.md).
const SLICE := 48


static func make_box(fill: Color, border := INK, border_w := 5, radius := 14, shadow := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = shadow
	sb.shadow_offset = Vector2(shadow, shadow)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


## Textured 9-slice box (48 px border, 22 px padding) if the manifest texture exists, otherwise `fallback`.
static func _textured(element: String, fallback: StyleBox, tint := Color.WHITE) -> StyleBox:
	var path := AssetLoader.ui_path(element)
	if not AssetLoader.has_asset(path):
		return fallback
	var tb := StyleBoxTexture.new()
	tb.texture = load(path)
	tb.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		tb.set_texture_margin(side, SLICE)
		tb.set_content_margin(side, 22)
	tb.content_margin_top = 12
	tb.content_margin_bottom = 20    # optical centre sits ~5 px above the geometric centre (README)
	return tb


## Public helper for screens that need a kit texture as 9-slice box (rows, tabs, panels).
static func box(element: String, fallback_fill := MUD_LIGHT) -> StyleBox:
	return _textured(element, make_box(fallback_fill))


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 30
	var body_font := _font("body")
	if body_font != null:
		t.default_font = body_font
	var title_font := _font("title")

	# Buttons: dark row (list_row), yellow focus, red pressed, grey disabled. OptionSpinner uses the same.
	t.set_stylebox("normal", "Button", _textured("list_row", make_box(MUD_LIGHT)))
	t.set_stylebox("hover", "Button", _textured("button_focus", make_box(YELLOW.darkened(0.15))))
	t.set_stylebox("focus", "Button", _textured("button_focus", make_box(YELLOW, INK, 6, 14, 10)))
	t.set_stylebox("pressed", "Button", _textured("button_pressed", make_box(RED)))
	t.set_stylebox("disabled", "Button", _textured("button_disabled", make_box(MUD.darkened(0.2), DISABLED, 4, 14, 2)))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "Button", PAPER if state in ["font_color", "font_pressed_color"] else INK)
	t.set_color("font_disabled_color", "Button", INK.lightened(0.15))
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_constant("outline_size", "Button", 0)
	t.set_font_size("font_size", "Button", 40)
	if title_font != null:
		t.set_font("font", "Button", title_font)

	# Tabs (options): inactive = dark tab, active/focused = yellow tab.
	t.add_type("TabButton")
	t.set_type_variation("TabButton", "Button")
	t.set_stylebox("normal", "TabButton", _textured("tab_inactive", make_box(MUD_LIGHT)))
	t.set_stylebox("hover", "TabButton", _textured("tab_active", make_box(YELLOW)))
	t.set_stylebox("focus", "TabButton", _textured("tab_active", make_box(YELLOW)))
	t.set_stylebox("pressed", "TabButton", _textured("tab_active", make_box(YELLOW)))

	# List rows (achievements, challenges, standings): plain Button content in small font.
	t.add_type("RowButton")
	t.set_type_variation("RowButton", "Button")
	t.set_stylebox("normal", "RowButton", _textured("list_row", make_box(MUD_LIGHT)))
	t.set_stylebox("hover", "RowButton", _textured("list_row_focus", make_box(YELLOW)))
	t.set_stylebox("focus", "RowButton", _textured("list_row_focus", make_box(YELLOW)))
	t.set_stylebox("pressed", "RowButton", _textured("list_row_focus", make_box(YELLOW)))
	t.set_stylebox("disabled", "RowButton", _textured("list_row", make_box(MUD_LIGHT)))
	t.set_font_size("font_size", "RowButton", 28)
	t.set_font("font", "RowButton", _font("body_bold") if _font("body_bold") != null else body_font)

	# Standings rows: results_row, own row = yellow results_row_you.
	t.add_type("ResultsRow")
	t.set_type_variation("ResultsRow", "RowButton")
	t.set_stylebox("normal", "ResultsRow", _textured("results_row", make_box(MUD_LIGHT)))
	t.set_stylebox("hover", "ResultsRow", _textured("results_row_you", make_box(YELLOW)))
	t.set_stylebox("focus", "ResultsRow", _textured("results_row_you", make_box(YELLOW)))
	t.add_type("ResultsRowYou")
	t.set_type_variation("ResultsRowYou", "RowButton")
	for state in ["normal", "hover", "focus", "pressed"]:
		t.set_stylebox(state, "ResultsRowYou", _textured("results_row_you", make_box(YELLOW)))
	t.set_color("font_color", "ResultsRowYou", INK)

	# Text input (lobby address): dark field, light text.
	t.set_stylebox("normal", "LineEdit", make_box(INK.lightened(0.1), INK, 4, 10, 0))
	t.set_stylebox("focus", "LineEdit", make_box(INK.lightened(0.1), YELLOW, 5, 10, 0))
	t.set_color("font_color", "LineEdit", PAPER)
	t.set_color("font_placeholder_color", "LineEdit", PAPER.darkened(0.4))
	t.set_color("caret_color", "LineEdit", YELLOW)
	t.set_color("selection_color", "LineEdit", Color(YELLOW, 0.45))

	# Panels
	t.set_stylebox("panel", "PanelContainer", _textured("panel_dark", make_box(MUD, INK, 6, 22, 10)))
	t.add_type("PanelDark")
	t.set_type_variation("PanelDark", "PanelContainer")
	t.set_stylebox("panel", "PanelDark", _textured("panel_dark", make_box(MUD, INK, 6, 22, 10)))
	t.add_type("PanelLight")
	t.set_type_variation("PanelLight", "PanelContainer")
	t.set_stylebox("panel", "PanelLight", _textured("panel", make_box(PAPER, INK, 6, 22, 10)))

	# Labels
	t.set_color("font_color", "Label", PAPER)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 5)
	t.set_font_size("font_size", "Label", 30)

	var title := "TitleLabel"
	t.add_type(title)
	t.set_type_variation(title, "Label")
	t.set_font_size("font_size", title, 64)
	if title_font != null:
		t.set_font("font", title, title_font)
	t.set_color("font_color", title, YELLOW)
	t.set_constant("outline_size", title, 16)

	var hint := "HintLabel"
	t.add_type(hint)
	t.set_type_variation(hint, "Label")
	t.set_font_size("font_size", hint, 22)
	t.set_color("font_color", hint, PAPER.darkened(0.2))
	t.set_constant("outline_size", hint, 6)

	# Sliders: dark groove, teal fill, kit knob.
	var track := make_box(INK.lightened(0.04), INK, 3, 10, 0)
	track.content_margin_top = 9
	track.content_margin_bottom = 9
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", make_box(TEAL, INK, 3, 10, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_box(YELLOW, INK, 3, 10, 0))
	t.set_constant("center_grabber", "HSlider", 0)
	t.set_constant("grabber_offset", "HSlider", 0)
	var knob := _ui_icon("slider_knob")
	t.set_icon("grabber", "HSlider", knob if knob != null else _knob_icon(false))
	t.set_icon("grabber_highlight", "HSlider", knob if knob != null else _knob_icon(true))
	t.set_stylebox("focus", "HSlider", StyleBoxEmpty.new())

	# Progress bars (stat bars): dark groove, teal fill.
	t.set_stylebox("background", "ProgressBar", make_box(INK.lightened(0.04), INK, 3, 10, 0))
	t.set_stylebox("fill", "ProgressBar", make_box(TEAL, TEAL.darkened(0.45), 2, 10, 0))
	var accent := "AccentBar"
	t.add_type(accent)
	t.set_type_variation(accent, "ProgressBar")
	t.set_stylebox("fill", accent, make_box(YELLOW, YELLOW.darkened(0.5), 2, 10, 0))

	# Scrollbars
	var groove := make_box(INK.lightened(0.04), INK, 2, 8, 0)
	groove.content_margin_left = 6
	groove.content_margin_right = 6
	t.set_stylebox("scroll", "VScrollBar", groove)
	t.set_stylebox("grabber", "VScrollBar", make_box(TEAL, INK, 2, 8, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", make_box(YELLOW, INK, 2, 8, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", make_box(YELLOW, INK, 2, 8, 0))

	# Scroll containers keep controller focus visible
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	return t


## Comic font from the manifest (title | body | body_bold), null when missing.
static func _font(font_name: String) -> Font:
	var path := AssetLoader.font_path(font_name)
	if not AssetLoader.has_asset(path):
		return null
	return load(path) as Font


## Manifest UI texture (ui_<element>.png) or null.
static func _ui_icon(element: String) -> Texture2D:
	var path := AssetLoader.ui_path(element)
	return load(path) as Texture2D if AssetLoader.has_asset(path) else null


static func _knob_icon(active: bool) -> Texture2D:
	var size := 36
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0)
	var fill := YELLOW.lightened(0.3) if active else PAPER
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= size / 2.0 - 1.0:
				img.set_pixel(x, y, INK if d > size / 2.0 - 6.0 else fill)
	return ImageTexture.create_from_image(img)
