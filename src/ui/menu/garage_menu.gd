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
	col.add_theme_constant_override("separation", 10)
	row.add_child(col)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	_preview = PreviewStage.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_preview)
	var view_btn := make_button("GARAGE_VIEW_DRIVER", func() -> void:
		_view_driver = not _view_driver
		_refresh(), 460)
	view_btn.name = "ViewButton"
	view_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(view_btn)
	right.add_child(make_label("GARAGE_PREVIEW_HINT", "HintLabel"))
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := make_label("GARAGE_TITLE", "TitleLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_header = Label.new()
	head.add_child(_header)
	for slot in SLOT_ORDER:
		var slot_row := HBoxContainer.new()
		slot_row.add_theme_constant_override("separation", 16)
		col.add_child(slot_row)
		var slot_label := make_label(SLOT_KEYS[slot])
		slot_label.custom_minimum_size.x = 210
		slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_row.add_child(slot_label)
		var sp := OptionSpinner.new().setup(_labels(slot), _index[slot])
		sp.custom_minimum_size.x = 440
		sp.changed.connect(func(i: int) -> void:
			_index[slot] = i
			_focus_slot = slot
			_refresh())
		sp.focus_entered.connect(func() -> void:
			_focus_slot = slot
			_refresh())
		_spinners[slot] = sp
		slot_row.add_child(sp)
	_bars = VBoxContainer.new()
	col.add_child(_bars)
	_status = make_label("")
	_status.text = ""
	_status.add_theme_color_override("font_color", ComicTheme.YELLOW)
	col.add_child(_status)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 16)
	col.add_child(action_row)
	_action = make_button("GARAGE_EQUIP", _on_action, 330)
	action_row.add_child(_action)
	action_row.add_child(make_button("MENU_BACK", _on_back, 330))
	_refresh()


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


func _refresh() -> void:
	_header.text = "%s %d   %s: %d" % [tr("SELECT_LEVEL"), int(SaveManager.data["level"]),
			tr("SELECT_COINS"), int(SaveManager.data["coins"])]
	for slot in SLOT_ORDER:
		var sp: OptionSpinner = _spinners[slot]
		sp.choices = _labels(slot)
		sp.index = _index[slot]
	for c in _bars.get_children():
		_bars.remove_child(c)
		c.queue_free()
	var ratios := _ratios(_preview_stats())
	for key: String in ratios:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = tr(key)
		l.custom_minimum_size.x = 230
		l.add_theme_font_size_override("font_size", 24)
		h.add_child(l)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.value = ratios[key]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(380, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bar)
		_bars.add_child(h)
	_update_action()
	_update_preview()


## Rotating 3D preview of the kart with all currently selected (not yet bought) parts, or the driver.
func _update_preview() -> void:
	if _preview == null or not is_inside_tree():
		return
	var view_btn := find_child("ViewButton", true, false) as Button
	if view_btn:
		view_btn.text = tr("GARAGE_VIEW_KART") if _view_driver else tr("GARAGE_VIEW_DRIVER")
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
			_action.text = tr("GARAGE_EQUIPPED")
			_action.disabled = true
		else:
			_action.text = tr("GARAGE_EQUIP")
		return
	match Progression.purchase_block(SaveManager.data, _entry(p)):
		"":
			_action.text = "%s (%d)" % [tr("SELECT_BUY"), p.unlock_cost]
		"level":
			_action.text = tr("GARAGE_NEED_LEVEL") % p.unlock_level
			_action.disabled = true
		_:
			_action.text = tr("SELECT_NEED_COINS") % p.unlock_cost
			_action.disabled = true


func _on_action() -> void:
	var p := _part(_focus_slot)
	if not _owned(p):
		if Progression.purchase_block(SaveManager.data, _entry(p)) != "":
			return
		SaveManager.add_coins(-p.unlock_cost)
		SaveManager.unlock(PartData.category_for_slot(p.slot), String(p.id))
	SaveManager.equip(_focus_slot, "" if p == null else String(p.id))
	SaveManager.save_game()
	_refresh()
