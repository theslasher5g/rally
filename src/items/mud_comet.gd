class_name MudComet
extends HomingRocket
## Mud Comet (comeback item): a heavy comet that always hunts the 1st place kart. It flies over
## walls, cannot be reflected and splashes everybody close to the target. Shield, Mud Armor and
## the Air Horn are the answers to it; the victim gets a warning when it is launched.

const SPLASH_RADIUS := 9.0

var warned := false


func _init() -> void:
	super._init()
	item_id = &"mud_comet"
	color = Color(0.55, 0.32, 0.12)
	lifetime = 20.0
	turn_rate = 5.5
	speed = 74.0
	hit_radius = 2.4
	reflectable = false


func _step(delta: float) -> void:
	if not warned and target != null and is_instance_valid(target):
		warned = true
		EventBus.item_effect_started.emit(target.kart_id, &"comet_warning")
	# Flies over everything: only steering and ground snapping, no wall check.
	if target != null and is_instance_valid(target):
		var want := target.global_position - global_position
		want.y = 0.0
		if want.length() > 0.1:
			var angle := direction.signed_angle_to(want.normalized(), Vector3.UP)
			var step := clampf(angle, -turn_rate * delta, turn_rate * delta)
			direction = direction.rotated(Vector3.UP, step).normalized()
	global_position += direction * speed * delta
	# Stay above the field on the way and dive onto the target at the end.
	var near := target != null and is_instance_valid(target) and target.global_position.distance_to(global_position) < 30.0
	if near:
		global_position.y = move_toward(global_position.y, target.global_position.y + 0.8, 40.0 * delta)
	else:
		snap_to_ground(3.5)
	look_at(global_position + direction, Vector3.UP)


func _on_kart_hit(kart: KartBody) -> void:
	if kart.kart_id == owner_id:
		return
	if target != null and is_instance_valid(target) and kart != target:
		return          # it is meant for the leader: fly over everybody else
	var center := kart.global_position
	for k in karts:
		var o := k as KartBody
		if o == null or not is_instance_valid(o) or o.kart_id == owner_id:
			continue
		if o != kart and o.global_position.distance_to(center) > SPLASH_RADIUS:
			continue
		o.last_attacker_id = owner_id
		if o.apply_hit(item_id, 2.2 if o == kart else 1.4):
			o.dirt = 1.0
	_explode()
