class_name TrackIntroCard
extends CanvasLayer
## Lower third during the track flyover: race number, track name, its twist and how to skip.

var track: TrackData
var _panel: PanelContainer


func _init(track_data: TrackData = null) -> void:
	track = track_data
	layer = 12


func _ready() -> void:
	if track == null:
		return
	_panel = PanelContainer.new()
	_panel.theme = ComicTheme.build()
	var sb := ComicTheme.hud_box(ComicTheme.TEAL, 3, 22)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 18
	sb.content_margin_bottom = 22
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.custom_minimum_size.x = 900
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = -70.0
	_panel.offset_bottom = -70.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_panel.add_child(col)
	if GameSession.mode == GameMode.Kind.GRAND_PRIX and GameSession.cup != null:
		col.add_child(_line("%s  ·  %s %d/%d" % [tr(GameSession.cup.display_key), tr("GP_RACE"),
				GameSession.track_index + 1, GameSession.cup.tracks.size()], 30, ComicTheme.TEAL))
	else:
		col.add_child(_line(tr(GameMode.name_key(GameSession.mode)), 30, ComicTheme.TEAL))
	var title := _line(tr(track.display_key).to_upper(), 92, ComicTheme.PAPER)
	title.theme_type_variation = &"TitleLabel"
	col.add_child(title)
	var twist := _line(tr(track.twist_key), 28, ComicTheme.YELLOW)
	twist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(twist)
	col.add_child(_line("[%s]  %s" % ["A" if InputGlyphs.using_pad() else "Enter", tr("INTRO_SKIP")], 22, ComicTheme.ICE))
	_slide(-1000.0)
	create_tween().tween_method(_slide, -1000.0, 70.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _slide(x: float) -> void:
	_panel.offset_left = x
	_panel.offset_right = x + 900.0


## Slides the card out and removes it.
func leave() -> void:
	if _panel == null:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_method(_slide, _panel.offset_left, -1000.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _line(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
