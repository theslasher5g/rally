class_name DriverAnimator
extends Node
## Plays the clips of `char_<id>_anim.glb` on the driver sitting in the kart: sit_idle, steer_left/right,
## drift_left/right, boost, plus one-shots (hit, cheer, lose) and win_pose after finishing.
## Does nothing when the model has no such clips (old driver models only have "idle").

const LOOPS: Array[StringName] = [&"sit_idle", &"drift_left", &"drift_right", &"boost", &"win_pose"]
const STEER_THRESHOLD := 0.25
const BLEND := 0.15

var kart: KartBody
var player: AnimationPlayer

var _oneshot := &""
var _oneshot_time := 0.0
var _current := &""


## Returns null when the model has no AnimationPlayer with the sit_idle clip.
static func attach(driver: Node, owner_kart: KartBody) -> DriverAnimator:
	var ap := driver.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or not ap.has_animation("sit_idle"):
		return null
	for clip in LOOPS:
		var a := ap.get_animation(clip) if ap.has_animation(clip) else null
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR
	var da := DriverAnimator.new()
	da.name = "DriverAnimator"
	da.kart = owner_kart
	da.player = ap
	driver.add_child(da)
	return da


func _ready() -> void:
	EventBus.kart_hit.connect(func(id, _src): _event(id, &"hit", 0.8))
	EventBus.race_finished.connect(_on_finished)
	EventBus.kart_trick_performed.connect(func(id): _event(id, &"cheer", 1.5))
	EventBus.position_changed.connect(_on_position)
	_play(&"sit_idle")


func _event(kart_id: int, clip: StringName, length: float) -> void:
	if kart == null or kart.kart_id != kart_id or _current == &"win_pose" or _current == &"lose":
		return
	if player.has_animation(clip):
		_oneshot = clip
		_oneshot_time = length


var _last_place := 0


func _on_position(kart_id: int, place: int) -> void:
	if kart != null and kart.kart_id == kart_id:
		if _last_place > 0 and place < _last_place:
			_event(kart_id, &"cheer", 1.5)
		_last_place = place


func _on_finished(kart_id: int, place: int) -> void:
	if kart == null or kart.kart_id != kart_id:
		return
	_oneshot = &""
	_play(&"win_pose" if place <= 3 else &"lose")
	_oneshot_time = 0.0


func _process(delta: float) -> void:
	if kart == null or not is_instance_valid(kart) or _current == &"win_pose" or _current == &"lose":
		return
	if _oneshot_time > 0.0:
		_oneshot_time -= delta
		_play(_oneshot)
		return
	var wanted := &"sit_idle"
	if kart.drift.active:
		wanted = &"drift_right" if kart.drift.direction > 0.0 else &"drift_left"
	elif kart.is_boosting():
		wanted = &"boost"
	elif kart.input.steer < -STEER_THRESHOLD:
		wanted = &"steer_left"
	elif kart.input.steer > STEER_THRESHOLD:
		wanted = &"steer_right"
	_play(wanted)


func _play(clip: StringName) -> void:
	if clip == _current or not player.has_animation(clip):
		return
	_current = clip
	player.play(clip, BLEND)
