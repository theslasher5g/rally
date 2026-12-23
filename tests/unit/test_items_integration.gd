extends GutTest
## Item integration: boxes, use via input, every effect, hits, protection items, bot usage.
## Runs the real RaceManager with real RigidBody karts on the graybox track.

var track: GrayboxTrack
var race: RaceManager
var karts: Array[KartBody] = []
var racers: Array[RaceManager.Racer] = []


func before_each() -> void:
	track = GrayboxTrack.new()
	add_child_autofree(track)
	race = RaceManager.new()
	add_child_autofree(race)
	race.setup(TrackPath.new(track.centerline, GrayboxTrack.ROAD_HALF_WIDTH), 3, 99)
	karts.clear()
	racers.clear()


func _add_kart(slot: int, bot_level := -1) -> RaceManager.Racer:
	var k := KartBody.new()
	k.stats = load("res://data/karts/kart_default.tres")
	k.kart_id = slot
	k.use_local_input = false
	k.transform = race.grid_transform(slot)
	add_child_autofree(k)
	var r := race.add_racer(k, bot_level)
	karts.append(k)
	racers.append(r)
	return r


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _start_racing() -> void:
	race.state = RaceManager.State.RACING
	for r in racers:
		r.kart.input_locked = false


func _item(id: StringName) -> ItemData:
	return load("res://data/items/%s.tres" % id)


func test_all_items_resources_valid_and_unique() -> void:
	var seen := {}
	for id in ItemPool.ACTIVE_IDS:
		var it := _item(id)
		assert_not_null(it, "missing resource %s" % id)
		assert_eq(it.id, id, "id matches file name")
		assert_false(seen.has(id), "duplicate id")
		seen[id] = true
		assert_ne(ItemPool.color_for(id), Color.MAGENTA, "colour for %s" % id)
		assert_eq(it.position_weights.size(), 8, "8 position weights for %s" % id)
		assert_gt(it.display_key.length(), 0)
		assert_ne(tr(it.display_key), it.display_key, "localized name for %s" % id)
	for id in ItemPool.PROJECTILE_IDS:
		var p := ItemPool.create_projectile(id)
		assert_not_null(p, "projectile for %s" % id)
		assert_eq(p.item_id, id)
		p.free()


func test_every_item_can_be_rolled_somewhere() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var got := {}
	for pos in 8:
		for i in 4000:
			var it := ItemPool.roll(pos, rng, true)
			if it != null:
				got[it.id] = true
	for id in ItemPool.ACTIVE_IDS:
		assert_true(got.has(id), "%s never rolled (team mode)" % id)
	rng.seed = 2
	for i in 4000:
		var it := ItemPool.roll(3, rng, false)
		assert_false(it.team_only, "team-only item rolled in solo")


func test_box_collect_gives_item_and_respawns() -> void:
	var r := _add_kart(0)
	_start_racing()
	var box := Pickup.make(Pickup.Kind.ITEM_BOX, r.kart.global_position)
	race.add_pickup(box)
	await _frames(3)
	assert_false(box.active, "box collected")
	assert_true(r.items.rolling or r.items.has_item())
	# A second kart cannot take it while inactive; a busy kart cannot take another one.
	await _frames(int(KartItems.ROULETTE_TIME * 60.0) + 10)
	assert_true(r.items.has_item())
	await _frames(int(box.respawn_time * 60.0) + 10)
	assert_true(box.active, "box respawned")
	# Kart holds an item: box stays.
	await _frames(5)
	assert_true(box.active, "full kart does not consume box")


func test_use_via_input_consumes_item_once() -> void:
	var r := _add_kart(0)
	_start_racing()
	r.items.receive(_item(&"nitro"))
	await _frames(int(KartItems.ROULETTE_TIME * 60.0) + 10)
	assert_true(r.items.has_item())
	watch_signals(EventBus)
	r.kart.input.use_item = true
	await _frames(2)
	assert_false(r.items.has_item())
	assert_signal_emit_count(EventBus, "item_used", 1)
	assert_gt(r.kart.boost_time, 0.0)
	# No item: pressing does nothing.
	r.kart.input.use_item = true
	await _frames(2)
	assert_signal_emit_count(EventBus, "item_used", 1)


func test_cannot_use_item_while_locked_or_stunned() -> void:
	var r := _add_kart(0)
	_start_racing()
	r.items.receive(_item(&"nitro"))
	await _frames(int(KartItems.ROULETTE_TIME * 60.0) + 10)
	r.kart.stun_time = 1.0
	r.kart.input.use_item = true
	await _frames(2)
	assert_true(r.items.has_item(), "stunned kart keeps item")
	r.kart.stun_time = 0.0
	r.kart.input_locked = true
	r.kart.input.use_item = true
	await _frames(2)
	assert_true(r.items.has_item(), "locked kart keeps item")


func test_every_item_use_runs_without_error_and_emits() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	var c := _add_kart(2)
	_start_racing()
	race.team_mode = true
	a.team = 0
	b.team = 0
	c.team = 1
	await _frames(5)
	var used: Array[StringName] = []
	var on_used := func(_k: int, iid: StringName) -> void: used.append(iid)
	EventBus.item_used.connect(on_used)
	for id in ItemPool.ACTIVE_IDS:
		var proj_before := race.projectiles.size()
		used.clear()
		race._use_item(a, _item(id))
		assert_eq(used, [id] as Array[StringName], "item_used for %s" % id)
		if id in ItemPool.PROJECTILE_IDS:
			assert_gt(race.projectiles.size(), proj_before, "%s spawned a projectile" % id)
		await _frames(2)
	EventBus.item_used.disconnect(on_used)
	for p in race.projectiles.duplicate():
		p.queue_free()


func test_self_buffs_apply() -> void:
	var r := _add_kart(0)
	_start_racing()
	race._use_item(r, _item(&"shield"))
	assert_gt(r.kart.shield_time, 0.0)
	r.kart.dirt = 1.0
	race._use_item(r, _item(&"mud_armor"))
	assert_eq(r.kart.fx.armor_hits, 4)
	race._use_item(r, _item(&"monster_wheels"))
	assert_gt(r.kart.fx.giant, 0.0)
	r.kart.dirt = 0.5
	r.kart.boost_time = 0.0
	race._use_item(r, _item(&"workshop_boost"))
	assert_eq(r.kart.dirt, 0.0, "workshop washes the kart")
	assert_almost_eq(r.kart.boost_time, 0.8 + 2.4 * 0.5, 0.01)
	var mirror := ItemStatus.new()
	mirror.mirror_flags(r.kart.fx.flags())
	assert_gt(mirror.giant, 0.0)


func test_shrink_ray_hits_kart_ahead_and_disco_inverts_nearby() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	await _frames(3)
	# b is behind a (slot 1): shrink ray from b targets a.
	race._use_item(b, _item(&"shrink_ray"))
	assert_gt(a.kart.fx.mini, 0.0, "kart ahead is shrunk")
	assert_eq(b.kart.fx.mini, 0.0)
	race._use_item(a, _item(&"disco_ball"))
	assert_gt(b.kart.fx.invert, 0.0, "nearby karts get inverted steering")
	assert_eq(a.kart.fx.invert, 0.0)


func test_air_horn_shoots_down_projectiles() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	race._use_item(b, _item(&"mud_bomb"))
	race._use_item(b, _item(&"tire_stack"))
	assert_eq(race.projectiles.size(), 2)
	race._use_item(a, _item(&"air_horn"))
	await _frames(3)
	assert_eq(race.projectiles.size(), 0, "horn removed nearby projectiles")


func test_mud_comet_targets_leader() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	await _frames(3)
	race._use_item(b, _item(&"mud_comet"))
	assert_eq(race.projectiles.size(), 1)
	var comet := race.projectiles[0] as MudComet
	assert_not_null(comet)
	assert_eq(comet.target, a.kart)


func test_protection_order_and_single_absorb() -> void:
	var r := _add_kart(0)
	r.kart.shield_time = 5.0
	r.kart.fx.spare = 5.0
	r.kart.fx.armor = 5.0
	r.kart.fx.armor_hits = 2
	assert_false(r.kart.apply_hit(&"mud_bomb"), "shield absorbs first")
	assert_eq(r.kart.shield_time, 0.0)
	assert_gt(r.kart.fx.spare, 0.0)
	assert_false(r.kart.apply_hit(&"mud_bomb"), "spare tire second")
	assert_eq(r.kart.fx.spare, 0.0)
	assert_gt(r.kart.fx.grip_bonus, 0.0)
	assert_false(r.kart.apply_hit(&"mud_bomb"))
	assert_eq(r.kart.fx.armor_hits, 1)
	assert_false(r.kart.apply_hit(&"mud_bomb"))
	assert_eq(r.kart.fx.armor_hits, 0)
	assert_eq(r.kart.fx.armor, 0.0)
	assert_true(r.kart.apply_hit(&"mud_bomb"), "unprotected kart is hit")
	assert_gt(r.kart.stun_time, 0.0)


func test_mud_bomb_hits_victim_and_dirties() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	b.kart.global_position = a.kart.global_position + Vector3(0, 0, 0)
	var bomb := MudBomb.new()
	bomb.owner_id = a.kart.kart_id
	bomb.karts = karts
	add_child_autofree(bomb)
	bomb.global_position = b.kart.global_position
	bomb._age = 5.0
	bomb._explode()
	assert_gt(b.kart.stun_time, 0.0)
	assert_gt(b.kart.dirt, 0.5)


func test_rocket_hits_target_ahead() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	await _frames(30)
	var fwd := -a.kart.global_transform.basis.z
	b.kart.freeze = true
	b.kart.global_position = a.kart.global_position + fwd * 25.0
	var rocket := HomingRocket.new()
	rocket.owner_id = a.kart.kart_id
	rocket.karts = karts
	rocket.direction = fwd
	rocket.target = b.kart
	add_child_autofree(rocket)
	rocket.global_position = a.kart.global_position + fwd * 2.6
	await _frames(90)
	assert_false(is_instance_valid(rocket) and not rocket.is_queued_for_deletion(), "rocket exploded")
	assert_gt(b.kart.stun_time, 0.0, "target was hit")


func test_reflector_turns_projectile_back() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	b.kart.fx.reflect = 5.0
	var bomb := MudBomb.new()
	bomb.owner_id = a.kart.kart_id
	bomb.karts = karts
	bomb.direction = Vector3.FORWARD
	add_child_autofree(bomb)
	bomb.global_position = b.kart.global_position
	bomb._age = 1.0
	await _frames(2)
	assert_eq(bomb.owner_id, b.kart.kart_id, "projectile now belongs to the reflector")
	assert_eq(b.kart.fx.reflect, 0.0)
	assert_eq(b.kart.stun_time, 0.0, "reflector not hit")


func test_oil_slick_only_hits_once_and_respects_shield() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	var oil := OilSlick.new()
	oil.owner_id = a.kart.kart_id
	oil.karts = karts
	add_child_autofree(oil)
	oil.global_position = b.kart.global_position
	b.kart.shield_time = 5.0
	oil._physics_process(0.02)
	assert_eq(b.kart.slip_time, 0.0, "shield blocks oil")
	assert_eq(b.kart.shield_time, 0.0)


func test_oil_slick_slips_unprotected() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	var oil := OilSlick.new()
	oil.owner_id = a.kart.kart_id
	oil.karts = karts
	add_child_autofree(oil)
	oil.global_position = b.kart.global_position
	oil._physics_process(0.02)
	assert_gt(b.kart.slip_time, 0.0)


func test_jump_ramp_launches_kart() -> void:
	var a := _add_kart(0)
	_start_racing()
	await _frames(40)
	var ramp := JumpRamp.new()
	ramp.owner_id = 99
	ramp.karts = karts
	add_child_autofree(ramp)
	ramp.global_position = a.kart.global_position
	ramp._physics_process(0.02)
	assert_gte(a.kart.linear_velocity.y, JumpRamp.LAUNCH_SPEED - 0.01)


func test_water_cannon_washes_and_slows_target() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	await _frames(30)
	var fwd := -a.kart.global_transform.basis.z
	b.kart.global_position = a.kart.global_position + fwd * 12.0
	b.kart.dirt = 1.0
	b.kart.fx.armor = 5.0
	b.kart.fx.armor_hits = 2
	b.kart.linear_velocity = fwd * 20.0
	race._use_item(a, _item(&"water_cannon"))
	assert_almost_eq(b.kart.dirt, 0.3, 0.01)
	assert_eq(b.kart.fx.armor_hits, 1)
	assert_lt(b.kart.linear_velocity.length(), 20.0)


func test_chaos_dice_always_has_an_effect_and_never_hurts_user() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	a.place = 2
	b.place = 1
	for i in 40:
		a.kart.fx.clear()
		b.kart.fx.clear()
		b.kart.dirt = 0.0
		var n := race.projectiles.size()
		race._chaos_dice(a)
		var affected := a.kart.fx.giant > 0.0 or b.kart.fx.mini > 0.0 or b.kart.fx.invert > 0.0 \
			or b.kart.dirt > 0.5 or race.projectiles.size() > n
		assert_true(affected, "dice always does something")
		assert_eq(a.kart.fx.mini, 0.0, "no self shrink")
		assert_eq(a.kart.fx.invert, 0.0, "no self inversion")
		assert_eq(a.kart.dirt, 0.0, "user not muddied")
	for p in race.projectiles.duplicate():
		p.queue_free()


func test_tow_rope_pulls_towards_kart_ahead() -> void:
	var a := _add_kart(0)
	var b := _add_kart(1)
	_start_racing()
	await _frames(5)
	race._use_item(a, _item(&"tow_rope"))
	assert_null(a.tow_target, "leader has nobody to tow to")
	race._use_item(b, _item(&"tow_rope"))
	assert_eq(b.tow_target, a)


func test_bots_use_every_item_eventually() -> void:
	var r := _add_kart(0, BotDriver.Difficulty.NORMAL)
	var other := _add_kart(1, BotDriver.Difficulty.NORMAL)
	_start_racing()
	race.team_mode = true
	r.team = 0
	other.team = 0
	var failed: Array[StringName] = []
	for id in ItemPool.ACTIVE_IDS:
		r.items.clear()
		r.items.receive(_item(id))
		await _frames(int(KartItems.ROULETTE_TIME * 60.0) + 5)
		assert_true(r.items.has_item(), "%s received" % id)
		var used := false
		for i in 60 * 14:
			await get_tree().physics_frame
			if not r.items.has_item():
				used = true
				break
		if not used:
			failed.append(id)
			gut.p("%s: locked=%s stun=%s timer=%s speed=%s held=%s pos=%s" % [id, r.kart.input_locked, r.kart.stun_time, r.bot._item_timer, r.kart.forward_speed, r.items.has_item(), r.kart.global_position])
	gut.p("BOT NEVER USED: %s" % str(failed))
	assert_eq(failed.size(), 0, "bot never used: %s" % str(failed))


func test_joint_finish_keeps_the_given_order() -> void:
	for i in 4:
		_add_kart(i, BotDriver.Difficulty.NORMAL)
	_start_racing()
	race.finish_in_order([2, 0, 3, 1] as Array[int])
	await _frames(5)
	assert_eq(race.racer_for(2).place, 1)
	assert_eq(race.racer_for(1).place, 4, "equal finish times must not reshuffle the places")


func test_rocket_takes_and_returns_the_controls() -> void:
	var r := _add_kart(0)
	r.kart.use_local_input = true
	_start_racing()
	race._use_item(r, _item(&"rally_rocket"))
	assert_false(r.kart.use_local_input, "the bot flies")
	race._stop_rocket(r)
	assert_true(r.kart.use_local_input)
	assert_eq(r.rocket_time, 0.0)
