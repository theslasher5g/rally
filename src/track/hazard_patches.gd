class_name HazardPatches
extends Node3D
## Avoidance fields (sand, ice, dust, leaves) on the road: slow or slippery patches with a hard
## edge and a warning sign in front. Models: assets/tracks/surfaces/hazard_patch_<name>_<small|large|strip>.glb,
## sign prop_warning_<name>.glb. Surface physics come from the `surface_id` meta of the collision body,
## exactly like the Road_/Ground_ meshes of a track. Placement is deterministic (no seed needed).

## Track id -> surface of its fields. Tracks that are not listed get none.
const TRACK_SURFACE := {
	&"canyon": &"sand", &"savanna": &"sand", &"glacier": &"ice", &"nordic": &"ice",
	&"quarry": &"dust", &"quarry_floodlight": &"dust", &"volcano": &"dust",
	&"village": &"leaves", &"village_fog": &"leaves", &"jungle": &"leaves",
}
## Position along the lap (0..1), size, lateral offset in half road widths (-1 left .. 1 right).
const LAYOUT := [
	[0.16, "small", -0.45], [0.31, "strip", 0.0], [0.47, "large", 0.4],
	[0.62, "small", 0.35], [0.78, "strip", 0.0], [0.90, "small", -0.4],
]
const WARNING_DISTANCE := 3         # path indices before the field
const LIFT := 0.03

var path: TrackPath


## Adds the fields of `track_id` below `parent`; nothing for open tracks or unlisted ids.
static func build(parent: Node, track_id: StringName, track_path: TrackPath) -> HazardPatches:
	var surface: StringName = TRACK_SURFACE.get(track_id, &"")
	if surface == &"" or track_path == null or track_path.open or track_path.count < 40:
		return null
	var hp := HazardPatches.new()
	hp.name = "HazardPatches"
	hp.path = track_path
	parent.add_child(hp)
	hp._populate(surface)
	return hp


func _populate(surface: StringName) -> void:
	for entry in LAYOUT:
		var size_name: String = entry[1]
		var model := "%s/tracks/surfaces/hazard_patch_%s_%s.glb" % [AssetLoader.ROOT, surface, size_name]
		if not AssetLoader.has_asset(model):
			continue
		var i := wrap_index(int(float(entry[0]) * path.count))
		var offset: float = float(entry[2]) * path.half_width * 0.6
		var node := _spawn(model, i, offset, surface)
		if node == null:
			continue
		var sign_path := "%s/tracks/surfaces/prop_warning_%s.glb" % [AssetLoader.ROOT, surface]
		if AssetLoader.has_asset(sign_path):
			var before := wrap_index(i - WARNING_DISTANCE)
			var side := signf(offset) if absf(offset) > 0.1 else 1.0
			_spawn(sign_path, before, side * (path.half_width + 1.2), &"", false)


func wrap_index(i: int) -> int:
	return path.wrap_index(i)


func _spawn(model_path: String, index: int, lateral: float, surface: StringName, collide := true) -> Node3D:
	var inst := AssetLoader.instantiate_model(model_path, Vector3(6, 0.2, 6))
	if inst == null:
		return null
	add_child(inst)
	var pos := path.point(index) + path.right(index) * lateral + Vector3.UP * LIFT
	var fwd := path.tangent(index)
	inst.global_transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP), pos)
	if collide:
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.set_meta(&"surface_id", surface)
			var cs := CollisionShape3D.new()
			var shape := m.mesh.create_trimesh_shape()
			shape.backface_collision = true
			cs.shape = shape
			body.add_child(cs)
			m.add_child(body)
	return inst
