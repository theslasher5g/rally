class_name RewardPanel
extends CanvasLayer
## Post-race overlay: coins, XP, level-up and new unlocks. Closes on any key/button.

signal closed

var _summary: Dictionary
var _ready_to_close := false


func _init(summary: Dictionary = {}) -> void:
	_summary = summary
	layer = 20


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	col.add_child(_label(tr("REWARD_TITLE"), 64))
	col.add_child(_label("+%d %s" % [int(_summary.get("coins", 0)), tr("REWARD_COINS")], 44))
	col.add_child(_label("+%d %s" % [int(_summary.get("xp", 0)), tr("REWARD_XP")], 44))
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = Progression.level_progress(int(_summary.get("total_xp", 0)))
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(520, 24)
	col.add_child(bar)
	if int(_summary.get("level_after", 1)) > int(_summary.get("level_before", 1)):
		col.add_child(_label(tr("REWARD_LEVEL_UP") % int(_summary["level_after"]), 56))
	for u: String in _summary.get("unlocks", []):
		col.add_child(_label("%s: %s" % [tr("REWARD_UNLOCKED"), _unlock_name(u)], 32))
	col.add_child(_label(tr("REWARD_CONTINUE"), 28))
	get_tree().create_timer(1.0).timeout.connect(func() -> void: _ready_to_close = true)


func _input(event: InputEvent) -> void:
	if _ready_to_close and event.is_pressed() and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		closed.emit()
		queue_free()


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	return l


## "category:id" -> localized name (falls back to the id).
func _unlock_name(entry: String) -> String:
	var id := entry.get_slice(":", 1)
	for e in UnlockCatalog.entries():
		if e["id"] == id:
			return tr(e["key"])
	return id
