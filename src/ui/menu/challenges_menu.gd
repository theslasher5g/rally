extends MenuScreen
## Daily and weekly challenges plus the season track. A finished challenge or reached season tier
## is a button: press it to claim the reward. Dark rows, light text, yellow focus (like achievements).

const ROW_HEIGHT := 112

var _first: Button
var _rows: Array[Button] = []
var _scroll: ScrollContainer


func _ready() -> void:
	back_scene = MAIN_MENU
	title_key = "CH_TITLE"
	bg_name = "challenges"
	Challenges.refresh()
	super()


func _build(root: Control) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	root.add_child(col)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	_scroll = scroll
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	var now := Challenges.now()
	var locale := TranslationServer.get_locale()
	_section(list, tr("CH_DAILY"), _countdown(ChallengeRules.seconds_to_next_day(now)))
	var streak := int(SaveManager.data["challenges"].get("streak", 0))
	if streak > 0:
		var s := Label.new()
		s.text = tr("CH_STREAK") % streak
		s.add_theme_color_override("font_color", ComicTheme.YELLOW)
		list.add_child(s)
	var daily := _grid(list)
	for d in ChallengeRules.active(SaveManager.data, Challenges.cfg, "daily"):
		daily.add_child(_challenge_row(d, locale))
	_section(list, tr("CH_WEEKLY"), _countdown(ChallengeRules.seconds_to_next_week(now)))
	var weekly := _grid(list)
	for d in ChallengeRules.active(SaveManager.data, Challenges.cfg, "weekly"):
		weekly.add_child(_challenge_row(d, locale))
	_season_section(list, locale, now)


## Redraws the page after a claim and keeps scroll position and focus where they were.
func _rebuild() -> void:
	var index := _rows.find(get_viewport().gui_get_focus_owner() as Button)
	var scroll_pos := _scroll.scroll_vertical
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_rows.clear()
	_first = null
	_last_focus = null
	_assemble()
	await get_tree().process_frame
	if not is_inside_tree() or _rows.is_empty():
		return
	_rows[clampi(index, 0, _rows.size() - 1)].grab_focus()
	_scroll.scroll_vertical = scroll_pos


## Two-column tile grid like the mockup.
func _grid(list: Control) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	list.add_child(g)
	return g


func _first_focus() -> Control:
	return _first


func _section(list: Control, title: String, right: String) -> void:
	var h := HBoxContainer.new()
	var t := Label.new()
	t.text = title
	t.theme_type_variation = &"TitleLabel"
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_constant_override("outline_size", 10)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var r := Label.new()
	r.text = right
	r.add_theme_color_override("font_color", ComicTheme.YELLOW)
	h.add_child(r)
	list.add_child(h)


func _countdown(seconds: int) -> String:
	var days := seconds / 86400
	var hours := (seconds % 86400) / 3600
	var mins := (seconds % 3600) / 60
	return tr("CH_LEFT") % (("%dd %dh" % [days, hours]) if days > 0 else ("%dh %dm" % [hours, mins]))


func _challenge_row(d: Dictionary, locale: String) -> Button:
	var data := SaveManager.data
	var done := ChallengeRules.is_complete(data, d)
	var claimed := ChallengeRules.is_claimed(data, d)
	var reward: Dictionary = Challenges.cfg["rewards"][d["kind"]]
	var detail := "+%d %s  +%d XP  +%d %s" % [int(reward["coins"]), tr("CH_COINS"), int(reward["xp"]),
			int(reward["points"]), tr("CH_POINTS")]
	var right := tr("CH_CLAIMED") if claimed else (tr("CH_CLAIM") if done else
			"%d / %d" % [ChallengeRules.progress_of(data, d), int(d["target"])])
	var row := _make_row(ChallengeRules.text(d, locale), detail, right, done and not claimed, claimed,
			float(ChallengeRules.progress_of(data, d)) / float(d["target"]) if not done else -1.0,
			"challenge_%s" % d["kind"])
	if done and not claimed:
		row.pressed.connect(func() -> void:
			Challenges.claim(d)
			play_ui_sound("ui_trophy")
			_rebuild())
	return row


func _season_section(list: Control, locale: String, now: int) -> void:
	var seasons := Challenges.seasons
	var th := Challenges.theme()
	var name_t: Dictionary = th.get("name", {})
	_section(list, "%s: %s" % [tr("CH_SEASON"), String(name_t.get(locale.substr(0, 2), name_t.get("en", "")))],
			_countdown(ChallengeRules.season_seconds_left(now, seasons)))
	var badge_path := AssetLoader.ui_path("season_badge_%s" % String(th.get("id", "")))
	if AssetLoader.has_asset(badge_path):
		var badge := TextureRect.new()
		badge.texture = load(badge_path)
		badge.custom_minimum_size = Vector2(140, 140)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		list.add_child(badge)
	var desc_t: Dictionary = th.get("desc", {})
	var desc := Label.new()
	desc.text = String(desc_t.get(locale.substr(0, 2), desc_t.get("en", "")))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(desc)
	var points := int(SaveManager.data["season"]["points"])
	var tiers: Array = seasons.get("tiers", [])
	for i in tiers.size():
		var t: Dictionary = tiers[i]
		var claimed := (SaveManager.data["season"]["claimed"] as Array).has(i)
		var reached := points >= int(t["points"])
		var detail := "+%d %s" % [int(t["coins"]), tr("CH_COINS")]
		var u: Array = t.get("unlock", [])
		if u.size() == 2:
			detail += "  +  " + _unlock_name(String(u[0]), String(u[1]))
		var right := tr("CH_CLAIMED") if claimed else (tr("CH_CLAIM") if reached else
				"%d / %d" % [points, int(t["points"])])
		var row := _make_row("%s %d" % [tr("CH_TIER"), i + 1], detail, right, reached and not claimed, claimed,
				float(points) / float(t["points"]) if not reached else -1.0,
				"season_tier_%d" % mini(i + 1, 3))
		if reached and not claimed:
			var idx := i
			row.pressed.connect(func() -> void:
				Challenges.claim_tier(idx)
				play_ui_sound("ui_levelup")
				_rebuild())
		list.add_child(row)


func _unlock_name(category: String, id: String) -> String:
	for e in UnlockCatalog.entries():
		if e["category"] == category and e["id"] == id:
			return tr(String(e["key"]))
	return id


## One row. `ready` = claimable (highlighted), `claimed` = dimmed. bar < 0 hides the progress bar.
func _make_row(title: String, detail: String, right: String, ready: bool, claimed: bool, bar: float,
		icon_name := "") -> Button:
	var row := Button.new()
	row.theme_type_variation = &"RowButton"
	row.focus_mode = Control.FOCUS_ALL
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.mouse_entered.connect(row.grab_focus)
	if claimed:
		row.modulate = Color(1, 1, 1, 0.65)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 16)
	row.add_child(margin)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(h)

	var icon_path := AssetLoader.ui_path(icon_name)
	if icon_name != "" and AssetLoader.has_asset(icon_path):
		var icon := TextureRect.new()
		icon.texture = load(icon_path)
		icon.custom_minimum_size = Vector2(76, 76)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color(1, 1, 1, 0.45 if claimed else 1.0)
		h.add_child(icon)

	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(text)
	var title_l := Label.new()
	title_l.text = title
	title_l.add_theme_font_size_override("font_size", 28)
	title_l.clip_text = true
	var detail_l := Label.new()
	detail_l.text = detail
	detail_l.add_theme_font_size_override("font_size", 20)
	detail_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(title_l)
	text.add_child(detail_l)

	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.custom_minimum_size.x = 170
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(side)
	var right_l := Label.new()
	right_l.text = right
	right_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_l.add_theme_font_size_override("font_size", 24)
	side.add_child(right_l)
	if bar >= 0.0:
		var b := ProgressBar.new()
		b.max_value = 1.0
		b.value = bar
		b.show_percentage = false
		b.custom_minimum_size = Vector2(160, 18)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(b)

	var labels: Array[Label] = [title_l, detail_l, right_l]
	var set_colors := func(focused: bool) -> void:
		var c := ComicTheme.INK if focused else (
				ComicTheme.DISABLED.lightened(0.25) if claimed else (ComicTheme.YELLOW if ready else ComicTheme.PAPER))
		for l in labels:
			l.add_theme_constant_override("outline_size", 0 if focused else 4)
			l.add_theme_color_override("font_color", c)
	set_colors.call(false)
	row.focus_entered.connect(func() -> void: set_colors.call(true))
	row.focus_exited.connect(func() -> void: set_colors.call(false))
	if _first == null:
		_first = row
	_rows.append(row)
	return row
