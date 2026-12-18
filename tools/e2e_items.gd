extends SceneTree
## Ingame item scenario: starts a race, hands the player every item in turn, uses it through the
## real `use_item` input action and saves a screenshot a moment later (PNG dir: arg 1).
## godot --path . -s tools/e2e_items.gd -- <out_dir> [track] [id1,id2,...]  (default: all items)
func L(s: String) -> void:
	print("[ITEMS] ", s)
func frames(n: int) -> void:
	for i in n:
		await process_frame
func shot(dir: String, n: String) -> void:
	var im := root.get_texture().get_image()
	if im != null:
		im.save_png("%s/%s.png" % [dir, n])
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if args.size() > 0 else "/tmp/shots"
	var track_id: String = args[1] if args.size() > 1 else "farm"
	DirAccess.make_dir_recursive_absolute(dir)
	await create_timer(0.3).timeout
	var gs = root.get_node("GameSession")
	gs.start_single(1, load("res://data/tracks/%s.tres" % track_id), false)
	gs.laps = 3
	change_scene_to_file("res://scenes/race_test.tscn")
	await frames(5)
	var rs = current_scene
	var fly: Node = rs.get_node_or_null("IntroCamera")
	if fly != null:
		var ev := InputEventAction.new(); ev.action = "ui_accept"; ev.pressed = true
		Input.parse_input_event(ev)
	var guard := 0
	while rs.race.state != 2 and guard < 1500:
		await process_frame; guard += 1
	L("racing after %d frames" % guard)
	var kart = rs.player
	var racer = rs.race.racer_for(kart.kart_id)
	Input.action_press("accelerate")
	await frames(240)
	var bad := 0
	var only: PackedStringArray = PackedStringArray(args[2].split(",")) if args.size() > 2 else PackedStringArray()
	var mine: Array = []
	var eb = root.get_node("EventBus")
	eb.item_used.connect(func(kid, iid): if kid == kart.kart_id: mine.append(iid))
	for id in load("res://src/items/item_pool.gd").ACTIVE_IDS:
		if not only.is_empty() and not String(id) in only:
			continue
		var item = load("res://data/items/%s.tres" % id)
		racer.items.clear()
		racer.items.held = item
		racer.items.display = item
		kart.stun_time = 0.0
		mine.clear()
		var proj0: int = rs.race.projectiles.size()
		var ue := InputEventAction.new(); ue.action = "use_item"; ue.pressed = true
		Input.parse_input_event(ue)
		Input.action_press("use_item")
		await frames(4)
		Input.action_release("use_item")
		var ok: bool = racer.items.held == null and mine == [id]
		if not ok:
			bad += 1
		L("%s used=%s projectiles %d->%d boost=%.1f shield=%.1f giant=%.1f armor=%d" % [id, ok, proj0, rs.race.projectiles.size(), kart.boost_time, kart.shield_time, kart.fx.giant, kart.fx.armor_hits])
		await frames(25)
		shot(dir, "item_%s" % id)
		await frames(60)
		if kart.global_position.y < -5.0 or kart.stun_time > 0.0:
			await frames(90)
	L("DONE bad=%d" % bad)
	quit(0)
