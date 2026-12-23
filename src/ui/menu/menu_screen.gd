class_name MenuScreen
extends Control
## Base class for all menu screens: applies the comic theme, draws the backdrop, plays UI sounds,
## handles "back" (ui_cancel / B button) and keeps controller focus valid.
## Subclasses override `_build(root)` and `_first_focus()`.

const MAIN_MENU := "res://scenes/menu/main_menu.tscn"
const OPTIONS_MENU := "res://scenes/menu/options_menu.tscn"
const SELECT_MENU := "res://scenes/menu/select_menu.tscn"
const LOBBY_MENU := "res://scenes/menu/lobby_menu.tscn"
const MODE_MENU := "res://scenes/menu/mode_menu.tscn"
const GARAGE_MENU := "res://scenes/menu/garage_menu.tscn"
const ACHIEVEMENTS_MENU := "res://scenes/menu/achievements_menu.tscn"
const CHALLENGES_MENU := "res://scenes/menu/challenges_menu.tscn"
const LEADERBOARD_MENU := "res://scenes/menu/leaderboard_menu.tscn"
## Scene opened by "Start race". The M3 race flow replaces this single constant.
const RACE_SCENE := "res://scenes/race_test.tscn"

## Emitted instead of a scene change when the screen runs as an overlay (options in the pause menu).
signal closed

## True = opened on top of a race: keeps the race music and only closes on "back".
var overlay := false
## Scene to open when "back" is pressed. Empty = back does nothing (main menu).
var back_scene := ""
## Set by subclasses before `super()` in `_ready`:
## `title_key` != "" gives the framed layout (big title, dark panel with checker header, footer hints);
## `bg_name` selects the backdrop composition.
var title_key := ""
var bg_name := ""
## Localization key of the footer's centre text; KEY_PAD is used while a gamepad is in hand.
var footer_hint := ""
var _last_focus: Control
var _stage: Control



func _ready() -> void:
	theme = ComicTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_assemble()
	if AudioManager.music != null and not overlay:
		AudioManager.music.play_single(&"menu")
	EventBus.locale_changed.connect(_on_locale_changed)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_pop_in(_stage)
	_grab_initial_focus.call_deferred()


## Builds backdrop, stage (frame/title/footer) and the subclass content. Also used on language change.
func _assemble() -> void:
	var backdrop := ComicBackdrop.new()
	backdrop.bg_name = bg_name
	add_child(backdrop)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var content: Control
	if title_key != "":
		content = _build_frame()
	else:
		var m := MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right"]:
			m.add_theme_constant_override("margin_" + side, 90)
		for side in ["top", "bottom"]:
			m.add_theme_constant_override("margin_" + side, 60)
		_stage.add_child(m)
		content = m
	_build(content)


## Dark panel with checker header and divider, cream title overlapping its top edge and the
## hint footer. Returns the content area for `_build`.
func _build_frame() -> Control:
	var content := MenuFrame.build(_stage, tr(title_key))
	var footer := HintFooter.new()
	footer.center_key = footer_hint
	footer.back_pressed.connect(func() -> void:
		play_ui_sound("ui_back")
		_on_back())
	_stage.add_child(footer)
	return content


func _build(_root: Control) -> void:
	pass


func _first_focus() -> Control:
	return null


func _on_back() -> void:
	if overlay:
		closed.emit()
	elif back_scene != "":
		go(back_scene)


## Opens another screen behind the wipe. `track` adds the loading card (race start).
func go(scene_path: String, track: TrackData = null) -> void:
	ScreenWipe.go(get_tree(), scene_path, track)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		play_ui_sound("ui_back")
		_on_back()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		# Controller or keyboard input while nothing is focused (e.g. after a mouse click): recover focus.
		if get_viewport().gui_get_focus_owner() == null and event.is_pressed() \
				and (event.is_action("ui_down") or event.is_action("ui_up") or event.is_action("ui_accept")
				or event.is_action("ui_left") or event.is_action("ui_right")):
			_grab_initial_focus()
			get_viewport().set_input_as_handled()


## Creates a themed, focusable button that plays UI sounds.
func make_button(text_key: String, on_press: Callable, min_width := 460, icon_name := "") -> Button:
	var b := Button.new()
	b.text = tr(text_key).to_upper()
	b.custom_minimum_size = Vector2(min_width, 80)
	if icon_name != "":
		set_button_icon(b, icon_name)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void:
		play_ui_sound("ui_select")
		on_press.call())
	b.mouse_entered.connect(b.grab_focus)
	pop_on_focus(b)
	return b


## Kit icon (ui_<name>.png) at the left of a button; no-op when the texture is missing.
static func set_button_icon(b: Button, icon_name: String) -> void:
	var path := AssetLoader.ui_path(icon_name)
	if not AssetLoader.has_asset(path):
		return
	b.icon = load(path)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", 64)
	b.add_theme_constant_override("h_separation", 14)


## Comic "pop": the focused control grows and tilts slightly, then settles back.
static func pop_on_focus(c: Control) -> void:
	c.focus_entered.connect(func() -> void:
		c.pivot_offset = c.size / 2.0
		var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2(1.018, 1.018), 0.16)
		tw.tween_property(c, "rotation_degrees", -0.35, 0.16))
	c.focus_exited.connect(func() -> void:
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "scale", Vector2.ONE, 0.12)
		tw.tween_property(c, "rotation_degrees", 0.0, 0.12))


func make_label(text_key: String, variation := "") -> Label:
	var l := Label.new()
	l.text = tr(text_key)
	if variation != "":
		l.theme_type_variation = variation
	return l


func play_ui_sound(sfx_name: String) -> void:
	AudioManager.play_sfx(StringName(sfx_name), "UI")


func _grab_initial_focus() -> void:
	var c := _first_focus()
	if c and c.is_inside_tree():
		c.grab_focus()


func _on_focus_changed(control: Control) -> void:
	if control != null and _last_focus != null and control != _last_focus and is_ancestor_of(control):
		play_ui_sound("ui_move")
	_last_focus = control


func _on_locale_changed(_locale: String) -> void:
	# Rebuild so every string is re-translated.
	for child in get_children():
		child.queue_free()
	_last_focus = null
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_assemble()
	_grab_initial_focus.call_deferred()


func _pop_in(node: Control) -> void:
	node.pivot_offset = get_viewport_rect().size / 2.0
	node.scale = Vector2(0.94, 0.94)
	node.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.28)
	tw.tween_property(node, "modulate:a", 1.0, 0.18)
