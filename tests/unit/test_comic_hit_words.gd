extends GutTest
## Pure rule tests for the comic hit lettering and slow motion gating.

func test_hit_word_by_source() -> void:
	assert_eq(ComicVfx.hit_word(&"rock_cannon"), &"wham")
	assert_eq(ComicVfx.hit_word(&"homing_rocket"), &"boom")
	assert_eq(ComicVfx.hit_word(&"unknown_item"), &"bam")


func test_slowmo_only_offline_single_player() -> void:
	assert_true(ComicVfx.slowmo_allowed(false, false))
	assert_false(ComicVfx.slowmo_allowed(true, false))
	assert_false(ComicVfx.slowmo_allowed(false, true))
