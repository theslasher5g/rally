class_name RaceHud
extends CanvasLayer
## In-race HUD in the course-map style, built in code: item slot and coins (top left), lap and
## times (top right), minimap (bottom left), place and speed (bottom right), banners in the middle.
## Everything is anchored to the viewport edges, so any aspect ratio and split screen work.
## The top centre stays free for twist hints and the battle score.

var race: RaceManager
var kart: KartBody
## Design canvas of this HUD (split screen passes the size of its viewport).
var canvas_size := Vector2(1920, 1080)

const UI_DIR := "res://assets/ui/"
const BATTLE_LAPS := 999          # battles run on the clock, laps mean nothing there
const PLACE_COLORS := {1: Color("ffcf54"), 2: Color("dbe7f0"), 3: Color("f0a366")}
const LAP_ROWS := 3
const EDGE := 34.0

var _root: Control
var _position_label: Label
var _total_label: Label
var _lap_label: Label
var _time_label: Label
var _splits_label: Label
var _lap_panel: Control
var _coins_label: Label
var _coin_box: Control
var _item_panel: Panel
var _item_box: StyleBoxFlat
var _item_icon: TextureRect
var _item_name: Label
var _item_key: Label
var _minimap: Minimap
var _banner: PanelContainer
var _banner_label: Label
var _banner_sub: Label
var _banner_time := 0.0
var _wrong_way: PanelContainer
var _count_label: Label
var _count_img: TextureRect      # countdown number / GO (Astra v2 art), falls back to the text label
var _count_time := 0.0
var _lights: Array[TextureRect] = []
var _badge: TextureRect          # perfect start badge
var _last_item_id: StringName = &"_"
var _last_rolling := false
var _last_place := 0
var _last_coins := -1
var _clock := 0.0


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = ComicTheme.build()
	_root.visible = false      # appears with the countdown, not during the track flyover
	add_child(_root)
	_build_item_slot()
	_build_coins()
	_build_lap_panel()
	_build_place_and_speed()
	_minimap = Minimap.new()
	_place(_minimap, Vector2(0, 1), Rect2(EDGE, -EDGE - Minimap.MAP_SIZE.y, Minimap.MAP_SIZE.x, Minimap.MAP_SIZE.y))
	_minimap.race = race
	_minimap.player = kart
	_root.add_child(_minimap)
	if race != null and race.path != null:
		_minimap.set_path(race.path)
	_build_banners()
	_build_start_visuals()

	EventBus.race_countdown_tick.connect(_on_tick)
	EventBus.race_started.connect(func() -> void: _show_count(&"go", 1.1))
	EventBus.lap_completed.connect(_on_lap)
	EventBus.race_finished.connect(_on_finished)
	EventBus.kart_wrong_way.connect(_on_wrong_way)
	EventBus.item_effect_started.connect(_on_effect)
	EventBus.start_boost_result.connect(_on_start_boost)


## Anchors `c` to a point of the parent (0..1) with a rectangle relative to that point.
static func _place(c: Control, anchor: Vector2, rect: Rect2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = rect.position.x
	c.offset_top = rect.position.y
	c.offset_right = rect.end.x
	c.offset_bottom = rect.end.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _make_label(parent: Node, font_size: int, anchor: Vector2, rect: Rect2, title := false,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	if title:
		l.theme_type_variation = &"TitleLabel"
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_constant_override(&"outline_size", maxi(6, font_size / 7))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(l, anchor, rect)
	l.pivot_offset = rect.size * 0.5
	parent.add_child(l)
	return l


func _make_panel(anchor: Vector2, rect: Rect2, border := ComicTheme.TEAL) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override(&"panel", ComicTheme.hud_box(border))
	_place(p, anchor, rect)
	p.pivot_offset = rect.size * 0.5
	_root.add_child(p)
	return p


# --- Layout ---

func _build_item_slot() -> void:
	_item_panel = _make_panel(Vector2.ZERO, Rect2(EDGE, EDGE, 168, 168))
	_item_box = ComicTheme.hud_box(ComicTheme.TEAL, 4, 26)
	_item_panel.add_theme_stylebox_override(&"panel", _item_box)
	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(_item_icon, Vector2.ZERO, Rect2(18, 18, 132, 132))
	_item_icon.pivot_offset = Vector2(66, 66)
	_item_panel.add_child(_item_icon)
	_item_name = _make_label(_root, 26, Vector2.ZERO, Rect2(EDGE + 182, EDGE + 8, 420, 40), true)
	_item_name.add_theme_color_override(&"font_color", ComicTheme.YELLOW)
	_item_key = _make_label(_root, 24, Vector2.ZERO, Rect2(EDGE + 182, EDGE + 48, 420, 34))


func _build_coins() -> void:
	_coin_box = _make_panel(Vector2.ZERO, Rect2(EDGE, EDGE + 180, 168, 54), ComicTheme.YELLOW)
	var path := AssetLoader.ui_path("coin")
	if AssetLoader.has_asset(path):
		var icon := TextureRect.new()
		icon.texture = load(path)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_place(icon, Vector2.ZERO, Rect2(14, 6, 42, 42))
		_coin_box.add_child(icon)
	_coins_label = _make_label(_coin_box, 34, Vector2.ZERO, Rect2(66, 2, 90, 50), true)


func _build_lap_panel() -> void:
	_lap_panel = _make_panel(Vector2(1, 0), Rect2(-EDGE - 300, EDGE, 300, 118))
	_lap_label = _make_label(_lap_panel, 46, Vector2.ZERO, Rect2(20, 8, 260, 56), true, HORIZONTAL_ALIGNMENT_RIGHT)
	_lap_label.add_theme_color_override(&"font_color", ComicTheme.YELLOW)
	_time_label = _make_label(_lap_panel, 34, Vector2.ZERO, Rect2(20, 62, 260, 46), false, HORIZONTAL_ALIGNMENT_RIGHT)
	_splits_label = _make_label(_root, 23, Vector2(1, 0), Rect2(-EDGE - 300, EDGE + 124, 280, 30 * LAP_ROWS), false,
			HORIZONTAL_ALIGNMENT_RIGHT)
	_splits_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_splits_label.add_theme_color_override(&"font_color", ComicTheme.ICE)
	_lap_panel.visible = race == null or race.laps < BATTLE_LAPS


func _build_place_and_speed() -> void:
	var speed := Speedometer.new()
	speed.kart = kart
	_place(speed, Vector2.ONE, Rect2(-EDGE - 210, -EDGE - 210, 210, 210))
	_root.add_child(speed)
	_position_label = _make_label(_root, 170, Vector2.ONE, Rect2(-EDGE - 400, -EDGE - 190, 130, 190), true,
			HORIZONTAL_ALIGNMENT_RIGHT)
	_position_label.pivot_offset = Vector2(100, 120)
	_total_label = _make_label(_root, 46, Vector2.ONE, Rect2(-EDGE - 266, -EDGE - 66, 60, 56), true)


## Slanted comic banner that grows around its centre point.
func _make_banner(fill: Color, y: float, font_size: int) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := ComicTheme.make_box(fill, ComicTheme.INK, 5, 16, 6)
	sb.skew = Vector2(0.12, 0.0)
	sb.content_margin_left = 54
	sb.content_margin_right = 54
	p.add_theme_stylebox_override(&"panel", sb)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = y
	p.anchor_bottom = y
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.resized.connect(func() -> void: p.pivot_offset = p.size * 0.5)
	p.visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	p.add_child(col)
	var l := Label.new()
	l.theme_type_variation = &"TitleLabel"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", ComicTheme.INK)
	l.add_theme_constant_override(&"outline_size", 0)
	col.add_child(l)
	_root.add_child(p)
	return p


func _build_banners() -> void:
	_banner = _make_banner(ComicTheme.TEAL, 0.27, 76)
	_banner_label = _banner.get_child(0).get_child(0)
	_banner_sub = Label.new()
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_font_size_override(&"font_size", 32)
	_banner_sub.add_theme_color_override(&"font_color", ComicTheme.INK)
	_banner.get_child(0).add_child(_banner_sub)
	_wrong_way = _make_banner(ComicTheme.RED, 0.44, 70)
	(_wrong_way.get_child(0).get_child(0) as Label).text = tr("HUD_WRONG_WAY")


func _build_start_visuals() -> void:
	_count_label = _make_label(_root, 190, Vector2(0.5, 0.38), Rect2(-400, -130, 800, 260), true, HORIZONTAL_ALIGNMENT_CENTER)
	_count_img = _make_rect(Vector2(0.5, 0.38), Rect2(-190, -130, 380, 260))
	_badge = _make_rect(Vector2(0.5, 0.38), Rect2(-110, 130, 220, 180))
	for i in 3:
		_lights.append(_make_rect(Vector2(0.5, 0.38), Rect2(-156.0 + i * 108.0, -240, 96, 96)))


func _make_rect(anchor: Vector2, rect: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(t, anchor, rect)
	t.pivot_offset = rect.size * 0.5
	t.visible = false
	_root.add_child(t)
	return t


# --- Updates ---

func _process(delta: float) -> void:
	if race == null or kart == null:
		return
	_root.visible = race.state != RaceManager.State.WAITING
	var r := race.racer_for(kart.kart_id)
	if r == null:
		return
	_clock += delta
	_update_place(r)
	_update_lap(r)
	_update_coins()
	_update_item(r)
	if _count_time > 0.0:
		_count_time -= delta
		if _count_time <= 0.0:
			_hide_start_visuals()
	if _banner_time > 0.0:
		_banner_time -= delta
		if _banner_time <= 0.0:
			_banner.visible = false
	if _wrong_way.visible:
		_wrong_way.scale = Vector2.ONE * (1.0 + 0.05 * sin(_clock * 9.0))


func _update_place(r: RaceManager.Racer) -> void:
	_total_label.text = "/%d" % race.racers.size()
	if r.place == _last_place:
		return
	var better := r.place < _last_place
	var first := _last_place == 0
	_last_place = r.place
	_position_label.text = str(r.place)
	var tint: Color = PLACE_COLORS.get(r.place, ComicTheme.PAPER)
	if first or race.state != RaceManager.State.RACING:
		_position_label.add_theme_color_override(&"font_color", tint)
		return
	# Flash mint / pink for a gained or lost place, then settle in the place colour.
	_position_label.add_theme_color_override(&"font_color", ComicTheme.TEAL if better else ComicTheme.RED)
	_pop(_position_label, 1.45 if better else 0.7)
	create_tween().tween_property(_position_label, "theme_override_colors/font_color", tint, 0.55)


func _update_lap(r: RaceManager.Racer) -> void:
	if race.path != null and race.path.open:
		# Point-to-point run: how much of the route is done.
		var done := 1.0 if r.progress.finished else r.progress.progress() / maxf(float(r.progress.segment_count), 1.0)
		_lap_label.text = "%s %d%%" % [tr("HUD_ROUTE"), roundi(clampf(done, 0.0, 1.0) * 100.0)]
	else:
		_lap_label.text = "%s %d/%d" % [tr("HUD_LAP"), r.progress.current_lap(), race.laps]
	_time_label.text = _format_time(r.finish_time if r.finish_time >= 0.0 else race.race_time)


func _update_coins() -> void:
	if kart.coins == _last_coins:
		return
	if _last_coins >= 0 and kart.coins > _last_coins:
		_pop(_coin_box, 1.16)
	_last_coins = kart.coins
	_coins_label.text = str(kart.coins)


func _update_item(r: RaceManager.Racer) -> void:
	var shown: ItemData = r.items.display
	var id: StringName = shown.id if shown != null else &""
	var held := id != &"" and not r.items.rolling
	if held:
		# A held item breathes so it is not forgotten.
		_item_icon.scale = Vector2.ONE * (1.0 + 0.035 * sin(_clock * 5.0))
	if id == _last_item_id and r.items.rolling == _last_rolling:
		return
	var landed := held and _last_rolling
	_last_item_id = id
	_last_rolling = r.items.rolling
	_item_panel.modulate.a = 1.0 if id != &"" else 0.6
	_item_box.border_color = ComicTheme.YELLOW if held else Color(ComicTheme.TEAL, 0.75)
	_item_icon.texture = null if id == &"" else AssetLoader.load_texture(
			AssetLoader.item_icon_path(shown.asset_id), Vector2i(128, 128), ItemPool.color_for(id))
	_item_name.text = tr(shown.display_key).to_upper() if held else ""
	_item_key.text = "[%s]" % InputGlyphs.text(&"use_item", _uses_pad()) if held else ""
	if landed:
		_pop(_item_panel, 1.25)


func _uses_pad() -> bool:
	return kart.local_input.device >= 0 if kart.local_input != null else InputGlyphs.using_pad()


## Jump to `from` and spring back to normal size.
func _pop(c: Control, from: float) -> void:
	c.scale = Vector2.ONE * from
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Countdown ---

static func _tex(file: String) -> Texture2D:
	var path := UI_DIR + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _hide_start_visuals() -> void:
	_count_img.visible = false
	_count_label.text = ""
	_badge.visible = false
	for l in _lights:
		l.visible = false


## Countdown number 3/2/1 or GO as v2 art plus the start lights (red, red, yellow, then green).
func _show_count(what: StringName, seconds: float) -> void:
	var tex := _tex("ui_countdown_%s_v2.png" % what)
	_count_img.texture = tex
	_count_img.visible = tex != null
	_count_label.text = "" if tex != null else (tr("HUD_GO") if what == &"go" else String(what))
	_count_time = seconds
	_pop(_count_img if tex != null else _count_label, 1.6)
	var states := {&"3": ["red", "off", "off"], &"2": ["red", "red", "off"], &"1": ["red", "red", "yellow"],
		&"go": ["green", "green", "green"]}.get(what, ["off", "off", "off"]) as Array
	for i in _lights.size():
		var lt := _tex("ui_start_light_%s.png" % states[i])
		_lights[i].texture = lt
		_lights[i].visible = lt != null


func _on_tick(n: int) -> void:
	_show_count(StringName(str(n)), 1.0)


# --- Banners ---

func _is_mine(id: int) -> bool:
	return kart != null and id == kart.kart_id


func _on_lap(id: int, lap: int, lap_time: float) -> void:
	if not _is_mine(id) or race.path.open or race.laps >= BATTLE_LAPS:
		return
	var r := race.racer_for(id)
	var best := r != null and lap > 1 and lap_time <= r.progress.best_lap + 0.001
	var rows: PackedStringArray = []
	if r != null:
		var from := maxi(0, r.lap_times.size() - LAP_ROWS)
		for i in range(from, r.lap_times.size()):
			rows.append("%d.  %s" % [i + 1, _format_time(r.lap_times[i])])
	_splits_label.text = "\n".join(rows)
	_pop(_lap_panel, 1.12)
	if lap >= race.laps:
		return
	var sub := "%s%s" % [_format_time(lap_time), "   " + tr("HUD_BEST_LAP") if best else ""]
	if lap == race.laps - 1:
		_show_message(tr("HUD_FINAL_LAP"), 2.4, ComicTheme.YELLOW, sub)
	else:
		_show_message("%s %d" % [tr("HUD_LAP"), lap + 1], 1.8, ComicTheme.TEAL, sub)


func _on_finished(id: int, place: int) -> void:
	if not _is_mine(id):
		return
	_wrong_way.visible = false
	_show_message("%s %d" % [tr("HUD_FINISHED"), place], 6.0,
			ComicTheme.YELLOW if place <= 3 else ComicTheme.TEAL)


## Banner only for Chaos Dice outcomes (everything else is shown by the kart effects themselves).
func _on_effect(id: int, effect: StringName) -> void:
	if not _is_mine(id):
		return
	var key := ""
	match effect:
		&"chaos_mini": key = "HUD_CHAOS_MINI"
		&"chaos_giant": key = "HUD_CHAOS_GIANT"
		&"chaos_storm": key = "HUD_CHAOS_STORM"
		&"chaos_comets": key = "HUD_CHAOS_COMETS"
		&"chaos_jackpot": key = "HUD_CHAOS_JACKPOT"
		&"rally_rocket": key = "HUD_RALLY_ROCKET"
	if key != "":
		_show_message(tr(key), 1.4)


func _on_wrong_way(id: int, active: bool) -> void:
	if _is_mine(id):
		_wrong_way.visible = active


func _on_start_boost(id: int, kind: StringName) -> void:
	if not _is_mine(id):
		return
	if kind == &"perfect":
		_badge.texture = _tex("ui_badge_perfect_start.png")
		_badge.visible = _badge.texture != null
		_count_time = maxf(_count_time, 1.4)
		_pop(_badge, 1.7)
		if not _badge.visible:
			_show_message(tr("HUD_ROCKET_START"), 1.4)
	elif kind == &"stall":
		_show_message(tr("HUD_WHEELSPIN"), 1.4, ComicTheme.RED)


func _show_message(text: String, seconds: float, fill := ComicTheme.TEAL, sub := "") -> void:
	_banner_label.text = text
	_banner_sub.text = sub
	_banner_sub.visible = sub != ""
	(_banner.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color = fill
	_banner.visible = true
	_banner.rotation_degrees = -2.0
	_banner_time = seconds
	_pop(_banner, 0.55)


static func _format_time(t: float) -> String:
	var m := int(t) / 60
	return "%d:%05.2f" % [m, t - m * 60.0]
