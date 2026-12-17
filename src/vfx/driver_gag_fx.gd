class_name DriverGagFx
extends Node
## Visual/audio layer for driver gags. Listens to EventBus.driver_gag_requested (local only) and
## plays the animation `gag_<id>` from the kart's model if present, flashes the named prop nodes,
## shows speech bubbles and plays the driver's horn. Never touches physics or the network.

const PROPS := {
	&"oil_drip": ["OilDrip"], &"smoke_ears": ["EarPipe_L", "EarPipe_R"], &"arrow_eyes": ["Eyes_Arrow"],
	&"tail_whirl": ["Sue Tail"], &"mud_bath_pose": ["MudTub"], &"horn_honk": ["Hubert Horn"],
	&"squirrel_rope": ["Rope"], &"nut_throw": ["Mia Squirrel"],
}
const PROP_SECONDS := 1.5

var _drivers: Dictionary = {}       # kart_id -> DriverData


func _ready() -> void:
	EventBus.driver_gag_requested.connect(_on_gag)


func set_driver(kart_id: int, driver: DriverData) -> void:
	_drivers[kart_id] = driver


func _kart(kart_id: int) -> KartBody:
	for k in get_tree().get_nodes_in_group(&"karts"):
		if k is KartBody and k.kart_id == kart_id:
			return k
	return null


func _on_gag(kart_id: int, gag_id: StringName) -> void:
	var kart := _kart(kart_id)
	if kart == null:
		return
	var driver: DriverData = _drivers.get(kart_id)
	for prop_name: String in PROPS.get(gag_id, []):
		var n := kart.find_child(prop_name, true, false)
		if n is Node3D:
			n.visible = true
			get_tree().create_timer(PROP_SECONDS).timeout.connect(func() -> void:
				if is_instance_valid(n):
					n.visible = false)
	var ap := kart.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var anim := "gag_%s" % gag_id
	if ap != null and ap.has_animation(anim):
		ap.play(anim)
	if gag_id == &"speech_overtake":
		_bubble(kart, tr(DriverGags.OPA_LINES[randi() % DriverGags.OPA_LINES.size()]))
	if gag_id == &"horn_honk" and driver != null:
		AudioManager.play_oneshot(horn_clip(driver.horn_set), "SFX", kart.global_position)


## Horn clip `audio/horn_SET_N.ogg` (N = 1..3); null when the asset does not exist yet.
static func horn_clip(horn_set: StringName) -> AudioStream:
	if horn_set == &"":
		return null
	var options: Array[AudioStream] = []
	for v in range(1, 4):
		var path := "%s/audio/horn_%s_%d.ogg" % [AssetLoader.ROOT, horn_set, v]
		if ResourceLoader.exists(path):
			options.append(load(path))
	return options[randi() % options.size()] if not options.is_empty() else null


func _bubble(kart: KartBody, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.008
	label.font_size = 48
	label.outline_size = 12
	label.no_depth_test = true
	label.position = Vector3(0, 2.6, 0)
	kart.add_child(label)
	get_tree().create_timer(2.5).timeout.connect(label.queue_free)
