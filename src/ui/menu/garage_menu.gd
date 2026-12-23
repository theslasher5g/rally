extends MenuScreen
## Kart builder: tires and spoiler change the stats, paint/sticker/horn/pose are cosmetics.
## Locked parts are bought with coins or given at a level (see UnlockCatalog / Progression).

const SLOT_KEYS := {
	"tires": "GARAGE_TIRES", "spoiler": "GARAGE_SPOILER", "paint": "GARAGE_PAINT",
	"sticker": "GARAGE_STICKER", "horn": "GARAGE_HORN", "pose": "GARAGE_POSE",
}
const SLOT_ORDER: Array[String] = ["tires", "spoiler", "paint", "sticker", "horn", "pose"]

var _parts: Dictionary = {}          # slot -> Array[PartData] (stickers get a leading null = none)
var _index: Dictionary = {}          # slot -> int
var _spinners: Dictionary = {}       # slot -> OptionSpinner
var _bars: VBoxContainer
var _status: Label
var _action: Button
var _header: Label
var _focus_slot := "tires"
var _preview: PreviewStage
var _view_driver := false


func _ready() -> void:
	back_scene = SELECT_MENU
	title_key = "GARAGE_TITLE"
	bg_name = "garage"
	for slot in SLOT_ORDER:
		var list: Array = []
		for p: PartData in _load_parts("res://data/parts"):
			if p.slot == slot:
				list.append(p)
		list.sort_custom(func(a: PartData, b: PartData) -> bool:
			if a.unlock_cost != b.unlock_cost:
				return a.unlock_cost < b.unlock_cost
			return String(a.id) < String(b.id))
		if slot == "sticker":
			list.push_front(null)
		_parts[slot] = list
		var equipped := SaveManager.equipped(slot)
		_index[slot] = maxi(_find(list, equipped), 0)
	super()


static func _load_parts(dir_path: String) -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(dir_path):
		var f := file.trim_suffix(".remap")
		if f.ends_with(".tres"):
			var res := load("%s/%s" % [dir_path, f])
			if res is PartData:
				out.append(res)
	return out


static func _find(list: Array, id: String) -> int:
	for i in list.size():
		var p: PartData = list[i]
		if (p == null and id == "") or (p != null and String(p.id) == id):
			return i
	return -1


func _build(root: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	root.add_child(row)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 690
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	_preview = PreviewStage.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_preview)
	_bars = VBoxContainer.new()
	_bars.add_theme_constant_override("separation", 2)
	right.add_child(_bars)
	var view_btn := make_button("GARAGE_VIEW_DRIVER", func() -> void:
		_view_driver = not _view_driver
		_refresh(), 400)
	view_btn.name = "ViewButton"
	view_btn.custom_minimum_size.y = 64
	view_btn.add_theme_font_size_override("font_size", 32)
	right.add_child(view_btn)

	_header = Label.new()
	_header.theme_type_variation = &"HintLabel"
	_header.add_theme_color_override("font_color", ComicTheme.YELLOW)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_header)
	for slot in SLOT_ORDER:
		var slot_row := HBoxContainer.new()
		slot_row.add_theme_constant_override("separation", 12)
		col.add_child(slot_row)
		slot_row.add_child(_slot_icon(slot))
		var slot_label := make_label(SLOT_KEYS[slot])
		slot_label.custom_minimum_size.x = 150
		slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_row.add_child(slot_label)
		var sp := OptionSpinner.new().setup(_labels(slot), _index[slot])
		sp.custom_minimum_size = Vector2(300, 64)
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.add_theme_font_size_override("font_size", 32)
		sp.changed.connect(func(i: int) -> void:
			_index[slot] = i
			_focus_slot = slot
			_refresh())
		sp.focus_entered.connect(func() -> void:
			_focus_slot = slot
			_refresh())
		_spinners[slot] = sp
		slot_row.add_child(sp)
	_status = make_label("")
	_status.text = ""
	_status.theme_type_variation = &"HintLabel"
	_status.add_theme_color_override("font_color", ComicTheme.YELLOW)
	col.add_child(_status)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	_action = make_button("GARAGE_EQUIP", _on_action, 330)
	col.add_child(_action)
	_refresh()


## Kit slot icon (ui_slot_<slot>.png, only for slots that have one) or an empty spacer of the same size.
func _slot_icon(slot: String) -> Control:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(60, 60)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var path := AssetLoader.ui_path("slot_" + slot)
	if AssetLoader.has_asset(path):
		icon.texture = load(path)
	return icon


func _first_focus() -> Control:
	return _spinners["tires"]


func _part(slot: String) -> PartData:
	var list: Array = _parts[slot]
	if list.is_empty():
		return null
	return list[_index[slot]]


func _entry(p: PartData) -> Dictionary:
	return UnlockCatalog.make_entry(PartData.category_for_slot(p.slot), String(p.id),
			p.display_key, p.unlock_cost, p.unlock_level)


func _owned(p: PartData) -> bool:
	return p == null or SaveManager.is_unlocked(PartData.category_for_slot(p.slot), String(p.id))


func _labels(slot: String) -> Array[String]:
	var out: Array[String] = []
	for p: PartData in _parts[slot]:
		if p == null:
			out.append(tr("GARAGE_NONE"))
		elif _owned(p):
			out.append(tr(p.display_key))
		else:
			out.append("%s  [%s]" % [tr(p.display_key), tr("SELECT_LOCKED")])
	return out


## Stat bars of the kart currently selected in the menu, with the previewed tires and spoiler.
func _preview_stats() -> KartStats:
	var body := KartBuild.load_kart(str(SaveManager.data["selected"]["kart"]))
	return KartBuild.build(body, _part("tires"), _part("spoiler"))


## Stats of the kart with the parts that are currently equipped (baseline for the up/down arrows).
func _equipped_stats() -> KartStats:
	var body := KartBuild.load_kart(str(SaveManager.data["selected"]["kart"]))
	var parts := {}
	for slot in ["tires", "spoiler"]:
		var list: Array = _parts[slot]
		var i := _find(list, SaveManager.equipped(slot))
		parts[slot] = list[i] if i >= 0 else null
	return KartBuild.build(body, parts["tires"], parts["spoiler"])


func _refresh() -> void:
	_header.text = "%s %d   %s: %d" % [tr("SELECT_LEVEL"), int(SaveManager.data["level"]),
			tr("SELECT_COINS"), int(SaveManager.data["coins"])]
	for slot in SLOT_ORDER:
		var sp: OptionSpinner = _spinners[slot]
		sp.choices = _labels(slot)
		sp.index = _index[slot]
	StatBars.fill(_bars, _ratios(_preview_stats()), _ratios(_equipped_stats()), 240)
	_update_action()
	_update_preview()


## Rotating 3D preview of the kart with all currently selected (not yet bought) parts, or the driver.
func _update_preview() -> void:
	if _preview == null or not is_inside_tree():
		return
	var view_btn := find_child("ViewButton", true, false) as Button
	if view_btn:
		view_btn.text = (tr("GARAGE_VIEW_KART") if _view_driver else tr("GARAGE_VIEW_DRIVER")).to_upper()
	if _view_driver:
		var did := str(SaveManager.data["selected"]["driver"])
		var dpath := "res://data/drivers/%s.tres" % did
		var drv := load(dpath) as DriverData if ResourceLoader.exists(dpath) else null
		_preview.show_driver(drv.char_id if drv != null else "default")
		return
	var eq := {}
	for slot in SLOT_ORDER:
		var p := _part(slot)
		eq[slot] = "" if p == null else String(p.id)
	_preview.show_kart_custom(KartBuild.load_kart(str(SaveManager.data["selected"]["kart"])).model_id, eq)


static func _ratios(k: KartStats) -> Dictionary:
	return {
		"STAT_SPEED": clampf(k.top_speed / 80.0, 0.0, 1.0),
		"STAT_ACCEL": clampf(k.accel_value() / 60.0, 0.0, 1.0),
		"STAT_HANDLING": clampf(k.handling / 3.0, 0.0, 1.0),
		"STAT_GRIP": clampf(k.grip / 2.0, 0.0, 1.0),
		"STAT_DRIFT": clampf(k.drift_boost / 2.0, 0.0, 1.0),
	}


func _update_action() -> void:
	var p := _part(_focus_slot)
	_action.disabled = false
	_status.text = tr("GARAGE_HINT")
	if _owned(p):
		var eq_id := "" if p == null else String(p.id)
		if SaveManager.equipped(_focus_slot) == eq_id:
			_action.text = tr("GARAGE_EQUIPPED").to_upper()
			_action.disabled = true
		else:
			_action.text = tr("GARAGE_EQUIP").to_upper()
		return
	match Progression.purchase_block(SaveManager.data, _entry(p)):
		"":
			_action.text = ("%s (%d)" % [tr("SELECT_BUY"), p.unlock_cost]).to_upper()
		"level":
			_action.text = (tr("GARAGE_NEED_LEVEL") % p.unlock_level).to_upper()
			_action.disabled = true
		_:
			_action.text = (tr("SELECT_NEED_COINS") % p.unlock_cost).to_upper()
			_action.disabled = true


func _on_action() -> void:
	var p := _part(_focus_slot)
	if not _owned(p):
		if Progression.purchase_block(SaveManager.data, _entry(p)) != "":
			return
		SaveManager.add_coins(-p.unlock_cost)
		SaveManager.unlock(PartData.category_for_slot(p.slot), String(p.id))
		play_ui_sound("ui_unlock")
	SaveManager.equip(_focus_slot, "" if p == null else String(p.id))
	SaveManager.save_game()
	_refresh()
