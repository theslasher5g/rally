extends Node
## Global signal hub. Systems talk through these signals instead of direct references.
## Keep this file signal-only: no state, no logic.

# --- Race flow ---
signal race_countdown_started(seconds: int)
signal race_started
signal lap_completed(kart_id: int, lap: int, lap_time: float)
signal race_finished(kart_id: int, place: int)
signal position_changed(kart_id: int, place: int)

# --- Kart events ---
signal kart_boosted(kart_id: int, level: int)
signal kart_drift_level_changed(kart_id: int, level: int)
signal kart_landed(kart_id: int, impact: float)
signal kart_hit(kart_id: int, source_item_id: StringName)
signal kart_surface_changed(kart_id: int, surface_id: StringName)

# --- Items ---
signal item_received(kart_id: int, item_id: StringName)
signal item_used(kart_id: int, item_id: StringName)

# --- Presentation (comic VFX, audio, voice) ---
signal comic_popup_requested(word: StringName, world_position: Vector3)
signal sfx_requested(sfx_id: StringName, world_position: Vector3)
signal voice_line_requested(driver_id: StringName, event_id: StringName)

# --- Meta / services ---
signal settings_changed(section: StringName, key: StringName)
signal locale_changed(locale: String)
signal steam_status_changed(available: bool)
signal asset_fallback_used(path: String)
