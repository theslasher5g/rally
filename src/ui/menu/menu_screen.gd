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

## Scene to open when "back" is pressed. Empty = back does nothing (main menu).
var back_scene := ""
var _last_focus: Control


func _ready() -> void:
	theme = ComicTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ComicBackdrop.new())
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		root.add_theme_constant_override("margin_" + side, 90)
	for side in ["top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, 60)
	add_child(root)
	_build(root)
	EventBus.locale_changed.connect(_on_locale_changed)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_pop_in(root)
	_grab_initial_focus.call_deferred()


func _build(_root: Control) -> void:
	pass


func _first_focus() -> Control:
	return null


func _on_back() -> void:
	if back_scene != "":
		go(back_scene)


func go(scene_path: String) -> void:
	play_ui_sound("ui_select")
	get_tree().change_scene_to_file(scene_path)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		play_ui_sound("ui_back")
		_on_back()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		# Controller or keyboard input while nothing is focused (e.g. after a mouse click): recover focus.
		if get_viewport().gui_get_focus_owner() == null and event.is_pressed() \
				and (event.is_action("ui_down") or event.is_action("ui_up") or event.is_action("ui_accept")):
			_grab_initial_focus()
			get_viewport().set_input_as_handled()


## Creates a themed, focusable button that plays UI sounds.
func make_button(text_key: String, on_press: Callable, min_width := 460) -> Button:
	var b := Button.new()
	b.text = tr(text_key)
	b.custom_minimum_size = Vector2(min_width, 78)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void:
		play_ui_sound("ui_select")
		on_press.call())
	b.mouse_entered.connect(b.grab_focus)
	pop_on_focus(b)
	return b


## Comic "pop": the focused control grows and tilts slightly, then settles back.
static func pop_on_focus(c: Control) -> void:
	c.focus_entered.connect(func() -> void:
		c.pivot_offset = c.size / 2.0
		var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2(1.06, 1.06), 0.16)
		tw.tween_property(c, "rotation_degrees", -1.2, 0.16))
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
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		root.add_theme_constant_override("margin_" + side, 90)
	for side in ["top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, 60)
	add_child(ComicBackdrop.new())
	add_child(root)
	_build(root)
	_grab_initial_focus.call_deferred()


func _pop_in(node: Control) -> void:
	node.pivot_offset = get_viewport_rect().size / 2.0
	node.scale = Vector2(0.94, 0.94)
	node.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.28)
	tw.tween_property(node, "modulate:a", 1.0, 0.18)
