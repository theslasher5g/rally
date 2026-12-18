class_name ItemEffectsFx
extends Node3D
## Makes item effects readable on a kart: shield bubble, mud-armor shell, giant / mini scale,
## "steering swapped" ring, tow rope, and expanding shock rings for Air Horn, Radio Call and the
## Chaos Dice. Reads state from KartBody each frame; purely visual.

const GIANT_SCALE := 1.7
const MINI_SCALE := 0.55

var kart: KartBody
## Model node that gets scaled by Monster Wheels / Shrink Ray / Chaos Dice.
var model: Node3D

var _shield: MeshInstance3D
var _armor: MeshInstance3D
var _invert: Node3D
var _rope: MeshInstance3D
var _scale := 1.0
var _t := 0.0


static func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


func _bubble(radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.material_override = _unshaded(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, 0.6, 0.0)
	mi.visible = false
	add_child(mi)
	return mi


func _ready() -> void:
	if kart == null:
		kart = get_parent().get_parent() as KartBody
	_shield = _bubble(1.7, Color(0.35, 0.85, 1.0, 0.32))
	_armor = _bubble(1.5, Color(0.55, 0.35, 0.15, 0.42))
	_invert = Node3D.new()
	_invert.position = Vector3(0.0, 2.1, 0.0)
	_invert.visible = false
	add_child(_invert)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.75
	ring.mesh = torus
	ring.material_override = _unshaded(Color(0.95, 0.2, 0.95, 0.9))
	ring.rotation.x = deg_to_rad(20.0)
	_invert.add_child(ring)
	var lab := Label3D.new()
	lab.text = "<-  ->"
	lab.font_size = 96
	lab.pixel_size = 0.008
	lab.modulate = Color(1.0, 0.5, 1.0)
	lab.outline_modulate = Color(0.3, 0.0, 0.3)
	lab.outline_size = 24
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.position = Vector3(0.0, 0.9, 0.0)
	_invert.add_child(lab)
	_rope = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 1.0)
	_rope.mesh = bm
	_rope.material_override = _unshaded(Color(0.9, 0.7, 0.3, 1.0))
	_rope.top_level = true
	_rope.visible = false
	add_child(_rope)
	EventBus.item_effect_started.connect(_on_effect)


func _process(delta: float) -> void:
	if kart == null:
		return
	_t += delta
	var fx := kart.fx
	_shield.visible = kart.shield_time > 0.0
	if _shield.visible:
		var blink := 1.0 if kart.shield_time > 2.0 else (0.5 + 0.5 * sin(_t * 18.0))
		_shield.scale = Vector3.ONE * (1.0 + 0.05 * sin(_t * 6.0)) * blink
	_armor.visible = fx.armor > 0.0 and fx.armor_hits > 0
	if _armor.visible:
		_armor.scale = Vector3.ONE * (0.95 + 0.04 * float(fx.armor_hits) + 0.03 * sin(_t * 5.0))
	_invert.visible = fx.invert > 0.0
	if _invert.visible:
		_invert.rotation.y += delta * 6.0
	var target := 1.0
	if fx.giant > 0.0:
		target = GIANT_SCALE
	elif fx.mini > 0.0:
		target = MINI_SCALE
	_scale = lerpf(_scale, target, clampf(8.0 * delta, 0.0, 1.0))
	if model != null:
		model.scale = Vector3.ONE * _scale
	_update_rope()


func _update_rope() -> void:
	var other := kart.tow_target
	_rope.visible = other != null and is_instance_valid(other)
	if not _rope.visible:
		return
	var a := kart.global_position + Vector3.UP * 0.5
	var b := other.global_position + Vector3.UP * 0.5
	var d := a.distance_to(b)
	if d < 0.5:
		_rope.visible = false
		return
	_rope.global_position = (a + b) * 0.5
	_rope.look_at(b, Vector3.UP)
	_rope.scale = Vector3(1.0, 1.0, d)


func _on_effect(kart_id: int, effect: StringName) -> void:
	if kart == null or kart_id != kart.kart_id:
		return
	match effect:
		&"air_horn":
			shock_ring(Color(1.0, 0.95, 0.5), 24.0)
		&"radio_ping":
			shock_ring(Color(0.4, 1.0, 0.5), 14.0)
		&"chaos_show":
			shock_ring(Color(0.85, 0.3, 1.0), 30.0)


## Expanding ring on the ground around the kart (does not follow it).
func shock_ring(color: Color, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	mi.mesh = torus
	var mat := _unshaded(color)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	mi.global_position = kart.global_position + Vector3.UP * 0.4
	mi.scale = Vector3.ONE * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, radius * 0.25, radius), 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_callback(mi.queue_free)
