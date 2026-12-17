extends GutTest


func test_engine_rpm_rises_with_speed_and_resets_on_shift() -> void:
	var top := 40.0
	assert_lt(AudioMath.engine_rpm(0.0, top, 1.0), AudioMath.engine_rpm(7.0, top, 1.0))
	# Just after a shift (start of gear 2) revs fall below the end of gear 1.
	assert_lt(AudioMath.engine_rpm(8.1, top, 1.0), AudioMath.engine_rpm(7.9, top, 1.0))
	assert_lt(AudioMath.engine_rpm(20.0, top, 0.0), AudioMath.engine_rpm(20.0, top, 1.0))


func test_engine_mix_crossfades() -> void:
	var low := AudioMath.engine_mix(0.1)
	var high := AudioMath.engine_mix(1.0)
	assert_gt(low.x, low.y)
	assert_gt(high.y, high.x)
	assert_gt(AudioMath.engine_pitch(1.0, false), AudioMath.engine_pitch(0.0, false))
	assert_gt(AudioMath.engine_pitch(0.5, true), AudioMath.engine_pitch(0.5, false))


func test_surface_loop_mapping_and_volume() -> void:
	var mud := SurfaceRegistry.get_surface(&"mud")
	assert_eq(AudioMath.surface_loop_name(mud), &"mud_loop")
	assert_eq(AudioMath.surface_loop_name(null), &"asphalt_loop")
	assert_eq(AudioMath.surface_volume(30.0, 40.0, 1), 0.0, "airborne is silent")
	assert_gt(AudioMath.surface_volume(30.0, 40.0, 4), AudioMath.surface_volume(5.0, 40.0, 4))
	assert_gt(AudioMath.drift_volume(true, 0.0, 4), 0.5)
	assert_eq(AudioMath.drift_volume(true, 0.0, 0), 0.0)


func test_music_targets_and_final_lap() -> void:
	assert_eq(AudioMath.music_targets(true, false, false)[&"lead"], 0.0)
	assert_eq(AudioMath.music_targets(true, true, false)[&"lead"], 1.0)
	assert_eq(AudioMath.music_targets(false, false, false)[&"drums"], 0.0)
	assert_true(AudioMath.is_final_lap_start(2, 3))
	assert_false(AudioMath.is_final_lap_start(1, 3))
	assert_false(AudioMath.is_final_lap_start(0, 1))


func test_placeholder_sfx_valid() -> void:
	for sfx_name in PlaceholderAudio.SFX_SPECS.keys():
		var wav := PlaceholderAudio.make_sfx(sfx_name)
		assert_gt(wav.data.size(), 0, "%s has data" % sfx_name)
	var loop := PlaceholderAudio.make_sfx(&"engine_idle")
	assert_eq(loop.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(PlaceholderAudio.make_sfx(&"hit").loop_mode, AudioStreamWAV.LOOP_DISABLED)
	assert_gt(PlaceholderAudio.make_sfx(&"unknown_thing").data.size(), 0)


func test_music_stems_have_equal_length() -> void:
	var sizes := []
	for layer in PlaceholderAudio.MUSIC_LAYERS:
		var wav := PlaceholderAudio.make_music(&"farm", layer)
		sizes.append(wav.data.size())
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(sizes[0], sizes[1])
	assert_eq(sizes[1], sizes[2])


func test_audio_manager_falls_back_to_placeholder() -> void:
	var s := AudioManager.get_sfx(&"definitely_missing_sound")
	assert_not_null(s)
	assert_same(s, AudioManager.get_sfx(&"definitely_missing_sound"), "cached")


func test_voice_clip_fallback_and_path() -> void:
	var v := VoiceDirector.new()
	add_child_autofree(v)
	assert_eq(VoiceDirector.voice_path(&"bella", &"hit", 2), "res://assets/audio/voice_bella_hit_2.ogg")
	assert_not_null(v.get_clip(&"bella", &"hit"))
	assert_true(v.can_say(1, &"hit", 100.0))


func test_voice_cooldown() -> void:
	var v := VoiceDirector.new()
	add_child_autofree(v)
	v._global_last = 100.0
	assert_false(v.can_say(1, &"hit", 100.2), "global cooldown")
	v._global_last = 0.0
	v._kart_last[1] = 99.0
	assert_false(v.can_say(1, &"hit", 100.0), "kart cooldown")
	assert_true(v.can_say(1, &"win", 100.0), "win ignores kart cooldown")


func test_music_director_starts_synced_stems() -> void:
	var m := MusicDirector.new()
	add_child_autofree(m)
	m.start_track(&"farm", 3)
	assert_true(m.is_playing())
	assert_eq(m._players.size(), 3)
	m.stop()
	assert_false(m.is_playing())
