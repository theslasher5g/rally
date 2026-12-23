class_name KartVisual
extends Node3D
## Visual representation of a KartBody: model (final GLB or generated placeholder), spring-driven
## wheels, body roll/pitch wobble, swinging antenna and squash & stretch on landing.
## The final GLB must contain nodes Wheel_FL/FR/RL/RR (pivot = wheel center) and Antenna
## (pivot = base) as specified in docs/ASSET_REQUESTS.md; missing nodes are generated.

const KART_LAYER := 2
const WHEEL_NAMES: Array[String] = ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]
const RIDE_HEIGHT := KartBody.REST_LENGTH - KartBody.SAG
## Model origin sits on the ground (asset contract); the body origin is this high above it.
const GROUND_OFFSET := KartBody.MOUNT_Y - RIDE_HEIGHT - KartBody.WHEEL_RADIUS

@export var kart: KartBody
@export var model_id: String = "default"
## Equipped garage parts (slot -> part id); applied after the model is built.
var cosmetics: Dictionary = {}
## Asset id of the driver sitting in the kart (assets/characters/<id>); "" = empty seat.
var driver_char_id := ""
## True for karts steered on this machine: real headlight beams, longer tracks, full particle count.
var is_local := false

var _model: Node3D
var _wheels: Array[Node3D] = []
var _wheel_rest_y: Array[float] = []
const REV_SPIN_RATE := 45.0   # rad/s, rear wheels while revving
var _wheel_roll: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _front_steer := 0.0
var _antenna: Node3D
var _antenna_angle := Vector2.ZERO
var _antenna_vel := Vector2.ZERO
var _roll := 0.0
var _pitch := 0.0
var _squash := 0.0
var _sink := 0.0
var _wobble_t := 0.0
var _last_velocity := Vector3.ZERO
var _local_accel := Vector3.ZERO


func _ready() -> void:
	if kart == null:
		kart = get_parent() as KartBody
	_build_model()
	EventBus.kart_landed.connect(_on_kart_landed)


func _build_model() -> void:
	var path := AssetLoader.kart_model_path(model_id)
	var has_real := AssetLoader.has_asset(path)
	_model = AssetLoader.instantiate_model(path, Vector3(1.1, 0.35, 1.9))
	if not has_real:
		_model.position.y = 0.35   # placeholder body sits on top of the wheels
	var holder := Node3D.new()
	holder.name = "ModelHolder"
	holder.position.y = GROUND_OFFSET
	add_child(holder)
	holder.add_child(_model)
	_holder = holder
	for i in 4:
		var wheel := _model.find_child(WHEEL_NAMES[i], true, false) as Node3D
		if wheel == null:
			# Two-wheelers ship Wheel_F / Wheel_R: front and rear share one node, no extra placeholder wheels.
			wheel = _model.find_child("Wheel_F" if i < 2 else "Wheel_R", true, false) as Node3D
		if wheel == null:
			wheel = _make_placeholder_wheel(i)
			holder.add_child(wheel)
		_wheels.append(wheel)
		_wheel_rest_y.append(wheel.position.y)
	_antenna = _model.find_child("Antenna", true, false) as Node3D
	if _antenna == null:
		_antenna = _make_placeholder_antenna()
		holder.add_child(_antenna)
		var am := CelMaterial.make_solid(Color(1.0, 0.85, 0.1))
		_materials.append(am)
		CelMaterial.apply_to_meshes(_antenna, am)
	_apply_materials(has_real)
	if not cosmetics.is_empty():
		KartCosmetics.apply(_model, cosmetics, _body_material if has_real else null)
	_add_driver(holder)
	# Own render layer: tyre track decals (layer 1) must not be projected onto the karts.
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = KART_LAYER
	var fx := KartFx.new()
	fx.name = "KartFx"
	fx.kart = kart
	fx.is_local = is_local
	fx.materials = _materials
	add_child(fx)
	var ifx := ItemEffectsFx.new()
	ifx.name = "ItemEffectsFx"
	ifx.kart = kart
	ifx.model = _model
	add_child(ifx)


var _holder: Node3D
const DRIVER_HEIGHT := 0.95
const DRIVER_SEAT := Vector3(0.0, 0.32, 0.12)


## Seats the chosen driver in the kart: scaled to a fixed height, feet/hips on the seat,
## idle animation looping. Falls back to the default driver so the seat is never empty.
func _add_driver(holder: Node3D) -> void:
	var id := driver_char_id if driver_char_id != "" else "rusty"
	var path := AssetLoader.character_model_path(id)
	var anim_path := AssetLoader.character_anim_path(id)
	if AssetLoader.has_asset(anim_path):
		path = anim_path        # same skeleton and mesh plus the sit/steer/drift/boost clips
	if not AssetLoader.has_asset(path):
		return
	var drv := AssetLoader.instantiate_model(path, Vector3(0.6, 1.2, 0.6))
	drv.name = "Driver"
	holder.add_child(drv)
	var aabb := AABB()
	var first := true
	for mi in drv.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b := drv.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	if not first and aabb.size.y > 0.01:
		var k := DRIVER_HEIGHT / aabb.size.y
		drv.scale = Vector3.ONE * k
		drv.position = DRIVER_SEAT - Vector3((aabb.position.x + aabb.size.x * 0.5) * k, aabb.position.y * k, (aabb.position.z + aabb.size.z * 0.5) * k)
	else:
		drv.position = DRIVER_SEAT
	CelMaterial.add_outline(drv, 0.02)
	if DriverAnimator.attach(drv, kart) != null:
		return
	var ap := drv.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation("idle"):
		var a := ap.get_animation("idle")
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR
		ap.play("idle")
var _materials: Array[ShaderMaterial] = []
var _body_material: ShaderMaterial


## Cel + outline materials. The final GLB gets its Albedo/Normal/ORM maps; placeholders are solid red.
## Every kart owns its materials so dirt accumulates per kart. Wheels get the same treatment.
func _apply_materials(has_real: bool) -> void:
	var mat: ShaderMaterial
	if has_real:
		var albedo := AssetLoader.load_texture(AssetLoader.kart_texture_path(model_id, "albedo"))
		var normal := AssetLoader.load_texture(AssetLoader.kart_texture_path(model_id, "normal"), Vector2i(8, 8), Color(0.5, 0.5, 1.0))
		var orm := AssetLoader.load_texture(AssetLoader.kart_texture_path(model_id, "orm"), Vector2i(8, 8), Color(1.0, 0.8, 0.0))
		var mask := AssetLoader.load_texture_or(AssetLoader.dirt_mask_path("mud"),
			func() -> Texture2D: return PlaceholderTextures.noise_mask())
		mat = CelMaterial.make_kart(albedo, normal, orm, mask)
	else:
		mat = CelMaterial.make_solid(Color(0.9, 0.25, 0.12))
		mat.set_shader_parameter("dirt_mask", PlaceholderTextures.noise_mask())
	_body_material = mat
	_materials.append(mat)
	CelMaterial.apply_to_meshes(_model, mat)
	for w in _wheels:
		if w.get_parent() == _holder:
			var wm := CelMaterial.make_solid(Color(0.12, 0.12, 0.13))
			wm.set_shader_parameter("dirt_mask", PlaceholderTextures.noise_mask())
			_materials.append(wm)
			CelMaterial.apply_to_meshes(w, wm)



func _make_placeholder_wheel(index: int) -> Node3D:
	var mount := KartBody.WHEEL_MOUNTS[index]
	var pivot := Node3D.new()
	pivot.name = WHEEL_NAMES[index]
	pivot.position = Vector3(mount.x, KartBody.WHEEL_RADIUS, mount.z)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = KartBody.WHEEL_RADIUS
	cyl.bottom_radius = KartBody.WHEEL_RADIUS
	cyl.height = 0.28
	mi.mesh = cyl
	mi.rotation.z = PI * 0.5   # cylinder axis along X
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.12)
	mi.material_override = mat
	# A light stripe so wheel rotation is visible on the placeholder.
	var stripe := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 0.08, 0.5)
	stripe.mesh = box
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.9, 0.9, 0.9)
	stripe.material_override = smat
	pivot.add_child(mi)
	pivot.add_child(stripe)
	return pivot


func _make_placeholder_antenna() -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Antenna"
	pivot.position = Vector3(0.45, 0.6, 0.75)
	var mast := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.9, 0.03)
	mast.mesh = box
	mast.position.y = 0.45
	var flag := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.02, 0.18, 0.28)
	flag.mesh = fbox
	flag.position = Vector3(0, 0.82, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.1)
	mast.material_override = mat
	flag.material_override = mat
	pivot.add_child(mast)
	pivot.add_child(flag)
	return pivot


func _physics_process(delta: float) -> void:
	if kart == null or _wheels.is_empty():
		return
	var vel := kart.linear_velocity
	var world_accel := (vel - _last_velocity) / maxf(delta, 0.0001)
	_last_velocity = vel
	_local_accel = _local_accel.lerp(kart.global_transform.basis.inverse() * world_accel, clampf(10.0 * delta, 0.0, 1.0))
	_update_wheels(delta)
	_update_body(delta)
	_update_antenna(delta)


func _update_wheels(delta: float) -> void:
	var steer_target := -kart.input.steer * 0.45
	_front_steer = lerpf(_front_steer, steer_target, clampf(12.0 * delta, 0.0, 1.0))
	for i in 4:
		var wheel := _wheels[i]
		wheel.position.y = _wheel_rest_y[i] + (kart.wheel_spring_length[i] - RIDE_HEIGHT)
		var rev_rate := REV_SPIN_RATE if (kart.is_revving() and i >= 2) else 0.0   # rear wheels spin on the spot
		_wheel_roll[i] = fposmod(_wheel_roll[i] - kart.forward_speed * delta / KartBody.WHEEL_RADIUS - rev_rate * delta, TAU)
		var steer_angle := _front_steer if i < 2 else 0.0
		wheel.basis = Basis(Vector3.UP, steer_angle) * Basis(Vector3.RIGHT, _wheel_roll[i])


func _update_body(delta: float) -> void:
	# Lean outwards in corners, nose dips under braking, squats when accelerating.
	var target_roll := clampf(_local_accel.x * 0.012, -0.12, 0.12)
	var target_pitch := clampf(-_local_accel.z * 0.006, -0.08, 0.08)
	if kart.drift.active:
		target_roll += -kart.drift.direction * 0.2   # lean into the drift
	var lean := deg_to_rad(kart.stats.lean_max_deg) if kart.stats != null else 0.0
	if lean > 0.0:
		# Motorbikes lean into the corner instead of rolling outwards.
		var into := kart.drift.direction if kart.drift.active else kart.input.steer
		target_roll = -into * lean * clampf(kart.forward_speed / 15.0, 0.0, 1.0)
	_roll = lerpf(_roll, target_roll, clampf(8.0 * delta, 0.0, 1.0))
	_pitch = lerpf(_pitch, target_pitch, clampf(8.0 * delta, 0.0, 1.0))
	_squash = lerpf(_squash, 0.0, clampf(9.0 * delta, 0.0, 1.0))
	var sy := 1.0 - _squash
	var sxz := 1.0 + _squash * 0.5
	var spin := 0.0
	if kart.trick.performing:
		spin = TAU * ease(kart.trick.spin_progress, -1.5)   # full barrel/yaw flip during a trick
	elif kart.stun_time > 0.0:
		spin = TAU * 2.0 * (1.0 - kart.stun_time / 1.3)     # visual spin-out after a hit
	# Mud / shallow water: the kart sinks in and wobbles as the wheels dig through the muck.
	var target_sink := kart.surface.sink_depth if kart.grounded_wheels > 0 else 0.0
	_sink = lerpf(_sink, target_sink, clampf(5.0 * delta, 0.0, 1.0))
	_wobble_t += delta * (6.0 + absf(kart.forward_speed) * 0.5)
	var wobble := _sink * clampf(absf(kart.forward_speed) / 12.0, 0.0, 1.0)
	var roll := _roll + sin(_wobble_t) * wobble * 0.8
	var pitch := _pitch + sin(_wobble_t * 0.7 + 1.3) * wobble * 0.5
	_holder.position.y = -_sink
	_holder.basis = Basis.from_euler(Vector3(pitch, spin, roll)).scaled(Vector3(sxz, sy, sxz))


func _update_antenna(delta: float) -> void:
	# Damped spring driven by the kart's acceleration (x = roll axis, y = pitch axis).
	var drive := Vector2(_local_accel.x, _local_accel.z) * 0.02
	var k := 60.0
	var c := 5.0
	_antenna_vel += (-k * _antenna_angle - c * _antenna_vel + drive * 60.0) * delta
	_antenna_angle += _antenna_vel * delta
	_antenna_angle = _antenna_angle.clamp(Vector2(-0.8, -0.8), Vector2(0.8, 0.8))
	_antenna.rotation = Vector3(_antenna_angle.y, 0.0, -_antenna_angle.x)


func _on_kart_landed(id: int, impact: float) -> void:
	if kart and id == kart.kart_id:
		_squash = clampf(impact * 0.03, 0.05, 0.3)
