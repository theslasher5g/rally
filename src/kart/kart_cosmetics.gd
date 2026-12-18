class_name KartCosmetics
extends RefCounted
## Applies equipped garage parts (tires, spoiler, paint, sticker) to a kart model.
## Part models live in /assets/parts (see AssetLoader.part_model_path); missing assets are skipped
## so the default kart look is kept.

const DEFAULT_TIRES := "tires_default"
const DEFAULT_SPOILER := "spoiler_default"
## Source size of the delivered tire GLBs (radius in meters).
const TIRE_PART_RADIUS := 0.25
const WHEEL_NODES: Array[String] = ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR", "Wheel_F", "Wheel_R"]


## `equipped`: slot -> part id (e.g. {"tires": "tires_drift", "paint": "paint_gold"}).
## `kart_material`: the kart body ShaderMaterial (paint tint), may be null.
static func apply(model: Node3D, equipped: Dictionary, kart_material: ShaderMaterial = null) -> void:
	if model == null or equipped.is_empty():
		return
	_apply_paint(str(equipped.get("paint", "")), kart_material)
	_apply_tires(model, str(equipped.get("tires", "")))
	_apply_spoiler(model, str(equipped.get("spoiler", "")))
	_apply_sticker(model, str(equipped.get("sticker", "")))


static func _apply_paint(id: String, mat: ShaderMaterial) -> void:
	if mat == null:
		return
	var part := KartBuild.load_part(id)
	mat.set_shader_parameter("base_color", part.color if part != null else Color.WHITE)


static func _apply_tires(model: Node3D, id: String) -> void:
	if id == "" or id == DEFAULT_TIRES:
		return
	var path := AssetLoader.part_model_path(id)
	if not AssetLoader.has_asset(path):
		return
	for wn in WHEEL_NODES:
		var wheel := model.find_child(wn, true, false) as Node3D
		if wheel == null:
			continue
		var radius := _wheel_radius(wheel)
		_hide_meshes(wheel)
		var tire := AssetLoader.instantiate_model(path)
		tire.name = "TirePart"
		tire.scale = Vector3.ONE * (radius / TIRE_PART_RADIUS)
		wheel.add_child(tire)


static func _apply_spoiler(model: Node3D, id: String) -> void:
	if id == "" or id == DEFAULT_SPOILER:
		return
	var path := AssetLoader.part_model_path(id)
	var anchor := _find_spoiler_anchor(model)
	if anchor == null or not AssetLoader.has_asset(path):
		return
	# Base spoiler must disappear completely (anchor itself and all nested meshes),
	# otherwise the new part overlaps it.
	_hide_meshes(anchor)
	var spoiler := AssetLoader.instantiate_model(path)
	spoiler.name = "SpoilerPart"
	anchor.add_child(spoiler)


## Finds the base spoiler node: exact "Spoiler" first, then any node whose name contains "spoiler".
static func _find_spoiler_anchor(model: Node3D) -> Node3D:
	var exact := model.find_child("Spoiler", true, false) as Node3D
	if exact != null:
		return exact
	return model.find_child("*poiler*", true, false) as Node3D


## Removes the base look under `root`: nested meshes are hidden, a mesh on the root itself is
## emptied (not hidden) so the new part added as its child stays visible.
static func _hide_meshes(root: Node) -> void:
	if root is MeshInstance3D:
		(root as MeshInstance3D).mesh = null
	for c in root.get_children():
		_hide_nested(c)


static func _hide_nested(node: Node) -> void:
	if node.name == "SpoilerPart" or node.name == "TirePart":
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).visible = false
	for c in node.get_children():
		_hide_nested(c)


## Projects the sticker texture onto the hood with a Decal.
static func _apply_sticker(model: Node3D, id: String) -> void:
	if id == "":
		return
	var path := AssetLoader.sticker_path(id)
	if not AssetLoader.has_asset(path):
		return
	var decal := Decal.new()
	decal.name = "StickerDecal"
	decal.texture_albedo = load(path)
	decal.size = Vector3(0.55, 1.6, 0.55)
	decal.position = Vector3(0.0, 0.6, -0.35)
	model.add_child(decal)


static func _wheel_radius(wheel: Node3D) -> float:
	var r := 0.0
	if wheel is MeshInstance3D:
		var ws := (wheel as MeshInstance3D).get_aabb().size
		r = maxf(ws.y, ws.z) * 0.5
	for c in wheel.get_children():
		if c is MeshInstance3D:
			var s := (c as MeshInstance3D).get_aabb().size
			r = maxf(r, maxf(s.y, s.z) * 0.5)
	return r if r > 0.05 else TIRE_PART_RADIUS


## Currently equipped parts of the local player (from the save file).
static func from_save() -> Dictionary:
	return (SaveManager.data.get("equipped", {}) as Dictionary).duplicate()
