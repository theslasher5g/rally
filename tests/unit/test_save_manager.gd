extends GutTest

const SaveScript := preload("res://src/core/save_manager.gd")

func test_default_data_has_current_version() -> void:
	assert_eq(SaveScript.default_data()["version"], SaveScript.SAVE_VERSION)


func test_migrate_fills_missing_keys_from_defaults() -> void:
	var old := {"version": 0, "coins": 120}
	var migrated := SaveScript.migrate(old)
	assert_eq(migrated["coins"], 120)
	assert_eq(migrated["version"], SaveScript.SAVE_VERSION)
	assert_true(migrated["unlocked"]["drivers"].has("driver_default"))
	assert_true(migrated.has("stats"))


func test_migrate_merges_nested_dictionaries() -> void:
	var old := {"version": 1, "stats": {"wins": 7}}
	var migrated := SaveScript.migrate(old)
	assert_eq(migrated["stats"]["wins"], 7)
	assert_eq(migrated["stats"]["races"], 0)


func test_unlock_is_idempotent() -> void:
	var sm: Node = autofree(load("res://src/core/save_manager.gd").new())
	sm.data = SaveScript.default_data()
	assert_true(sm.unlock("karts", "kart_x"))
	assert_false(sm.unlock("karts", "kart_x"))
	assert_true(sm.is_unlocked("karts", "kart_x"))


func test_coins_never_negative() -> void:
	var sm: Node = autofree(load("res://src/core/save_manager.gd").new())
	sm.data = SaveScript.default_data()
	sm.add_coins(50)
	sm.add_coins(-500)
	assert_eq(sm.data["coins"], 0)


func test_equip_stores_slot() -> void:
	var sm: Node = autofree(load("res://src/core/save_manager.gd").new())
	sm.data = SaveScript.default_data()
	sm.equip("paint", "paint_red")
	assert_eq(sm.equipped("paint"), "paint_red")
