class_name SelectMenu
extends MenuScreen
## Character + vehicle selection with a rotating 3D preview. Only vehicles have stats (bars);
## selection hints reflect the level, coin and trophy requirements in the catalogue.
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
	title_key = "SELECT_TITLE"
	bg_name = "select"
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
	row.add_theme_constant_override("separation", 30)
	root.add_child(row)

	_preview = PreviewStage.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_preview)

	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 600
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)

	_coins_label = Label.new()
	_coins_label.theme_type_variation = &"HintLabel"
	_coins_label.add_theme_color_override("font_color", ComicTheme.YELLOW)
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_coins_label)

	col.add_child(_section_label("SELECT_DRIVER"))
	_driver_spinner = OptionSpinner.new().setup(_driver_labels(), _driver_index)
	_driver_spinner.changed.connect(func(i: int) -> void:
		_driver_index = i
		_refresh())
	_driver_spinner.focus_entered.connect(func() -> void: _preview.show_driver(_drivers[_driver_index].char_id))
	col.add_child(_driver_spinner)

	col.add_child(_section_label("SELECT_KART"))
	_kart_spinner = OptionSpinner.new().setup(_kart_labels(), _kart_index)
	_kart_spinner.changed.connect(func(i: int) -> void:
		_kart_index = i
		_refresh())
	_kart_spinner.focus_entered.connect(func() -> void: _preview.show_kart(_karts[_kart_index].model_id))
	col.add_child(_kart_spinner)
	_kart_bars = VBoxContainer.new()
	_kart_bars.add_theme_constant_override("separation", 2)
	col.add_child(_kart_bars)

	_status = make_label("")
	_status.text = ""
	_status.theme_type_variation = &"HintLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", ComicTheme.YELLOW)
	col.add_child(_status)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	# "Weiter" and the garage side by side (mockup shows one wide Weiter button).
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	col.add_child(actions)
	_go_button = make_button("SELECT_START", _on_go, 300)
	_go_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_go_button)
	var garage := make_button("SELECT_GARAGE", func() -> void: go(GARAGE_MENU), 250, "icon_garage")
	garage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(garage)

	_refresh()


func _section_label(key: String) -> Label:
	var l := make_label(key, "HintLabel")
	l.add_theme_color_override("font_color", ComicTheme.TEAL)
	return l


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
	StatBars.fill(box, ratios, {}, 300)


## Whether the current driver or vehicle is still locked.
func is_selection_locked() -> bool:
	return not SaveManager.is_unlocked("drivers", String(_drivers[_driver_index].id)) \
			or not SaveManager.is_unlocked("karts", String(_karts[_kart_index].id))


## Name of the cup that has to be won (1st place) for the selected vehicle ("" if not locked by a cup).
func _required_cup_name() -> String:
	var cup := String(_karts[_kart_index].unlock_cup)
	return tr("CUP_" + cup.trim_prefix("cup_").to_upper()) if cup != "" else ""


func _update_action() -> void:
	_go_button.disabled = is_selection_locked()
	_go_button.text = tr("SELECT_START").to_upper()
	_status.text = ""
	if not _go_button.disabled:
		return
	var driver := _drivers[_driver_index]
	var kart := _karts[_kart_index]
	if not SaveManager.is_unlocked("drivers", String(driver.id)):
		_status.text = tr("GARAGE_NEED_LEVEL") % driver.unlock_level
	elif kart.unlock_cup != &"":
		_status.text = tr("SELECT_LOCKED_CUP") % _required_cup_name()
	elif kart.unlock_level > int(SaveManager.data["level"]):
		_status.text = tr("GARAGE_NEED_LEVEL") % kart.unlock_level
	else:
		_status.text = tr("SELECT_NEED_COINS") % kart.unlock_cost


func _on_go() -> void:
	if is_selection_locked():
		return
	SaveManager.data["selected"]["driver"] = String(_drivers[_driver_index].id)
	SaveManager.data["selected"]["kart"] = String(_karts[_kart_index].id)
	SaveManager.save_game()
	go(MODE_MENU)
