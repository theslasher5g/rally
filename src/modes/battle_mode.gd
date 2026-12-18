class_name BattleMode
extends Node
## Battle rules on top of RaceManager (items, respawns, bots): balloon battle (3 balloons per
## kart, last one standing / most balloons wins) and capture the flag (two teams, first to 3
## captures or most captures at the time limit). Karts keep their normal items; `kart_hit`
## events from mud bombs, rockets and oil slicks drive the rules.

signal match_ended(order: Array[int])

const HIT_COOLDOWN := 1.6          # seconds of balloon protection after losing one
const FLAG_PICKUP_RADIUS := 3.5
const FLAG_CAPTURE_RADIUS := 6.0
const FLAG_RETURN_SECONDS := 10.0
const TEAM_COLORS := [Color(0.95, 0.25, 0.2), Color(0.2, 0.5, 0.95)]

var race: RaceManager
var kind: GameMode.Kind = GameMode.Kind.BATTLE_BALLOON
var time_left := 0.0
var balloons: Dictionary = {}           # kart_id -> balloons left
var elimination_order: Array[int] = []  # first out first
var team_score := [0, 0]
var ended := false
## Online client: rules run on the host, state arrives through `net_apply`.
var net_client := false

var _protect: Dictionary = {}           # kart_id -> seconds of protection left
var _balloon_nodes: Dictionary = {}     # kart_id -> Node3D
var _flags: Array[Flag] = []
var _label: Label


## One flag per team. `carrier` = kart id or -1; `home` is the base position.
class Flag extends RefCounted:
	var node: Node3D
	var home := Vector3.ZERO
	var carrier := -1
	var dropped_time := 0.0


static func team_of(kart_id: int) -> int:
	return kart_id % 2


## Where a bot should drive to: nearest living enemy (balloon battle) or the flag objective (CTF).
func bot_goal(kart: KartBody) -> Variant:
	var id := kart.kart_id
	var pos := kart.global_position
	if kind == GameMode.Kind.BATTLE_CTF:
		var team := team_of(id)
		var enemy: Flag = _flags[1 - team]
		var own: Flag = _flags[team]
		if enemy.carrier == id:
			return own.home
		if own.carrier >= 0:
			var thief := race.racer_for(own.carrier)
			if thief != null:
				return thief.kart.global_position   # hunt the flag thief
		if own.node.global_position.distance_to(own.home) > 0.5 and own.carrier < 0:
			return own.node.global_position         # return the dropped own flag
		return enemy.node.global_position
	var best: Variant = null
	var best_d := INF
	for r in race.racers:
		if r.eliminated or r.kart.kart_id == id:
			continue
		var d := pos.distance_to(r.kart.global_position)
		if d < best_d:
			best_d = d
			best = r.kart.global_position
	return best


func _ready() -> void:
	race.bot_goal = bot_goal
	time_left = GameMode.BATTLE_TIME_CTF if kind == GameMode.Kind.BATTLE_CTF else GameMode.BATTLE_TIME_BALLOON
	EventBus.kart_hit.connect(_on_kart_hit)
	_build_hud()
	if kind == GameMode.Kind.BATTLE_BALLOON:
		for r in race.racers:
			balloons[r.kart.kart_id] = GameMode.BATTLE_BALLOONS
			_attach_balloons(r.kart)
	else:
		for team in 2:
			_make_flag(team)


func _physics_process(delta: float) -> void:
	if net_client:
		return
	if ended or race == null or race.state != RaceManager.State.RACING:
		return
	time_left -= delta
	for id: int in _protect.keys():
		_protect[id] = float(_protect[id]) - delta
	if kind == GameMode.Kind.BATTLE_BALLOON:
		_check_balloon_end()
	else:
		_step_flags(delta)
		for team in 2:
			if team_score[team] >= GameMode.CTF_CAPTURES_TO_WIN:
				_end_ctf()
				return
	if time_left <= 0.0 and not ended:
		_end_ctf() if kind == GameMode.Kind.BATTLE_CTF else _end_balloon()
	_update_hud()


# --- balloon battle ------------------------------------------------------------------------

func _on_kart_hit(kart_id: int, _source: StringName) -> void:
	if net_client:
		return
	if ended or race == null or race.state != RaceManager.State.RACING:
		return
	if kind == GameMode.Kind.BATTLE_CTF:
		_drop_flag_of(kart_id)
		return
	if not balloons.has(kart_id) or int(balloons[kart_id]) <= 0:
		return
	if float(_protect.get(kart_id, 0.0)) > 0.0:
		return
	balloons[kart_id] = int(balloons[kart_id]) - 1
	_protect[kart_id] = HIT_COOLDOWN
	var kart := race.racer_for(kart_id).kart
	EventBus.comic_popup_requested.emit(&"pow", kart.global_position + Vector3.UP * 2.0)
	_refresh_balloons(kart)
	if int(balloons[kart_id]) <= 0:
		_eliminate(kart_id)


func _eliminate(kart_id: int) -> void:
	elimination_order.append(kart_id)
	var r := race.racer_for(kart_id)
	r.eliminated = true
	r.kart.input_locked = true
	r.kart.input.clear()
	r.kart.freeze = true
	r.kart.visible = false
	r.kart.global_position = Vector3(0, -200, 0)


func _alive() -> Array[int]:
	var out: Array[int] = []
	for id: int in balloons:
		if int(balloons[id]) > 0:
			out.append(id)
	return out


func _check_balloon_end() -> void:
	if _alive().size() <= 1:
		_end_balloon()


func _end_balloon() -> void:
	# Best first: more balloons, then the later eliminated.
	var ids: Array[int] = []
	for id: int in balloons:
		ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var ba := int(balloons[a])
		var bb := int(balloons[b])
		if ba != bb:
			return ba > bb
		return elimination_order.find(a) > elimination_order.find(b))
	_finish(ids)


func _attach_balloons(kart: KartBody) -> void:
	var holder := Node3D.new()
	holder.name = "Balloons"
	kart.add_child(holder)
	var color := Color.from_hsv(fmod(float(kart.kart_id) * 0.137, 1.0), 0.8, 1.0)
	for i in GameMode.BATTLE_BALLOONS:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.28
		s.height = 0.56
		mi.mesh = s
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		mi.material_override = m
		var a := TAU * float(i) / float(GameMode.BATTLE_BALLOONS)
		mi.position = Vector3(cos(a) * 0.5, 1.7, sin(a) * 0.5)
		holder.add_child(mi)
	_balloon_nodes[kart.kart_id] = holder


func _refresh_balloons(kart: KartBody) -> void:
	var holder: Node3D = _balloon_nodes.get(kart.kart_id)
	if holder == null:
		return
	var left := int(balloons[kart.kart_id])
	for i in holder.get_child_count():
		holder.get_child(i).visible = i < left


# --- capture the flag ----------------------------------------------------------------------

func _make_flag(team: int) -> void:
	var f := Flag.new()
	f.home = BattleArena.base_position(team)
	var n := Node3D.new()
	n.name = "Flag%d" % team
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.12
	cm.height = 4.0
	pole.mesh = cm
	pole.position.y = 2.0
	n.add_child(pole)
	var cloth := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 1.2, 1.8)
	cloth.mesh = bm
	cloth.position = Vector3(0, 3.3, 0.9)
	var m := StandardMaterial3D.new()
	m.albedo_color = TEAM_COLORS[team]
	cloth.material_override = m
	n.add_child(cloth)
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = FLAG_CAPTURE_RADIUS
	cyl.bottom_radius = FLAG_CAPTURE_RADIUS
	cyl.height = 0.05
	base.mesh = cyl
	base.position = f.home + Vector3.UP * 0.03
	base.top_level = true
	base.material_override = m
	n.add_child(base)
	add_child(n)
	n.global_position = f.home
	f.node = n
	_flags.append(f)


func _step_flags(delta: float) -> void:
	for team in 2:
		var f: Flag = _flags[team]
		if f.carrier >= 0:
			var carrier := race.racer_for(f.carrier)
			f.node.global_position = carrier.kart.global_position + Vector3.UP * 0.8
			# Capture: carrier of the enemy flag reaches own base while the own flag is home.
			var own: Flag = _flags[team_of(f.carrier)]
			if own.carrier < 0 and own.node.global_position.distance_to(own.home) < 0.5 \
					and carrier.kart.global_position.distance_to(own.home) < FLAG_CAPTURE_RADIUS:
				team_score[team_of(f.carrier)] += 1
				EventBus.comic_popup_requested.emit(&"boom", own.home + Vector3.UP * 3.0)
				_return_flag(f)
			continue
		var at_home := f.node.global_position.distance_to(f.home) < 0.5
		if not at_home:
			f.dropped_time += delta
			if f.dropped_time >= FLAG_RETURN_SECONDS:
				_return_flag(f)
				continue
		for r in race.racers:
			if r.eliminated or r.kart.global_position.distance_to(f.node.global_position) > FLAG_PICKUP_RADIUS:
				continue
			if team_of(r.kart.kart_id) != team:
				f.carrier = r.kart.kart_id         # steal the enemy flag
				break
			elif not at_home:
				_return_flag(f)                    # own team touches its dropped flag: back home
				break


func _return_flag(f: Flag) -> void:
	f.carrier = -1
	f.dropped_time = 0.0
	f.node.global_position = f.home


func _drop_flag_of(kart_id: int) -> void:
	for f: Flag in _flags:
		if f.carrier == kart_id:
			f.carrier = -1
			f.dropped_time = 0.0
			f.node.global_position = race.racer_for(kart_id).kart.global_position


func _end_ctf() -> void:
	var win_team := 0 if team_score[0] >= team_score[1] else 1
	if team_score[0] == team_score[1]:
		win_team = -1     # draw: keep grid order
	var winners: Array[int] = []
	var losers: Array[int] = []
	for r in race.racers:
		if win_team < 0 or team_of(r.kart.kart_id) == win_team:
			winners.append(r.kart.kart_id)
		else:
			losers.append(r.kart.kart_id)
	winners.sort()
	losers.sort()
	_finish(winners + losers)


# --- online ---------------------------------------------------------------------------------

## Host: battle state for the clients (about 10 Hz, absolute values so a lost packet does not matter).
func net_encode() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_float(time_left)
	b.put_u8(1 if ended else 0)
	b.put_u8(team_score[0])
	b.put_u8(team_score[1])
	b.put_u8(balloons.size())
	for id: int in balloons:
		b.put_u8(id)
		b.put_u8(int(balloons[id]))
	b.put_u8(_flags.size())
	for f: Flag in _flags:
		b.put_8(f.carrier)
		var p := f.node.global_position
		b.put_float(p.x)
		b.put_float(p.y)
		b.put_float(p.z)
	return b.data_array


## Client: applies a host packet (balloons, eliminations, flags, score, clock).
func net_apply(bytes: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	time_left = b.get_float()
	ended = b.get_u8() == 1
	team_score = [b.get_u8(), b.get_u8()]
	for i in b.get_u8():
		var id := b.get_u8()
		var left := b.get_u8()
		if not balloons.has(id) or left >= int(balloons[id]):
			continue
		balloons[id] = left
		var r := race.racer_for(id)
		if r == null:
			continue
		EventBus.comic_popup_requested.emit(&"pow", r.kart.global_position + Vector3.UP * 2.0)
		_refresh_balloons(r.kart)
		if left <= 0:
			_eliminate(id)
	for i in b.get_u8():
		var carrier := b.get_8()
		var pos := Vector3(b.get_float(), b.get_float(), b.get_float())
		if i < _flags.size():
			var f: Flag = _flags[i]
			f.carrier = carrier
			f.node.global_position = pos
	_update_hud()


# --- common ---------------------------------------------------------------------------------

func _finish(order: Array[int]) -> void:
	if ended:
		return
	ended = true
	race.finish_in_order(order)
	match_ended.emit(order)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_label.position.y = 14
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.add_theme_font_size_override("font_size", 34)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(_label)


func _update_hud() -> void:
	var t := int(ceil(maxf(time_left, 0.0)))
	var head := "%d:%02d" % [t / 60, t % 60]
	if kind == GameMode.Kind.BATTLE_CTF:
		_label.text = "%s   %d : %d" % [head, team_score[0], team_score[1]]
	else:
		_label.text = "%s   %s %d" % [head, tr("BATTLE_ALIVE"), _alive().size()]


## First kart still in the match (camera target for an eliminated human).
func spectate_target() -> KartBody:
	for r in race.racers:
		if not r.eliminated:
			return r.kart
	return null
