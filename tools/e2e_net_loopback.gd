extends SceneTree
## Two-process ENet loopback test (host + client on 127.0.0.1): lobby, roster sync, ready, race start,
## snapshots, input packets, disconnect handling. Usage (run both, host first):
##   godot --headless -s tools/e2e_net_loopback.gd -- host 24999
##   godot --headless -s tools/e2e_net_loopback.gd -- client 24999
## Exit code 0 = all checks passed.
var fails := 0
var snaps := 0
var inputs := 0
var projectiles := 0
func chk(ok: bool, what: String) -> void:
	print("[NET] %s %s" % ["OK  " if ok else "FAIL", what])
	if not ok: fails += 1
func wait_until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call(): return true
		await create_timer(0.1).timeout
		t += 0.1
	return cond.call()
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var role: String = a[0]
	var port := int(a[1])
	await create_timer(0.5).timeout
	var ns = root.get_node("NetSession")
	ns.snapshot_received.connect(func(_d): snaps += 1)
	ns.input_received.connect(func(_p, _d): inputs += 1)
	ns.local_name = role
	if role == "host":
		chk(ns.host_enet(port) == OK, "host_enet")
		chk(ns.is_host() and ns.roster.size() == 1, "host roster has itself")
		chk(await wait_until(func(): return ns.roster.size() == 2, 20.0), "client registered in roster")
		ns.set_ready(true)
		chk(await wait_until(func(): return ns.all_ready(), 10.0), "client ready arrives")
		chk(ns.human_count() == 2, "human_count 2")
		ns.start_race(1, "farm")
		chk(await wait_until(func(): return current_scene != null and current_scene.name != "", 15.0), "host in race scene")
		await create_timer(10.0).timeout
		chk(inputs > 20, "host received client input packets (%d)" % inputs)
		var cfg: Dictionary = ns.race_config
		chk((cfg["humans"] as Array).size() == 2, "race config has 2 humans")
		# client leaves -> roster shrinks (race over / lobby)
		await wait_until(func(): return ns.roster.size() == 1, 10.0)
		chk(ns.roster.size() == 1, "roster shrinks after client disconnect")
		ns.close("done")
		chk(not ns.is_online() and ns.roster.is_empty(), "close resets session")
	else:
		var started := [false]
		ns.race_starting.connect(func(_c): started[0] = true)
		chk(ns.join_enet("127.0.0.1", port) == OK, "join_enet")
		chk(await wait_until(func(): return ns.roster.size() == 2, 20.0), "client sees roster of 2")
		chk(ns.roster.has(ns.my_id()) and str(ns.roster[ns.my_id()]["name"]) == "client", "own entry present")
		ns.set_ready(true)
		chk(await wait_until(func(): return started[0], 30.0), "race_starting received")
		var cfg: Dictionary = ns.race_config
		chk(str(cfg.get("track", "")) == "farm" and int(cfg.get("laps", 0)) == 1, "config track/laps")
		await create_timer(9.0).timeout
		chk(snaps > 20, "client received snapshots (%d)" % snaps)
		ns.close("done")
	print("[NET] %s fails=%d" % [role, fails])
	quit(1 if fails > 0 else 0)
