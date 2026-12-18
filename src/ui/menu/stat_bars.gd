class_name StatBars
extends RefCounted
## Shared kart stat rows (label + bar + optional up/down arrow) for the selection screen and garage.


## Rebuilds `box` with one row per stat. `ratios`: key -> 0..1. `base`: key -> 0..1 of the currently
## equipped build; when given, a kit arrow shows whether the previewed value is better or worse.
static func fill(box: VBoxContainer, ratios: Dictionary, base: Dictionary = {}, bar_width := 300) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	for key: String in ratios:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var l := Label.new()
		l.text = TranslationServer.translate(key)
		l.custom_minimum_size.x = 190
		l.add_theme_font_size_override("font_size", 24)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.value = ratios[key]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(bar_width, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if key == "STAT_SPEED":
			bar.theme_type_variation = &"AccentBar"
		h.add_child(bar)
		var arrow := TextureRect.new()
		arrow.custom_minimum_size = Vector2(34, 34)
		arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not base.is_empty():
			var d: float = float(ratios[key]) - float(base.get(key, ratios[key]))
			if absf(d) > 0.004:
				var path := AssetLoader.ui_path("stat_up" if d > 0.0 else "stat_down")
				if AssetLoader.has_asset(path):
					arrow.texture = load(path)
		h.add_child(arrow)
		box.add_child(h)
