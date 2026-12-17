extends GutTest

func test_kart_paths_follow_manifest() -> void:
	assert_eq(AssetLoader.kart_model_path("buggy"), "res://assets/karts/buggy/kart_buggy.glb")
	assert_eq(AssetLoader.kart_texture_path("buggy", "orm"), "res://assets/karts/buggy/kart_buggy_orm.png")


func test_other_paths_follow_manifest() -> void:
	assert_eq(AssetLoader.character_portrait_path("rusty"), "res://assets/characters/rusty/char_rusty_portrait.png")
	assert_eq(AssetLoader.item_icon_path("nitro"), "res://assets/items/item_nitro_icon.png")
	assert_eq(AssetLoader.vfx_sheet_path("mud_splash"), "res://assets/vfx/vfx_mud_splash_sheet.png")
	assert_eq(AssetLoader.onomatopoeia_path("bam"), "res://assets/vfx/onomatopoeia/ono_bam.png")
	assert_eq(AssetLoader.dirt_mask_path("mud"), "res://assets/dirt/dirt_mask_mud.png")
	assert_eq(AssetLoader.music_path("farm", "base"), "res://assets/audio/music_farm_base.ogg")


func test_missing_model_returns_placeholder() -> void:
	var model := AssetLoader.instantiate_model("res://assets/karts/nonexistent/kart_nonexistent.glb", Vector3(1, 1, 2))
	assert_not_null(model)
	assert_gt(model.get_child_count(), 0)
	model.free()


func test_missing_texture_returns_placeholder_and_is_reported() -> void:
	var path := "res://assets/ui/ui_test_missing_xyz.png"
	var tex := AssetLoader.load_texture(path, Vector2i(32, 32))
	assert_not_null(tex)
	assert_eq(tex.get_width(), 32)
	assert_true(AssetLoader.get_missing_assets().has(path))


func test_placeholder_color_is_deterministic() -> void:
	assert_eq(AssetLoader.color_from_string("abc"), AssetLoader.color_from_string("abc"))


func test_missing_audio_returns_null() -> void:
	assert_null(AssetLoader.load_audio("res://assets/audio/sfx_missing_test.ogg"))
