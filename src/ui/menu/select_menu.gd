class_name SelectMenu
extends MenuScreen
## Character + vehicle selection with a rotating 3D preview. Only vehicles have stats (bars);
## drivers are cosmetic and all free. Vehicles beyond the free ones come from cup trophies.
## The choice is stored in SaveManager (`selected.driver` / `selected.kart`).

const DRIVER_DIR := "res://data/drivers"
const KART_DIR := "res://data/karts"

var _drivers: Array[DriverData] = []
var _karts: Array[KartStats] = []
var _driver_index := 0
var _kart_index := 0

var _preview: PreviewStage
var _driver_spinner: OptionSpinner
var _kart_spinner: OptionSpinner
var _kart_bars: VBoxContainer
var _status: Label
var _go_button: Button
var _coins_label: Label


func _ready() -> void:
	back_scene = MAIN_MENU
	_drivers.assign(load_resources(DRIVER_DIR))
	_karts.assign(load_resources(KART_DIR))
	var sel: Dictionary = SaveManager.data["selected"]
	_driver_index = maxi(_index_of_id(_drivers, str(sel.get("driver", ""))), 0)
	_kart_index = maxi(_index_of_id(_karts, str(sel.get("kart", ""))), 0)
	super()


## Loads all .tres resources in a directory, sorted by sort_order (if any), unlock cost, then id. Works in exported builds (.remap).
static func load_resources(dir_path: String) -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(dir_path):
		var f := file.trim_suffix(".remap")
		if f.ends_with(".tres"):
			var res := load("%s/%s" % [dir_path, f])
			if res != null:
				out.append(res)
	out.sort_custom(func(a: Resource, b: Resource) -> bool:
		if "sort_order" in a and a.sort_order != b.sort_order:
			return a.sort_order < b.sort_order
		if a.unlock_cost != b.unlock_cost:
			return a.unlock_cost < b.unlock_cost
		return String(a.id) < String(b.id))
	return out


static func _index_of_id(list: Array, id: String) -> int:
	for i in list.size():
		if String(list[i].id) == id:
			return i
	return -1


static func kart_ratios(k: KartStats) -> Dictionary:
	return {
		"STAT_SPEED": clampf(k.top_speed / 80.0, 0.0, 1.0),
		"STAT_ACCEL": clampf(k.accel_value() / 60.0, 0.0, 1.0),
		"STAT_HANDLING": clampf(k.handling / 3.0, 0.0, 1.0),
		"STAT_GRIP": clampf(k.grip / 2.0, 0.0, 1.0),
		"STAT_DRIFT": clampf(k.drift_boost / 2.0, 0.0, 1.0),
	}


func _build(root: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	root.add_child(row)

	_preview = PreviewStage.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_preview)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 700
	row.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := make_label("SELECT_TITLE", "TitleLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_coins_label = Label.new()
	_coins_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_coins_label)

	col.add_child(make_label("SELECT_DRIVER"))
	_driver_spinner = OptionSpinner.new().setup(_driver_labels(), _driver_index)
	_driver_spinner.custom_minimum_size.x = 640
	_driver_spinner.changed.connect(func(i: int) -> void:
		_driver_index = i
		_refresh())
	_driver_spinner.focus_entered.connect(func() -> void: _preview.show_driver(_drivers[_driver_index].char_id))
	col.add_child(_driver_spinner)

	col.add_child(make_label("SELECT_KART"))
	_kart_spinner = OptionSpinner.new().setup(_kart_labels(), _kart_index)
	_kart_spinner.custom_minimum_size.x = 640
	_kart_spinner.changed.connect(func(i: int) -> void:
		_kart_index = i
		_refresh())
	_kart_spinner.focus_entered.connect(func() -> void: _preview.show_kart(_karts[_kart_index].model_id))
	col.add_child(_kart_spinner)
	_kart_bars = VBoxContainer.new()
	col.add_child(_kart_bars)

	_status = make_label("")
	_status.text = ""
	_status.add_theme_color_override("font_color", ComicTheme.YELLOW)
	col.add_child(_status)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	_go_button = make_button("SELECT_START", _on_go, 640)
	col.add_child(_go_button)
	var garage := make_button("SELECT_GARAGE", func() -> void: go(GARAGE_MENU), 640)
	var back := make_button("MENU_BACK", _on_back, 640)
	for b: Button in [_go_button, garage, back]:
		b.custom_minimum_size.y = 64    # keeps all three buttons inside the panel at 1080p
	col.add_child(garage)
	col.add_child(back)

	_refresh()


func _first_focus() -> Control:
	return _go_button


func _driver_labels() -> Array[String]:
	var out: Array[String] = []
	for d in _drivers:
		out.append(_decorate(tr(d.display_key), "drivers", String(d.id)))
	return out


func _kart_labels() -> Array[String]:
	var out: Array[String] = []
	for k in _karts:
		out.append(_decorate(tr(k.display_key), "karts", String(k.id)))
	return out


func _decorate(name_text: String, category: String, id: String) -> String:
	return name_text if SaveManager.is_unlocked(category, id) else "%s  [%s]" % [name_text, tr("SELECT_LOCKED")]


func _refresh() -> void:
	if _drivers.is_empty() or _karts.is_empty():
		_status.text = tr("SELECT_NO_DATA")
		_go_button.disabled = true
		return
	_coins_label.text = "%s %d   %s: %d" % [tr("SELECT_LEVEL"), int(SaveManager.data["level"]),
			tr("SELECT_COINS"), int(SaveManager.data["coins"])]
	_driver_spinner.choices = _driver_labels()
	_driver_spinner.index = _driver_index
	_kart_spinner.choices = _kart_labels()
	_kart_spinner.index = _kart_index
	_fill_bars(_kart_bars, kart_ratios(_karts[_kart_index]))
	if _driver_spinner.has_focus():
		_preview.show_driver(_drivers[_driver_index].char_id)
	else:
		_preview.show_kart(_karts[_kart_index].model_id)
	_update_action()


func _fill_bars(box: VBoxContainer, ratios: Dictionary) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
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
		box.add_child(h)


## True when the current vehicle is not unlocked yet (drivers are all free; vehicles come from cup trophies).
func is_selection_locked() -> bool:
	return not SaveManager.is_unlocked("drivers", String(_drivers[_driver_index].id)) \
			or not SaveManager.is_unlocked("karts", String(_karts[_kart_index].id))


## Name of the cup that has to be won (1st place) for the selected vehicle ("" if not locked by a cup).
func _required_cup_name() -> String:
	var cup := String(_karts[_kart_index].unlock_cup)
	return tr("CUP_" + cup.trim_prefix("cup_").to_upper()) if cup != "" else ""


func _update_action() -> void:
	_go_button.disabled = is_selection_locked()
	_go_button.text = tr("SELECT_START")
	if _go_button.disabled:
		_status.text = tr("SELECT_LOCKED_CUP") % _required_cup_name()
	else:
		_status.text = ""


func _on_go() -> void:
	if is_selection_locked():
		return
	SaveManager.data["selected"]["driver"] = String(_drivers[_driver_index].id)
	SaveManager.data["selected"]["kart"] = String(_karts[_kart_index].id)
	SaveManager.save_game()
	go(MODE_MENU)
