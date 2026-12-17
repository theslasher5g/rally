class_name GhostPlayer
extends Node3D
## Plays back a recorded run as a translucent kart without collision. The model comes from
## AssetLoader (placeholder box until the real kart GLB exists).

var race: RaceManager
var samples := PackedFloat32Array()


func _ready() -> void:
	var model := AssetLoader.instantiate_model(AssetLoader.kart_model_path("default"), Vector3(1.8, 0.9, 3.2))
	add_child(model)
	_make_translucent(model)
	visible = false


func _process(_delta: float) -> void:
	if race == null or samples.size() < 8 or race.state == RaceManager.State.WAITING:
		return
	var f := maxf(race.race_time, 0.0) / GhostRecorder.INTERVAL
	var i := int(f)
	if (i + 1) * 4 + 3 >= samples.size():
		visible = false
		return
	var t := f - float(i)
	var a := Vector3(samples[i * 4], samples[i * 4 + 1], samples[i * 4 + 2])
	var b := Vector3(samples[i * 4 + 4], samples[i * 4 + 5], samples[i * 4 + 6])
	position = a.lerp(b, t)
	rotation.y = lerp_angle(samples[i * 4 + 3], samples[i * 4 + 7], t)
	visible = true


func _make_translucent(node: Node) -> void:
	if node is MeshInstance3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.5, 0.8, 1.0, 0.4)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		(node as MeshInstance3D).material_override = m
	for c in node.get_children():
		_make_translucent(c)
