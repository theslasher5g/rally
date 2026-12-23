extends Node
## Persistent, versioned user settings (graphics, audio, gameplay, key bindings).
## Stored as ConfigFile at user://settings.cfg.

const SETTINGS_VERSION := 1
const SETTINGS_PATH := "user://settings.cfg"

const GRAPHICS_PRESETS := {
	"low": {"msaa": 0, "shadows": false, "render_scale": 0.75, "effects": 0},
	"medium": {"msaa": 1, "shadows": true, "render_scale": 1.0, "effects": 1},
	"high": {"msaa": 2, "shadows": true, "render_scale": 1.0, "effects": 2},
	"ultra": {"msaa": 3, "shadows": true, "render_scale": 1.0, "effects": 3},
}

## Bus name -> setting key
const BUS_KEYS := {
	"Master": "volume_master",
	"Music": "volume_music",
	"SFX": "volume_sfx",
	"Engine": "volume_engine",
	"UI": "volume_ui",
	"Voice": "volume_voice",
}

## Remappable actions (defined in project.godot).
const REMAPPABLE_ACTIONS: Array[StringName] = [
	&"accelerate", &"brake", &"steer_left", &"steer_right", &"drift",
	&"handbrake", &"use_item", &"trick", &"look_back", &"nitro", &"reset_kart", &"pause",
]

var data: Dictionary = {}


func _ready() -> void:
	# Physics interpolation is opt-in per node: KartBody switches it on for itself and its children, so
	# karts move smoothly at any frame rate while everything animated in _process stays untouched.
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	load_settings()
	apply_all()


static func defaults() -> Dictionary:
	return {
		"version": SETTINGS_VERSION,
		"graphics": {
			"preset": "high",
			"fullscreen": false,
			"resolution": Vector2i(1920, 1080),
			"vsync": true,
			"fov": 75.0,
			"msaa": 2,
			"shadows": true,
			"render_scale": 1.0,
			"effects": 2,      # 0 low .. 3 ultra, see GraphicsFx.apply_quality
			"astra_toon": false,
		},
		"audio": {
			"volume_master": 1.0, "volume_music": 0.8, "volume_sfx": 1.0,
			"volume_engine": 0.8, "volume_ui": 1.0, "volume_voice": 1.0,
		},
		"gameplay": {
			"camera_shake": 1.0,
			"rubberbanding": true,
			"bot_level": 1,          # BotDriver.Difficulty of offline races
			"vibration": true,
			"speedlines": true,
			"radial_blur": true,
			"colorblind_mode": "off",
			"subtitles": true,
			"subtitle_size": "medium",
			"language": "en",
		},
		"bindings": {},
	}


func load_settings() -> void:
	data = defaults()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		# First start: follow the system language.
		if OS.get_locale_language() == "de":
			data["gameplay"]["language"] = "de"
		return
	var file_version: int = cfg.get_value("meta", "version", 0)
	for section: String in data.keys():
		if section == "version" or not cfg.has_section(section):
			continue
		for key: String in cfg.get_section_keys(section):
			data[section][key] = cfg.get_value(section, key)
	# Files from before the "effects" key: take the level of the saved preset.
	var preset := String(data["graphics"]["preset"])
	if not cfg.has_section_key("graphics", "effects") and GRAPHICS_PRESETS.has(preset):
		data["graphics"]["effects"] = GRAPHICS_PRESETS[preset]["effects"]
	data["version"] = SETTINGS_VERSION
	if file_version < SETTINGS_VERSION:
		_migrate(file_version)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SETTINGS_VERSION)
	for section: String in data.keys():
		if section == "version":
			continue
		for key: String in data[section].keys():
			cfg.set_value(section, key, data[section][key])
	cfg.save(SETTINGS_PATH)


func get_value(section: String, key: String) -> Variant:
	return data.get(section, {}).get(key)


func set_value(section: String, key: String, value: Variant, apply := true) -> void:
	data[section][key] = value
	if apply:
		_apply_key(section, key)
	EventBus.settings_changed.emit(StringName(section), StringName(key))


func apply_preset(preset: String) -> void:
	if not GRAPHICS_PRESETS.has(preset):
		return
	data["graphics"]["preset"] = preset
	for key: String in GRAPHICS_PRESETS[preset]:
		data["graphics"][key] = GRAPHICS_PRESETS[preset][key]
	apply_all()
	for key: String in GRAPHICS_PRESETS[preset]:
		EventBus.settings_changed.emit(&"graphics", StringName(key))
	EventBus.settings_changed.emit(&"graphics", &"preset")


func apply_all() -> void:
	for section: String in data.keys():
		if section == "version":
			continue
		for key: String in data[section].keys():
			_apply_key(section, key)


## Rebind an action to a new event (replaces keyboard or joypad events of the same device class).
## If another remappable action already uses that input, the two actions swap inputs.
func rebind_action(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		return
	var packed := _serialize_events([event] as Array[InputEvent])
	if packed.is_empty():
		return
	# Clean copy: no pressed state, no modifiers, valid for every device.
	event = _deserialize_event(packed[0])
	var other := action_using(event, action)
	if other != &"":
		var mine := _first_event(action, not event is InputEventKey)
		if mine != null:
			_replace_event(other, mine)
		else:
			_drop_event(other, event)
	_replace_event(action, event)


## Remappable action (other than `except`) that already reacts to `event`; "" = free.
func action_using(event: InputEvent, except: StringName = &"") -> StringName:
	var wanted := str(_serialize_events([event] as Array[InputEvent]))
	for action in REMAPPABLE_ACTIONS:
		if action == except or not InputMap.has_action(action):
			continue
		for ev in InputMap.action_get_events(action):
			if str(_serialize_events([ev] as Array[InputEvent])) == wanted:
				return action
	return &""


static func _first_event(action: StringName, joy: bool) -> InputEvent:
	for ev in InputMap.action_get_events(action):
		if (not ev is InputEventKey) == joy:
			return ev
	return null


func _drop_event(action: StringName, event: InputEvent) -> void:
	var gone := str(_serialize_events([event] as Array[InputEvent]))
	for ev in InputMap.action_get_events(action):
		if str(_serialize_events([ev] as Array[InputEvent])) == gone:
			InputMap.action_erase_event(action, ev)
	data["bindings"][String(action)] = _serialize_events(InputMap.action_get_events(action))
	EventBus.settings_changed.emit(&"bindings", action)


func _replace_event(action: StringName, event: InputEvent) -> void:
	var is_joy := event is InputEventJoypadButton or event is InputEventJoypadMotion
	for existing in InputMap.action_get_events(action):
		var existing_is_joy := existing is InputEventJoypadButton or existing is InputEventJoypadMotion
		if existing_is_joy == is_joy:
			InputMap.action_erase_event(action, existing)
	InputMap.action_add_event(action, event)
	data["bindings"][String(action)] = _serialize_events(InputMap.action_get_events(action))
	EventBus.settings_changed.emit(&"bindings", action)


func reset_bindings() -> void:
	InputMap.load_from_project_settings()
	data["bindings"] = {}
	EventBus.settings_changed.emit(&"bindings", &"")


func _apply_key(section: String, key: String) -> void:
	var value: Variant = data[section][key]
	match section:
		"graphics":
			_apply_graphics(key, value)
		"audio":
			_apply_audio(key, value)
		"bindings":
			_apply_binding(key, value)


func _apply_graphics(key: String, value: Variant) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match key:
		"fullscreen":
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
			if not value:
				_apply_graphics("resolution", data["graphics"]["resolution"])
		"resolution":
			if not data["graphics"]["fullscreen"]:
				var screen := DisplayServer.window_get_current_screen()
				var area := DisplayServer.screen_get_usable_rect(screen)
				# Never larger than the desktop, always centred (the title bar stays reachable).
				var wanted: Vector2i = (value as Vector2i).min(area.size)
				DisplayServer.window_set_size(wanted)
				DisplayServer.window_set_position(area.position + (area.size - wanted) / 2)
		"vsync":
			DisplayServer.window_set_vsync_mode(
				DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		"msaa":
			get_viewport().msaa_3d = value as Viewport.MSAA
		"render_scale":
			get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if value < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
			get_viewport().scaling_3d_scale = value


func _apply_audio(key: String, value: Variant) -> void:
	for bus_name: String in BUS_KEYS:
		if BUS_KEYS[bus_name] == key:
			var idx := AudioServer.get_bus_index(bus_name)
			if idx >= 0:
				var v := clampf(value, 0.0, 1.0)
				AudioServer.set_bus_mute(idx, v <= 0.001)
				# Squared curve: half on the slider also sounds about half as loud.
				AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v * v, 0.0001)))


func _apply_binding(action: String, serialized: Variant) -> void:
	if not InputMap.has_action(action) or not (serialized is Array):
		return
	InputMap.action_erase_events(action)
	for ev_data: Variant in serialized:
		var ev: InputEvent = _deserialize_event(ev_data)
		if ev:
			InputMap.action_add_event(action, ev)


func _serialize_events(events: Array[InputEvent]) -> Array:
	var out: Array = []
	for ev in events:
		if ev is InputEventKey:
			out.append({"t": "key", "code": ev.physical_keycode})
		elif ev is InputEventJoypadButton:
			out.append({"t": "joy_button", "index": ev.button_index})
		elif ev is InputEventJoypadMotion:
			out.append({"t": "joy_axis", "axis": ev.axis, "value": signf(ev.axis_value)})
	return out


func _deserialize_event(d: Variant) -> InputEvent:
	if not (d is Dictionary):
		return null
	match d.get("t"):
		"key":
			var k := InputEventKey.new()
			k.device = -1
			k.physical_keycode = d["code"]
			return k
		"joy_button":
			var b := InputEventJoypadButton.new()
			b.device = -1
			b.button_index = d["index"]
			return b
		"joy_axis":
			var a := InputEventJoypadMotion.new()
			a.device = -1
			a.axis = d["axis"]
			a.axis_value = d["value"]
			return a
	return null


## Copies the 3D quality settings to another viewport (split screen views).
func apply_to_viewport(vp: Viewport) -> void:
	vp.msaa_3d = int(data["graphics"]["msaa"]) as Viewport.MSAA
	var render_scale := float(data["graphics"]["render_scale"])
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = render_scale


func _migrate(_from_version: int) -> void:
	# Add per-version migration steps here when SETTINGS_VERSION increases.
	save_settings()
