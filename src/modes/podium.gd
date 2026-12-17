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
		model.position = Vector3(STAND_X[i], STAND_HEIGHTS[i], 0)
		model.rotation.y = PI * 0.5 * (1.0 if i != 1 else 0.0)
		add_child(model)
		var driver: DriverData = drivers.get(top_ids[i])
		var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if driver != null and ap != null and i == 0 and ap.has_animation(driver.win_pose):
			ap.play(driver.win_pose)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	add_child(light)
	_cam = CinematicCamera.new()
	add_child(_cam)
	_cam.play_orbit(null, seconds, 11.0, 3.5, 0.35, ORIGIN + Vector3(0, 1.0, 0))
	_cam.finished.connect(func() -> void:
		finished.emit()
		queue_free())


func skip() -> void:
	if _cam != null:
		_cam.skip()
