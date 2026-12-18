class_name RaceHud
extends CanvasLayer
## In-race HUD built in code (no scene file needed): position, lap, item slot with roulette,
## minimap, drift level and nitro tank, coins and big centre messages. Icons go through
## AssetLoader so real art replaces the placeholders automatically.

var race: RaceManager
var kart: KartBody
## Design canvas of this HUD. Split screen sets a shorter height so the layout stays anchored
## to the bottom of a smaller viewport (the SubViewport scales it to the real size).
var canvas_size := Vector2(1920, 1080)

var _position_label: Label
var _total_label: Label
var _lap_label: Label
var _time_label: Label
var _coins_label: Label
var _speed_label: Label
var _center_label: Label
var _item_panel: Panel
var _item_icon: TextureRect
var _item_name: Label
var _nitro_bar: ColorRect
var _nitro_back: ColorRect
var _drift_pips: Array[ColorRect] = []
var _drift_label: Label
var _minimap: Minimap
var _message_time := 0.0
var _count_img: TextureRect      # countdown number / GO (Astra v2 art), falls back to the text label
var _lights: Array[TextureRect] = []
var _badge: TextureRect          # perfect start badge
const UI_DIR := "res://assets/ui/"
var _last_item_id: StringName = &"_"
var _last_rolling := false


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = ComicTheme.build()   # comic title/body fonts from /assets/ui/fonts
	add_child(root)

	# Position (top left).
	_position_label = _make_label(root, 120, Vector2(30, 10))
	_total_label = _make_label(root, 44, Vector2(150, 70))
	_coins_label = _make_label(root, 34, Vector2(36, 150))

	# Lap + time (top right).
	_lap_label = _make_label(root, 52, Vector2(canvas_size.x - 340, 14))
	_time_label = _make_label(root, 34, Vector2(canvas_size.x - 300, 80))

	# Item slot (top centre-left).
	_item_panel = Panel.new()
	_item_panel.position = Vector2(canvas_size.x * 0.5 - 80, 20)
	_item_panel.size = Vector2(150, 150)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.1, 0.65)
	sb.border_color = Color.WHITE
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(22)
	var slot_path := AssetLoader.ui_path("item_slot")
	if AssetLoader.has_asset(slot_path):
		var tb := StyleBoxTexture.new()
		tb.texture = load(slot_path)
		_item_panel.add_theme_stylebox_override(&"panel", tb)
	else:
		_item_panel.add_theme_stylebox_override(&"panel", sb)
	root.add_child(_item_panel)
	_item_icon = TextureRect.new()
	_item_icon.position = Vector2(15, 10)
	_item_icon.size = Vector2(120, 110)
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_panel.add_child(_item_icon)
	_item_name = _make_label(_item_panel, 22, Vector2(8, 118))

	# Minimap (bottom left).
	_minimap = Minimap.new()
	_minimap.position = Vector2(30, canvas_size.y - 280)
	_minimap.size = Vector2(240, 170)
	_minimap.race = race
	_minimap.player = kart
	root.add_child(_minimap)
	if race != null and race.path != null:
		_minimap.set_path(race.path)

	# Nitro tank + drift pips (bottom centre).
	_nitro_back = ColorRect.new()
	_nitro_back.color = Color(0, 0, 0, 0.6)
	_nitro_back.position = Vector2(canvas_size.x * 0.5 - 250, canvas_size.y - 100)
	_nitro_back.size = Vector2(500, 34)
	root.add_child(_nitro_back)
	_nitro_bar = ColorRect.new()
	_nitro_bar.color = Color(0.2, 0.6, 1.0)
	_nitro_bar.position = Vector2(4, 4)
	_nitro_bar.size = Vector2(0, 26)
	_nitro_back.add_child(_nitro_bar)
	for i in 3:
		var pip := ColorRect.new()
		pip.position = Vector2(canvas_size.x * 0.5 - 110 + i * 70, canvas_size.y - 150)
		pip.size = Vector2(56, 30)
		root.add_child(pip)
		_drift_pips.append(pip)
	_drift_label = _make_label(root, 26, Vector2(canvas_size.x * 0.5 + 260, canvas_size.y - 102))
	_drift_label.text = tr("HUD_NITRO")

	var bubble_path := AssetLoader.ui_path("speed_bubble")
	if AssetLoader.has_asset(bubble_path):
		var bubble := TextureRect.new()
		bubble.texture = load(bubble_path)
		# expand_mode first: otherwise the 512 px texture forces the minimum size and the bubble overflows the screen.
		bubble.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bubble.stretch_mode = TextureRect.STRETCH_SCALE
		bubble.position = Vector2(canvas_size.x - 330, canvas_size.y - 250)
		bubble.size = Vector2(250, 200)
		bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bubble)
	_speed_label = _make_label(root, 56, Vector2(canvas_size.x - 330, canvas_size.y - 210))
	_speed_label.size = Vector2(250, 80)
	_speed_label.add_theme_font_size_override(&"font_size", 40)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.add_theme_color_override(&"font_color", Color(0.1, 0.08, 0.06))
	_speed_label.add_theme_color_override(&"font_outline_color", Color(1, 1, 1, 0.9))
	_center_label = _make_label(root, 150, Vector2(0, canvas_size.y * 0.31))
	_center_label.size = Vector2(canvas_size.x, 200)
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_build_start_visuals(root, canvas_size)
	EventBus.race_countdown_tick.connect(_on_tick)
	EventBus.race_started.connect(func(): _show_count(&"go", 1.2))
	EventBus.lap_completed.connect(_on_lap)
	EventBus.race_finished.connect(_on_finished)
	EventBus.kart_wrong_way.connect(_on_wrong_way)
	EventBus.item_effect_started.connect(_on_effect)
	EventBus.start_boost_result.connect(_on_start_boost)


func _make_label(parent: Node, font_size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", Color.WHITE)
	l.add_theme_color_override(&"font_outline_color", Color.BLACK)
	l.add_theme_constant_override(&"outline_size", maxi(6, font_size / 6))
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	if race == null or kart == null:
		return
	var r := race.racer_for(kart.kart_id)
	if r == null:
		return
	_position_label.text = str(r.place)
	_total_label.text = "/%d" % race.racers.size()
	_lap_label.text = "%s %d/%d" % [tr("HUD_LAP"), r.progress.current_lap(), race.laps]
	_time_label.text = _format_time(race.race_time)
	_coins_label.text = "%s %d" % [tr("HUD_COINS"), kart.coins]
	_speed_label.text = "%d km/h" % int(absf(kart.forward_speed) * 3.6)
	_update_item(r)
	_update_nitro()
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_center_label.text = ""
			_hide_start_visuals()


func _update_item(r: RaceManager.Racer) -> void:
	var shown: ItemData = r.items.display
	var id: StringName = shown.id if shown != null else &""
	if id == _last_item_id and r.items.rolling == _last_rolling:
		_item_panel.modulate = Color(1, 1, 1, 1.0 if id != &"" else 0.55)
		return
	_last_item_id = id
	_last_rolling = r.items.rolling
	if id == &"":
		_item_icon.texture = null
		_item_name.text = ""
		_item_panel.modulate = Color(1, 1, 1, 0.55)
		return
	_item_icon.texture = AssetLoader.load_texture(AssetLoader.item_icon_path(shown.asset_id),
		Vector2i(128, 128), ItemPool.color_for(id))
	_item_name.text = "" if r.items.rolling else tr(shown.display_key)
	_item_panel.modulate = Color.WHITE


func _update_nitro() -> void:
	var f := kart.nitro.fraction()
	_nitro_bar.size.x = 492.0 * f
	_nitro_bar.color = Accessibility.nitro_color(kart.nitro.burning)
	for i in 3:
		var lit := kart.drift.active and kart.drift.level > i
		_drift_pips[i].color = DriftSystem.spark_color(i + 1) if lit else Color(0, 0, 0, 0.45)


func _tex(file: String) -> Texture2D:
	var path := UI_DIR + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _build_start_visuals(root: Control, canvas_size: Vector2) -> void:
	_count_img = _make_rect(root, Vector2(canvas_size.x * 0.5 - 180.0, canvas_size.y * 0.31 - 10.0), Vector2(360, 240))
	_badge = _make_rect(root, Vector2(canvas_size.x * 0.5 - 150.0, canvas_size.y * 0.31 + 200.0), Vector2(300, 150))
	for i in 3:
		_lights.append(_make_rect(root, Vector2(canvas_size.x * 0.5 - 156.0 + i * 108.0, canvas_size.y * 0.31 - 130.0), Vector2(96, 96)))


func _make_rect(root: Control, pos: Vector2, rect_size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.position = pos
	t.size = rect_size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.visible = false
	root.add_child(t)
	return t


func _hide_start_visuals() -> void:
	_count_img.visible = false
	_badge.visible = false
	for l in _lights:
		l.visible = false


## Countdown number 3/2/1 or GO as v2 art plus the start lights (red, red, yellow, then green).
func _show_count(what: StringName, seconds: float) -> void:
	var tex := _tex("ui_countdown_%s_v2.png" % what)
	_count_img.texture = tex
	_count_img.visible = tex != null
	_center_label.text = "" if tex != null else (tr("HUD_GO") if what == &"go" else String(what))
	_message_time = seconds
	var states := {&"3": ["red", "off", "off"], &"2": ["red", "red", "off"], &"1": ["red", "red", "yellow"],
		&"go": ["green", "green", "green"]}.get(what, ["off", "off", "off"]) as Array
	for i in _lights.size():
		var lt := _tex("ui_start_light_%s.png" % states[i])
		_lights[i].texture = lt
		_lights[i].visible = lt != null


func _on_tick(n: int) -> void:
	_show_count(StringName(str(n)), 1.0)


func _on_lap(id: int, lap: int, _t: float) -> void:
	if kart != null and id == kart.kart_id and lap < race.laps:
		_show_message("%s %d" % [tr("HUD_LAP"), lap + 1], 1.6)


func _on_finished(id: int, place: int) -> void:
	if kart != null and id == kart.kart_id:
		_show_message("%s %d" % [tr("HUD_FINISHED"), place], 6.0)


## Banner for item effects: Chaos Dice outcomes for everybody, personal effects only for this kart.
func _on_effect(id: int, effect: StringName) -> void:
	var key := ""
	match effect:
		&"chaos_mini": key = "HUD_CHAOS_MINI"
		&"chaos_giant": key = "HUD_CHAOS_GIANT"
		&"chaos_storm": key = "HUD_CHAOS_STORM"
		&"chaos_comets": key = "HUD_CHAOS_COMETS"
		&"chaos_jackpot": key = "HUD_CHAOS_JACKPOT"
		_:
			if kart != null and id == kart.kart_id:
				match effect:
					&"shrunk": key = "HUD_SHRUNK"
					&"inverted": key = "HUD_INVERTED"
					&"giant_wheels": key = "HUD_GIANT"
					&"tow_rope": key = "HUD_TOW"
					&"air_horn": key = "HUD_AIR_HORN"
					&"disco_ball": key = "HUD_DISCO"
	if key != "":
		_show_message(tr(key), 2.0)


func _on_wrong_way(id: int, active: bool) -> void:
	if kart != null and id == kart.kart_id:
		if active:
			_show_message(tr("HUD_WRONG_WAY"), 30.0)
		else:
			_center_label.text = ""


func _on_start_boost(id: int, kind: StringName) -> void:
	if kart != null and id == kart.kart_id:
		match kind:
			&"perfect":
				_show_message(tr("HUD_ROCKET_START"), 1.6)
				_badge.texture = _tex("ui_badge_perfect_start.png")
				_badge.visible = _badge.texture != null


func _show_message(text: String, seconds: float) -> void:
	_center_label.text = text
	_message_time = seconds


static func _format_time(t: float) -> String:
	var m := int(t) / 60
	return "%d:%05.2f" % [m, t - m * 60.0]
