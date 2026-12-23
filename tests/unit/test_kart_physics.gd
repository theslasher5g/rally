extends GutTest

var stats: KartStats
var asphalt: SurfaceType
var mud: SurfaceType
var ice: SurfaceType


func before_each() -> void:
	stats = load("res://data/karts/kart_default.tres")
	asphalt = load("res://data/surfaces/asphalt.tres")
	mud = load("res://data/surfaces/mud.tres")
	ice = load("res://data/surfaces/ice.tres")


func test_accelerates_from_standstill() -> void:
	assert_gt(KartPhysics.longitudinal_accel(0.0, 1.0, 0.0, stats, asphalt, false), 5.0)


func test_no_throttle_means_no_drive_force() -> void:
	assert_true(KartPhysics.longitudinal_accel(10.0, 0.0, 0.0, stats, asphalt, false) <= 0.0)


func test_acceleration_fades_out_at_top_speed() -> void:
	var top := KartPhysics.top_speed(stats, asphalt, false)
	var a_top := KartPhysics.longitudinal_accel(top, 1.0, 0.0, stats, asphalt, false)
	assert_lt(a_top, 1.0)


func test_mud_has_lower_top_speed_than_asphalt() -> void:
	assert_lt(KartPhysics.top_speed(stats, mud, false), KartPhysics.top_speed(stats, asphalt, false))


func test_dirt_reduces_top_speed_slightly() -> void:
	var clean := KartPhysics.top_speed(stats, asphalt, false, 0.0)
	var dirty := KartPhysics.top_speed(stats, asphalt, false, 1.0)
	assert_lt(dirty, clean)
	assert_gt(dirty, clean * 0.9)


func test_boost_raises_top_speed() -> void:
	assert_gt(KartPhysics.top_speed(stats, mud, true), KartPhysics.top_speed(stats, asphalt, false))


func test_brake_slows_and_reverse_works() -> void:
	assert_lt(KartPhysics.longitudinal_accel(20.0, 0.0, 1.0, stats, asphalt, false), -10.0)
	assert_lt(KartPhysics.longitudinal_accel(0.0, 0.0, 1.0, stats, asphalt, false), 0.0)


func test_ice_has_much_less_lateral_grip() -> void:
	var g_asphalt := KartPhysics.lateral_grip_rate(stats, asphalt, false, false)
	var g_ice := KartPhysics.lateral_grip_rate(stats, ice, false, false)
	assert_lt(g_ice, g_asphalt * 0.4)


func test_drift_and_handbrake_reduce_grip() -> void:
	var normal := KartPhysics.lateral_grip_rate(stats, asphalt, false, false)
	assert_lt(KartPhysics.lateral_grip_rate(stats, asphalt, true, false), normal)
	assert_lt(KartPhysics.lateral_grip_rate(stats, asphalt, false, true), normal)


func test_steering_needs_speed() -> void:
	assert_almost_eq(KartPhysics.yaw_rate(1.0, 0.0, stats, asphalt), 0.0, 0.001)
	assert_ne(KartPhysics.yaw_rate(1.0, 15.0, stats, asphalt), 0.0)


func test_steer_right_rotates_clockwise_seen_from_above() -> void:
	assert_lt(KartPhysics.yaw_rate(1.0, 15.0, stats, asphalt), 0.0)
	assert_gt(KartPhysics.yaw_rate(-1.0, 15.0, stats, asphalt), 0.0)


func test_steering_inverts_in_reverse() -> void:
	var fwd := KartPhysics.yaw_rate(1.0, 10.0, stats, asphalt)
	var rev := KartPhysics.yaw_rate(1.0, -10.0, stats, asphalt)
	assert_true(signf(fwd) != signf(rev))


func test_drift_steer_keeps_direction_and_range() -> void:
	for input in [-1.0, 0.0, 1.0]:
		var v := KartPhysics.drift_steer(1.0, input)
		assert_between(v, 0.19, 1.71)
	assert_gt(KartPhysics.drift_steer(1.0, 1.0), KartPhysics.drift_steer(1.0, -1.0))
	assert_lt(KartPhysics.drift_steer(-1.0, -1.0), 0.0)


func test_suspension_supports_weight_with_expected_sag() -> void:
	var m := 150.0
	var k := KartPhysics.stiffness_for_sag(m, 4, 0.12)
	var force := KartPhysics.suspension_force(0.12, 0.0, k, 0.0)
	assert_almost_eq(force * 4.0, m * 9.8, 0.5)


func test_suspension_never_pulls() -> void:
	assert_eq(KartPhysics.suspension_force(0.0, -5.0, 1000.0, 100.0), 0.0)


func test_drift_turn_keeps_speed() -> void:
	var v := Vector2(0.0, 30.0)
	for i in 60:
		v = KartPhysics.turn_velocity(v, KartPhysics.drift_slip_angle(1.0, -1.0), 0.1)
	assert_almost_eq(v.length(), 30.0, 0.01, "a wide drift must not add speed")
	assert_lt(v.x, 0.0, "drifting right: velocity points left of the nose")


func test_off_road_factor_is_neutral_at_half() -> void:
	stats.off_road_resistance = 0.5
	assert_almost_eq(KartPhysics.off_road_factor(stats), 1.0, 0.001)
	stats.off_road_resistance = 0.9
	assert_lt(KartPhysics.off_road_factor(stats), 1.0)
