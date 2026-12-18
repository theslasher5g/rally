extends Node
## Global signal hub. Systems talk through these signals instead of direct references.
## Keep this file signal-only: no state, no logic.

# --- Race flow ---
signal race_countdown_started(seconds: int)
signal race_started
signal lap_completed(kart_id: int, lap: int, lap_time: float)
signal race_finished(kart_id: int, place: int)
signal position_changed(kart_id: int, place: int)
signal race_countdown_tick(seconds_left: int)
signal kart_wrong_way(kart_id: int, active: bool)
signal kart_respawned(kart_id: int)
signal coin_collected(kart_id: int, total: int)
signal start_boost_result(kart_id: int, kind: StringName)

# --- Kart events ---
signal kart_boosted(kart_id: int, level: int)
signal kart_drift_level_changed(kart_id: int, level: int)
signal nitro_charged(kart_id: int, tank_fraction: float, drift_level: int)
signal kart_landed(kart_id: int, impact: float)
signal kart_hit(kart_id: int, source_item_id: StringName)
signal kart_surface_changed(kart_id: int, surface_id: StringName)

# --- Items ---
signal item_received(kart_id: int, item_id: StringName)
signal item_used(kart_id: int, item_id: StringName)
## Timed item effect started on a kart (compass, fog_light, magnet, chaos_mini, chaos_giant, chaos_invert, radio_ping ...).
signal item_effect_started(kart_id: int, effect: StringName)

# --- Presentation (comic VFX, audio, voice) ---
## Victim got hit by `attacker_id` (-1 = unknown / trap). Only used for the attacker's own popup.
signal kart_hit_by(victim_id: int, attacker_id: int, source_item_id: StringName)
signal comic_popup_requested(word: StringName, world_position: Vector3)
signal sfx_requested(sfx_id: StringName, world_position: Vector3)
signal voice_line_requested(driver_id: StringName, event_id: StringName)
## Local-only cosmetic driver gag (never networked), see DriverGags.
## Local detection only (never networked): kart cannot move despite throttle.
signal kart_stuck(kart_id: int, stuck: bool)
signal driver_gag_requested(kart_id: int, gag_id: StringName)
## Caption for the local player (accessibility). Keys are localization keys, resolved by Subtitles.
signal subtitle_requested(speaker_key: String, text_key: String)

# --- Achievements / progression ---
## Race scene tells the achievement system which kart belongs to the local player.
signal local_kart_registered(kart_id: int)
signal kart_trick_performed(kart_id: int)
## Result of the local player's race. Keys: place, racers, mode, track_id, mirror, coins, online, driver_id, new_record, time (finish time, s).
signal player_race_result(info: Dictionary)
## Grand Prix finished. `rank` is the local player's final cup rank (1 = gold).
signal cup_completed(cup_id: String, rank: int)
signal achievement_unlocked(api_name: String)
## A counted stat of the local player grew (same names as data/achievements.json). Feeds challenges.
signal stat_added(stat: String, amount: int)
signal challenge_completed(key: String)
signal season_tier_reached(tier: int)

# --- Meta / services ---
signal settings_changed(section: StringName, key: StringName)
signal locale_changed(locale: String)
signal steam_status_changed(available: bool)
signal asset_fallback_used(path: String)
