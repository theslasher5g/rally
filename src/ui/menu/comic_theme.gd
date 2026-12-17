class_name ComicTheme
extends RefCounted
## Builds the shared comic menu theme: thick black outlines, hard shadows, mud-brown panels
## and yellow focus highlights. Uses final UI textures from the manifest when present and
## falls back to flat styleboxes otherwise.

const INK := Color(0.07, 0.05, 0.04)
const MUD := Color(0.30, 0.19, 0.11)
const MUD_LIGHT := Color(0.45, 0.30, 0.18)
const PAPER := Color(0.99, 0.95, 0.80)
const YELLOW := Color(1.0, 0.82, 0.12)
const RED := Color(0.9, 0.25, 0.12)
const DISABLED := Color(0.62, 0.57, 0.52)
## Tints that turn the cream UI textures into dark mud-brown so PAPER text has strong contrast.
const BUTTON_TINT := Color(0.42, 0.30, 0.2)
const PANEL_TINT := Color(0.30, 0.20, 0.13)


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


## Textured 9-slice box if the manifest texture exists, otherwise null.
## `tint` multiplies the (light cream) texture so light text stays readable: the raw textures are
## cream, which made the cream text unreadable (cream on cream).
static func _textured(element: String, fallback: StyleBoxFlat, tint := Color.WHITE) -> StyleBox:
	var path := AssetLoader.ui_path(element)
	if not AssetLoader.has_asset(path):
		return fallback
	var tb := StyleBoxTexture.new()
	tb.texture = load(path)
	tb.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		tb.set_texture_margin(side, 48)
		tb.set_content_margin(side, 22)
	return tb


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 30
	var body_font := _font("body")
	if body_font != null:
		t.default_font = body_font
	var title_font := _font("title")

	# Buttons (also used by the option spinners through the "OptionRow" variation).
	t.set_stylebox("normal", "Button", _textured("button", make_box(MUD_LIGHT), BUTTON_TINT))
	t.set_stylebox("hover", "Button", _textured("button_focus", make_box(YELLOW.darkened(0.15))))
	t.set_stylebox("focus", "Button", _textured("button_focus", make_box(YELLOW, INK, 6, 14, 10)))
	t.set_stylebox("pressed", "Button", _textured("button_focus", make_box(RED)))
	t.set_stylebox("disabled", "Button", make_box(MUD.darkened(0.2), DISABLED, 4, 14, 2))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "Button", PAPER if state == "font_color" else INK)
	t.set_color("font_disabled_color", "Button", DISABLED)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_constant("outline_size", "Button", 0)

	# Text input (lobby address): dark field, light text.
	t.set_stylebox("normal", "LineEdit", make_box(INK.lightened(0.1), INK, 4, 10, 0))
	t.set_stylebox("focus", "LineEdit", make_box(INK.lightened(0.1), YELLOW, 5, 10, 0))
	t.set_color("font_color", "LineEdit", PAPER)
	t.set_color("font_placeholder_color", "LineEdit", PAPER.darkened(0.4))
	t.set_color("caret_color", "LineEdit", YELLOW)
	t.set_color("selection_color", "LineEdit", Color(YELLOW, 0.45))

	# Panels
	t.set_stylebox("panel", "PanelContainer", _textured("panel", make_box(MUD, INK, 6, 22, 10), PANEL_TINT))

	# Labels
	t.set_color("font_color", "Label", PAPER)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 8)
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

	# Sliders
	var track := make_box(INK, INK, 3, 8, 0)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", make_box(YELLOW, INK, 3, 8, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_box(YELLOW.lightened(0.2), INK, 3, 8, 0))
	t.set_constant("center_grabber", "HSlider", 0)
	t.set_constant("grabber_offset", "HSlider", 0)
	var knob := _ui_icon("slider_knob")
	t.set_icon("grabber", "HSlider", knob if knob != null else _knob_icon(false))
	t.set_icon("grabber_highlight", "HSlider", knob if knob != null else _knob_icon(true))
	t.set_stylebox("focus", "HSlider", StyleBoxEmpty.new())

	# Progress bars (stat bars)
	t.set_stylebox("background", "ProgressBar", make_box(INK, INK, 3, 8, 0))
	t.set_stylebox("fill", "ProgressBar", make_box(YELLOW, INK, 3, 8, 0))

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
