class_name Podium
extends Node3D
## Podium scene built far above the track: three stands with placeholder karts (AssetLoader
## swaps in the real kart model later) and an orbiting camera. Used after a race.

const ORIGIN := Vector3(0, 600, 0)
const STAND_HEIGHTS := [1.6, 1.1, 0.7]       # 1st, 2nd, 3rd
const STAND_X := [0.0, -3.2, 3.2]

signal finished

var _cam: CinematicCamera


## `top_ids`: kart ids of 1st, 2nd and 3rd place.
## `drivers`: optional kart_id -> DriverData; the winner plays its `win_pose` animation.
func show_podium(top_ids: Array[int], seconds := 6.0, drivers: Dictionary = {}) -> void:
	position = ORIGIN
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	add_child(light)
	_cam = CinematicCamera.new()
	add_child(_cam)
	_cam.play_orbit(null, seconds, 11.0, 3.5, 0.35, ORIGIN + Vector3(0, 1.0, 0))
	_cam.finished.connect(func() -> void:
		finished.emit()
		queue_free())
	var floor_mi := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(30, 0.4, 30)
	floor_mi.mesh = fm
	floor_mi.position.y = -0.2
	add_child(floor_mi)
	for i in mini(3, top_ids.size()):
		var stand := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.8, STAND_HEIGHTS[i], 2.8)
		stand.mesh = bm
		stand.position = Vector3(STAND_X[i], STAND_HEIGHTS[i] * 0.5, 0)
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color(1, 0.84, 0.2), Color(0.8, 0.82, 0.85), Color(0.8, 0.5, 0.25)][i]
		stand.material_override = m
		add_child(stand)
		var model := AssetLoader.instantiate_model(AssetLoader.kart_model_path("default"), Vector3(1.8, 0.9, 3.2))
		if model != null:
			model.position = Vector3(STAND_X[i], STAND_HEIGHTS[i], 0)
			model.rotation.y = PI * 0.5 * (1.0 if i != 1 else 0.0)
			add_child(model)
		var driver: DriverData = drivers.get(top_ids[i])
		if driver != null:
			_add_driver(driver, i, top_ids[i] == 0)


## Places the driver character on its kart and loops the place-dependent animation:
## winner = equipped pose (local player) or the driver's win_pose, 2nd = idle, 3rd = lose.
func _add_driver(driver: DriverData, place: int, is_local_player: bool) -> void:
	var model := AssetLoader.instantiate_model(AssetLoader.character_model_path(driver.char_id), Vector3(0.6, 1.2, 0.6))
	if model == null:
		return
	model.position = Vector3(STAND_X[place], STAND_HEIGHTS[place] + 0.35, 0.1)
	add_child(model)
	CelMaterial.add_outline(model, 0.015)
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	var anim_name := &"idle"
	if place == 0:
		anim_name = driver.win_pose
		var pose_id := SaveManager.equipped("pose") if is_local_player else ""
		if pose_id != "" and ap.has_animation(pose_id):   # pose_fist | pose_dance | pose_flex
			anim_name = StringName(pose_id)
	elif place == 2:
		anim_name = &"lose"
	if not ap.has_animation(anim_name):
		return
	ap.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	ap.play(anim_name)


func skip() -> void:
	if _cam != null:
		_cam.skip()
