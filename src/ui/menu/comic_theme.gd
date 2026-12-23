class_name ComicTheme
extends RefCounted
## Colours and typography shared with the illustrated course maps.
const INK := Color("091e2a")
const MUD := Color("123543")
const MUD_LIGHT := Color("20505b")
const PAPER := Color("fff6dc")
const YELLOW := Color("ffcf54")
const RED := Color("ff6b95")
const TEAL := Color("67f6c2")
const DISABLED := Color("97afbc")
const MAP := Color("163f42")
const ICE := Color("bbd5e8")


static func make_box(fill: Color, border := INK, border_w := 2, radius := 14, shadow := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(INK, 0.45)
	sb.shadow_size = shadow
	sb.shadow_offset = Vector2(0, shadow)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static var _theme: Theme


## The shared theme (built once; every screen, HUD and popup uses the same instance).
static func build() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 30
	var body_font := _font("body_bold")
	if body_font != null:
		t.default_font = body_font
	var title_font := _font("title")

	# Focus is drawn over the normal button in Godot. Give it its own visible edge.
	var normal := make_box(MUD_LIGHT, MUD_LIGHT)
	var focus := make_box(TEAL, PAPER, 3)
	var selected_box := make_box(YELLOW, YELLOW)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", make_box(TEAL, TEAL))
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("pressed", "Button", selected_box)
	t.set_stylebox("disabled", "Button", make_box(MUD, MUD_LIGHT))
	t.set_color("font_color", "Button", PAPER)
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", INK)
	t.set_color("font_disabled_color", "Button", DISABLED)
	t.set_constant("outline_size", "Button", 0)
	t.set_font_size("font_size", "Button", 40)
	if title_font != null:
		t.set_font("font", "Button", title_font)

	for variant in ["TabButton", "RowButton", "ResultsRow", "ResultsRowYou"]:
		t.set_type_variation(variant, "Button" if variant in ["TabButton", "RowButton"] else "RowButton")
	t.set_font_size("font_size", "RowButton", 28)
	if body_font != null:
		t.set_font("font", "RowButton", body_font)
	t.set_stylebox("normal", "ResultsRowYou", selected_box)
	t.set_color("font_color", "ResultsRowYou", INK)

	# Text input (lobby address): dark field, light text.
	t.set_stylebox("normal", "LineEdit", make_box(INK.lightened(0.1), INK, 4, 10, 0))
	t.set_stylebox("focus", "LineEdit", make_box(INK.lightened(0.1), YELLOW, 5, 10, 0))
	t.set_color("font_color", "LineEdit", PAPER)
	t.set_color("font_placeholder_color", "LineEdit", PAPER.darkened(0.4))
	t.set_color("caret_color", "LineEdit", YELLOW)
	t.set_color("selection_color", "LineEdit", Color(YELLOW, 0.45))

	t.set_stylebox("panel", "PanelContainer", make_box(MUD, INK, 3, 22, 6))
	t.set_type_variation("PanelDark", "PanelContainer")
	t.set_type_variation("PanelLight", "PanelContainer")
	t.set_stylebox("panel", "PanelLight", make_box(PAPER, INK, 3, 22, 6))

	# Labels
	t.set_color("font_color", "Label", PAPER)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)
	t.set_font_size("font_size", "Label", 30)

	var title := "TitleLabel"
	t.add_type(title)
	t.set_type_variation(title, "Label")
	t.set_font_size("font_size", title, 64)
	if title_font != null:
		t.set_font("font", title, title_font)
	t.set_color("font_color", title, PAPER)
	t.set_constant("outline_size", title, 2)

	var hint := "HintLabel"
	t.add_type(hint)
	t.set_type_variation(hint, "Label")
	t.set_font_size("font_size", hint, 22)
	t.set_color("font_color", hint, ICE)
	t.set_constant("outline_size", hint, 0)

	# Sliders: dark groove, mint fill, round knob.
	var track := make_box(INK.lightened(0.04), INK, 3, 10, 0)
	track.content_margin_top = 9
	track.content_margin_bottom = 9
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", make_box(TEAL, INK, 3, 10, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_box(YELLOW, INK, 3, 10, 0))
	t.set_constant("center_grabber", "HSlider", 0)
	t.set_constant("grabber_offset", "HSlider", 0)
	t.set_icon("grabber", "HSlider", _knob_icon(false))
	t.set_icon("grabber_highlight", "HSlider", _knob_icon(true))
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


## Translucent card used by the race HUD so the track stays visible behind it.
static func hud_box(border := TEAL, border_w := 2, radius := 18) -> StyleBoxFlat:
	var sb := make_box(Color(INK, 0.74), Color(border, 0.75), border_w, radius)
	sb.anti_aliasing = true
	return sb
