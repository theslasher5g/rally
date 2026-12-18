extends Node
## Dev helper: opens each menu scene, waits a bit and saves a screenshot. Usage:
## godot --rendering-driver vulkan --path . res://tools/preview/menu_shots.tscn -- --out=/tmp/shots

const SCENES := ["main_menu", "select_menu", "mode_menu", "garage_menu", "lobby_menu", "options_menu", "challenges_menu", "achievements_menu", "leaderboard_menu", "post_race"]
var _out := "/tmp/shots"
var _i := 0
var _wait := 0
var _cur: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	_open()


func _open() -> void:
	if SCENES[_i] == "post_race":
		var bg := ColorRect.new()
		bg.color = Color(0.3, 0.5, 0.3)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		_cur = PostRaceMenu.new(PackedStringArray(["Mud Cup - Race 2/4", "1. You   15 pts", "2. Rusty   12 pts"]),
				[["MENU_PLAY", &"next"], ["MENU_BACK", &"menu"]])
	else:
		_cur = load("res://scenes/menu/%s.tscn" % SCENES[_i]).instantiate()
	add_child(_cur)
	_wait = 40


func _process(_d: float) -> void:
	if _cur == null:
		return
	_wait -= 1
	if _wait > 0:
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, SCENES[_i]])
	_cur.queue_free()
	_cur = null
	_i += 1
	if _i >= SCENES.size():
		get_tree().quit()
	else:
		_open.call_deferred()
