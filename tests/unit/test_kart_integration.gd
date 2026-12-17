extends GutTest
## Runs the real RigidBody kart on the graybox track for a few seconds of physics.

var track: GrayboxTrack
var kart: KartBody


func before_each() -> void:
	track = GrayboxTrack.new()
	add_child_autofree(track)
	kart = KartBody.new()
	kart.stats = load("res://data/karts/kart_default.tres")
	kart.use_local_input = false
	kart.transform = track.start_transform()
	add_child_autofree(kart)


func _run_physics(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func test_kart_settles_on_all_four_wheels() -> void:
	await _run_physics(1.5)
	assert_eq(kart.grounded_wheels, 4)
	assert_gt(kart.global_position.y, 0.2)
	assert_lt(kart.global_position.y, 1.2)
	assert_lt(kart.linear_velocity.length(), 1.0)


func test_throttle_accelerates_forward_along_track() -> void:
	await _run_physics(1.0)
	kart.input.throttle = 1.0
	# The kart drives straight and hits the outer wall after ~2 s, so track the peak speed.
	var peak := 0.0
	for i in 150:
		await get_tree().physics_frame
		peak = maxf(peak, kart.forward_speed)
	assert_gt(peak, 12.0)


func test_steering_changes_heading() -> void:
	await _run_physics(1.0)
	kart.input.throttle = 1.0
	await _run_physics(1.5)
	var heading_before := -kart.global_transform.basis.z
	kart.input.steer = 1.0
	await _run_physics(1.0)
	var heading_after := -kart.global_transform.basis.z
	assert_gt(heading_before.angle_to(heading_after), 0.2)


func test_kart_reads_surface_under_wheels() -> void:
	await _run_physics(1.5)
	assert_eq(kart.surface.id, &"asphalt")


func test_reset_returns_to_spawn() -> void:
	await _run_physics(0.5)
	kart.input.throttle = 1.0
	await _run_physics(1.5)
	kart.reset_to_spawn()
	assert_almost_eq(kart.global_position, kart.spawn_transform.origin, Vector3(0.01, 0.01, 0.01))
	assert_eq(kart.linear_velocity, Vector3.ZERO)


func test_dirt_grows_on_mud_and_resets() -> void:
	var seg := 14
	var t := track.tangent_at(seg)
	kart.global_transform = Transform3D(Basis.looking_at(t, Vector3.UP), track.centerline[seg] + Vector3.UP * 0.8)
	await _run_physics(1.0)
	assert_eq(kart.surface.id, &"mud")
	kart.linear_velocity = t * 20.0
	kart.input.throttle = 1.0
	await _run_physics(0.5)
	assert_gt(kart.dirt, 0.0)
	kart.reset_to_spawn()
	assert_eq(kart.dirt, 0.0)
