extends MenuScreen
## Options screen bound to the Settings autoload. Tabs: Graphics, Audio, Gameplay, Controls.
## Tabs switch with the shoulder buttons (or PageUp/PageDown). Changes apply live and are saved on exit.

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160),
]
const PRESET_ORDER: Array[String] = ["low", "medium", "high", "ultra"]
const COLORBLIND_ORDER: Array[String] = Accessibility.MODES
const LANGUAGES: Array[String] = ["en", "de"]
const TABS: Array[String] = ["OPT_TAB_GRAPHICS", "OPT_TAB_AUDIO", "OPT_TAB_GAMEPLAY", "OPT_TAB_CONTROLS"]
const ACTION_KEYS := {
	&"accelerate": "ACTION_ACCELERATE", &"brake": "ACTION_BRAKE", &"steer_left": "ACTION_STEER_LEFT",
	&"steer_right": "ACTION_STEER_RIGHT", &"drift": "ACTION_DRIFT", &"handbrake": "ACTION_HANDBRAKE",
	&"use_item": "ACTION_USE_ITEM", &"trick": "ACTION_TRICK", &"look_back": "ACTION_LOOK_BACK",
	&"nitro": "ACTION_NITRO", &"reset_kart": "ACTION_RESET_KART", &"pause": "ACTION_PAUSE",
}

var _tab := 0
var _content: VBoxContainer
var _scroll: ScrollContainer
var _tab_buttons: Array[Button] = []
var _first: Control
var _capture_action: StringName = &""
var _capture_joy := false
var _capture_button: Button
var _bind_buttons: Dictionary = {}     # Button -> [action, is_joy]
var _preset_spinner: OptionSpinner
var _last_voice_ms := 0

func _ready() -> void:
	back_scene = MAIN_MENU
	title_key = "MENU_OPTIONS"
	bg_name = "options"
	footer_hint = "OPT_HINT"
	super()


func _build(root: Control) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	root.add_child(col)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	col.add_child(tabs)
	_tab_buttons.clear()
	for i in TABS.size():
		var b := make_button(TABS[i], _select_tab.bind(i), 200)
		b.theme_type_variation = &"TabButton"
		b.custom_minimum_size.y = 72
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 34)
		b.clip_text = true
		b.focus_neighbor_bottom = NodePath()
		tabs.add_child(b)
		_tab_buttons.append(b)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	col.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	_scroll.add_child(_content)
	_fill_tab()


func _first_focus() -> Control:
	return _first if _first else _tab_buttons[_tab]


func _select_tab(i: int) -> void:
	_tab = i
	_fill_tab()
	_scroll.scroll_vertical = 0


## Shoulder buttons / page keys: switch and put the focus on the first row of the new page.
func _step_tab(dir: int) -> void:
	play_ui_sound("ui_select")
	_select_tab(posmod(_tab + dir, TABS.size()))
	_first_focus().grab_focus.call_deferred()


func _fill_tab() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_first = null
	_bind_buttons.clear()
	for i in _tab_buttons.size():
		var tb := _tab_buttons[i]
		if i == _tab:
			tb.add_theme_stylebox_override("normal", ComicTheme.make_box(ComicTheme.YELLOW, ComicTheme.YELLOW))
			tb.add_theme_color_override("font_color", ComicTheme.INK)
		else:
			tb.remove_theme_stylebox_override("normal")
			tb.remove_theme_color_override("font_color")
	match _tab:
		0: _fill_graphics()
		1: _fill_audio()
		2: _fill_gameplay()
		3: _fill_controls()
	# The tab buttons navigate down into the first row of the page.
	if _first:
		for b in _tab_buttons:
			b.focus_neighbor_bottom = b.get_path_to(_first)


# --- Row builders ---

func _row(label_key: String, control: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	var l := make_label(label_key)
	l.custom_minimum_size = Vector2(400, 64)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	h.add_child(control)
	_add_row(h, l, [control])
	if _first == null:
		_first = control


## Wraps a row in a card that lights up while one of its controls has the focus.
func _add_row(row: Control, label: Label, controls: Array) -> void:
	var idle := ComicTheme.make_box(Color(ComicTheme.MUD_LIGHT, 0.28), Color(ComicTheme.MUD_LIGHT, 0.0), 2, 14)
	var lit := ComicTheme.make_box(Color(ComicTheme.MUD_LIGHT, 0.95), ComicTheme.TEAL, 2, 14)
	for sb: StyleBoxFlat in [idle, lit]:
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", idle)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(row)
	_content.add_child(card)
	for c: Control in controls:
		c.focus_entered.connect(func() -> void:
			card.add_theme_stylebox_override("panel", lit)
			label.add_theme_color_override("font_color", ComicTheme.YELLOW))
		c.focus_exited.connect(func() -> void:
			card.add_theme_stylebox_override("panel", idle)
			label.remove_theme_color_override("font_color"))


func _spinner(label_key: String, labels: Array[String], current: int, on_change: Callable) -> OptionSpinner:
	var s := OptionSpinner.new().setup(labels, current)
	s.custom_minimum_size = Vector2(460, 64)
	s.add_theme_font_size_override("font_size", 32)
	s.changed.connect(on_change)
	_row(label_key, s)
	return s


func _toggle(label_key: String, section: String, key: String) -> ToggleSwitch:
	var sw := ToggleSwitch.new().setup(bool(Settings.get_value(section, key)))
	sw.changed.connect(func(i: int) -> void: Settings.set_value(section, key, i == 1))
	_row(label_key, sw)
	return sw


func _slider(label_key: String, section: String, key: String, lo: float, hi: float, step: float) -> void:
	var h := HSlider.new()
	h.min_value = lo
	h.max_value = hi
	h.step = step
	h.value = float(Settings.get_value(section, key))
	h.custom_minimum_size = Vector2(380, 56)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.focus_mode = Control.FOCUS_ALL
	h.scrollable = false      # the wheel scrolls the page
	h.mouse_entered.connect(h.grab_focus)
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 100
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.text = _fmt(h.value, hi)
	h.value_changed.connect(func(v: float) -> void:
		Settings.set_value(section, key, v)
		value_label.text = _fmt(v, hi)
		if section == "audio":
			_preview_volume(key))
	_row(label_key, h)
	h.get_parent().add_child(value_label)


## Plays a sample on the bus whose volume just changed.
func _preview_volume(key: String) -> void:
	match key:
		"volume_sfx", "volume_master":
			AudioManager.play_sfx(&"item_pickup", "SFX")
		"volume_engine":
			AudioManager.play_sfx(&"boost", "Engine")
		"volume_ui":
			AudioManager.play_sfx(&"ui_select", "UI")
		"volume_voice":
			var now := Time.get_ticks_msec()
			if now - _last_voice_ms > 700:
				_last_voice_ms = now
				AudioManager.play_oneshot(AudioManager.voice.get_clip(&"mia", &"boost"), "Voice")


static func _fmt(v: float, hi: float) -> String:
	return "%d" % roundi(v) if hi > 10.0 else "%d%%" % roundi(v * 100.0)


# --- Pages ---

func _fill_graphics() -> void:
	var g: Dictionary = Settings.data["graphics"]
	var preset_labels: Array[String] = []
	for p in PRESET_ORDER:
		preset_labels.append(tr("OPT_PRESET_" + p.to_upper()))
	_preset_spinner = _spinner("OPT_PRESET", preset_labels, maxi(PRESET_ORDER.find(g["preset"]), 0),
		func(i: int) -> void:
			Settings.apply_preset(PRESET_ORDER[i])
			# The rows below show what the preset changed.
			_fill_tab()
			_preset_spinner.grab_focus())
	var full := _toggle("OPT_FULLSCREEN", "graphics", "fullscreen")
	var res_labels: Array[String] = []
	var res_index := 0
	for i in RESOLUTIONS.size():
		res_labels.append("%d x %d" % [RESOLUTIONS[i].x, RESOLUTIONS[i].y])
		if RESOLUTIONS[i] == g["resolution"]:
			res_index = i
	var res := _spinner("OPT_RESOLUTION", res_labels, res_index,
		func(i: int) -> void: Settings.set_value("graphics", "resolution", RESOLUTIONS[i]))
	# The window size only matters in windowed mode.
	var res_row := res.get_parent().get_parent() as Control
	res_row.visible = not full.on
	full.changed.connect(func(i: int) -> void: res_row.visible = i == 0)
	_toggle("OPT_VSYNC", "graphics", "vsync")
	_toggle("OPT_SHADOWS", "graphics", "shadows")
	_slider("OPT_RENDER_SCALE", "graphics", "render_scale", 0.5, 1.0, 0.05)
	_toggle("OPT_TOON", "graphics", "astra_toon")
	_slider("OPT_FOV", "graphics", "fov", 60.0, 100.0, 1.0)


func _fill_audio() -> void:
	var keys := {
		"volume_master": "OPT_VOL_MASTER", "volume_music": "OPT_VOL_MUSIC", "volume_sfx": "OPT_VOL_SFX",
		"volume_engine": "OPT_VOL_ENGINE", "volume_ui": "OPT_VOL_UI", "volume_voice": "OPT_VOL_VOICE",
	}
	for k: String in keys:
		_slider(keys[k], "audio", k, 0.0, 1.0, 0.05)


func _fill_gameplay() -> void:
	var lang_labels: Array[String] = ["English", "Deutsch"]
	_spinner("OPT_LANGUAGE", lang_labels, maxi(LANGUAGES.find(Settings.get_value("gameplay", "language")), 0),
		func(i: int) -> void: Settings.set_value("gameplay", "language", LANGUAGES[i]))
	_slider("OPT_SHAKE", "gameplay", "camera_shake", 0.0, 1.0, 0.05)
	_toggle("OPT_SPEEDLINES", "gameplay", "speedlines")
	_toggle("OPT_RADIAL_BLUR", "gameplay", "radial_blur")
	_toggle("OPT_VIBRATION", "gameplay", "vibration")
	_toggle("OPT_RUBBERBAND", "gameplay", "rubberbanding")
	_toggle("OPT_SUBTITLES", "gameplay", "subtitles")
	var size_labels: Array[String] = [tr("OPT_SIZE_SMALL"), tr("OPT_SIZE_MEDIUM"), tr("OPT_SIZE_LARGE")]
	_spinner("OPT_SUBTITLE_SIZE", size_labels,
		maxi(Subtitles.SIZE_ORDER.find(Settings.get_value("gameplay", "subtitle_size")), 0),
		func(i: int) -> void: Settings.set_value("gameplay", "subtitle_size", Subtitles.SIZE_ORDER[i]))
	var cb_labels: Array[String] = []
	for c in COLORBLIND_ORDER:
		cb_labels.append(tr("OPT_CB_" + c.to_upper()))
	_spinner("OPT_COLORBLIND", cb_labels,
		maxi(COLORBLIND_ORDER.find(Settings.get_value("gameplay", "colorblind_mode")), 0),
		func(i: int) -> void: Settings.set_value("gameplay", "colorblind_mode", COLORBLIND_ORDER[i]))


func _fill_controls() -> void:
	for action: StringName in Settings.REMAPPABLE_ACTIONS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		var l := make_label(ACTION_KEYS.get(action, String(action)))
		l.custom_minimum_size = Vector2(380, 64)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		var kb := _bind_button(action, false)
		var pad := _bind_button(action, true)
		h.add_child(kb)
		h.add_child(pad)
		_add_row(h, l, [kb, pad])
		if _first == null:
			_first = kb
	var reset := make_button("OPT_RESET_BINDINGS", func() -> void:
		Settings.reset_bindings()
		_fill_tab()
		_first_focus().grab_focus(), 420)
	_content.add_child(reset)


func _bind_button(action: StringName, joy: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(330, 68)
	b.add_theme_font_size_override("font_size", 28)
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.text = InputGlyphs.text(action, joy)
	_bind_buttons[b] = [action, joy]
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func() -> void:
		play_ui_sound("ui_select")
		_begin_capture(action, joy, b))
	return b


func _begin_capture(action: StringName, joy: bool, button: Button) -> void:
	_capture_action = action
	_capture_joy = joy
	_capture_button = button
	button.text = tr("OPT_PRESS_INPUT")


func _input(event: InputEvent) -> void:
	if _capture_action == &"":
		return
	if event is InputEventMouseMotion or not event.is_pressed() or event.is_echo():
		return
	# Escape or a mouse click always cancels, also while waiting for a gamepad that is not there.
	if event is InputEventMouseButton or (event is InputEventKey and event.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_end_capture(false)
		return
	var accepted := false
	if event is InputEventKey and not _capture_joy:
		accepted = true
	elif event is InputEventJoypadButton and _capture_joy:
		accepted = true
	elif event is InputEventJoypadMotion and _capture_joy and absf(event.axis_value) > 0.6:
		accepted = true
	if accepted:
		Settings.rebind_action(_capture_action, event)
		_end_capture(true)
	get_viewport().set_input_as_handled()


func _end_capture(changed: bool) -> void:
	_capture_action = &""
	# A swap can change a second row, so all bindings are shown again.
	for b: Button in _bind_buttons:
		b.text = InputGlyphs.text(_bind_buttons[b][0], _bind_buttons[b][1])
	if _capture_button:
		_capture_button.grab_focus()
	_capture_button = null
	play_ui_sound("ui_select" if changed else "ui_back")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_step_tab(-1)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_step_tab(1)
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_PAGEUP:
			_step_tab(-1)
			return
		if event.keycode == KEY_PAGEDOWN:
			_step_tab(1)
			return
	super(event)


func _on_back() -> void:
	Settings.save_settings()
	super()


func _exit_tree() -> void:
	Settings.save_settings()
