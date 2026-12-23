class_name ToastStack
extends CanvasLayer
## Small cards that slide in on the right (achievement, challenge, season reward). One at a time;
## more wait in a queue. Created on demand under the root, works in menus and races.

const SHOW_SECONDS := 3.6
const WIDTH := 520.0

static var _instance: ToastStack

var _queue: Array[Dictionary] = []
var _busy := false


static func push(tree: SceneTree, title: String, text: String, icon_path := "") -> void:
	if not is_instance_valid(_instance):
		_instance = ToastStack.new()
		tree.root.add_child.call_deferred(_instance)
	_instance._queue.append({"title": title, "text": text, "icon": icon_path})
	_instance._next.call_deferred()


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _next() -> void:
	if _busy or _queue.is_empty() or not is_inside_tree():
		return
	_busy = true
	var data: Dictionary = _queue.pop_front()
	var card := PanelContainer.new()
	card.theme = ComicTheme.build()
	card.add_theme_stylebox_override("panel", ComicTheme.make_box(Color(ComicTheme.MUD, 0.96), ComicTheme.TEAL, 3, 18, 6))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.offset_top = 270.0
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var icon_path := String(data["icon"])
	if icon_path != "" and AssetLoader.has_asset(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(84, 84)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var head := Label.new()
	head.text = data["title"]
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", ComicTheme.TEAL)
	col.add_child(head)
	var body := Label.new()
	body.text = data["text"]
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 27)
	col.add_child(body)
	card.custom_minimum_size.x = WIDTH
	card.offset_left = 20.0
	card.offset_right = 20.0 + WIDTH
	var tw := create_tween()
	tw.tween_method(_slide.bind(card), 0.0, 1.0, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(SHOW_SECONDS)
	tw.tween_method(_slide.bind(card), 1.0, 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		card.queue_free()
		_busy = false
		_next())


## 0 = outside the right edge, 1 = resting position.
func _slide(amount: float, card: Control) -> void:
	card.offset_left = lerpf(20.0, -WIDTH - 36.0, amount)
	card.offset_right = card.offset_left + WIDTH
