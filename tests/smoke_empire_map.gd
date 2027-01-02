extends Node
## Headless smoke test for the idle empire map, hub entry and farm repair flow.
## Run: godot --headless --path . tests/smoke_empire_map.tscn

const Empire := preload("res://core/empire_state.gd")
const MAP_SCENE := "res://scenes/empire_map.tscn"
const HOME_SCENE := "res://scenes/home.tscn"
const FARM_SCENE := "res://games/farm/farm_game.tscn"
const TEST_SAVE := "user://test_empire_progress.json"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	await _test_home_entry()
	await _test_map_interactions()
	await _test_map_save_roundtrip()
	await _test_farm_repair_mode()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("smoke_empire_map: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _test_home_entry() -> void:
	print("== empire smoke: home entry ==")
	var home: Node = (load(HOME_SCENE) as PackedScene).instantiate()
	add_child(home)
	await get_tree().process_frame
	var btn := _find_button(home, "EMPIRE")
	check(btn != null, "home hub shows the EMPIRE entry button")
	home.queue_free()
	await get_tree().process_frame


func _test_map_interactions() -> void:
	print("== empire smoke: map buttons, badges and unlock ==")
	var map: Node = (load(MAP_SCENE) as PackedScene).instantiate()
	add_child(map)
	await get_tree().process_frame
	map.set_process(false)
	check(map.empire != null, "map creates empire state")
	check(map.empire.businesses().size() == 10, "map has ten businesses")
	check(map.empire.coins() == 80, "map starts with shared coins")
	check(map.empire.is_unlocked("farm"), "farm starts unlocked")
	check(map.coins_label.text == "COINS  80", "HUD shows wallet")

	map.player_pos = map.building_center("farm")
	map._refresh_actions(true)
	check(map.primary_btn.visible and map.primary_btn.text == "ENTER", "near farm shows ENTER")
	check(not map.secondary_btn.visible, "no collect button with empty storage")

	map.player_pos = map.building_center("pizzeria")
	map._refresh_actions(true)
	check(map.primary_btn.visible and map.primary_btn.text == "BUILD 120", "near locked plot shows BUILD cost")
	check(map.primary_btn.disabled, "build disabled when coins are short")

	# Simulate one minute of farm production and collect it from the map.
	var last := float(map.empire.data["last_sim_at"])
	map.empire.simulate(last + 60.0)
	map._refresh_hud()
	map.player_pos = map.building_center("farm")
	map._refresh_actions(true)
	check(map.empire.stored("farm") == 60, "farm stored one minute of income")
	check(map.secondary_btn.visible and map.secondary_btn.text == "COLLECT 60", "COLLECT button shows stored coins")
	check(not map.primary_btn.disabled, "ENTER stays active")
	var got: int = map._collect_business("farm")
	check(got == 60, "map collect returns stored coins")
	check(map.empire.coins() == 140, "wallet increased after collect")
	check(map.coins_label.text == "COINS  140", "HUD refreshed after collect")

	# Now pizzeria is affordable.
	map.player_pos = map.building_center("pizzeria")
	map._refresh_actions(true)
	check(not map.primary_btn.disabled, "build enabled after collecting enough")
	check(map._try_build("pizzeria"), "pizzeria built from map")
	check(map.empire.is_unlocked("pizzeria"), "pizzeria unlocked")
	check(map.empire.coins() == 20, "unlock deducted from wallet")

	# Badges: full coin badge and incident attention badge.
	map.empire.data["businesses"]["farm"]["stored"] = 300.0
	check(map.badge_kind("farm") == "coin", "full business shows coin badge")
	map.empire.data["businesses"]["farm"]["incident"] = true
	check(map.badge_kind("farm") == "attention", "incident has priority attention badge")
	map.empire.data["businesses"]["farm"]["incident"] = false
	map.empire.data["businesses"]["farm"]["stored"] = 120.0
	map.player_pos = map.building_center("farm")
	map._refresh_actions(true)
	check(map.primary_btn.text == "REPAIR" or map.primary_btn.text == "ENTER", "farm action label valid")
	map.queue_free()
	await get_tree().process_frame


func _test_map_save_roundtrip() -> void:
	print("== empire smoke: save roundtrip ==")
	SaveManager.save_data()
	SaveManager.data = SaveManager._default_data()
	SaveManager.load_data()
	var st: Empire = Empire.new(SaveManager)
	check(st.is_unlocked("pizzeria"), "unlocked business persisted")
	check(st.coins() == 20, "wallet persisted")
	check(st.unlocked_count() == 2, "unlocked count persisted")


func _test_farm_repair_mode() -> void:
	print("== empire smoke: farm repair via existing pad ==")
	SaveManager.data = SaveManager._default_data()
	SaveManager.data["empire"] = {
		"version": 1,
		"coins": 100,
		"last_sim_at": Time.get_unix_time_from_system(),
		"businesses": {
			"farm": {"unlocked": true, "stored": 120.0, "incident": true, "next_incident_at": 0.0},
		},
	}
	SaveManager.save_data()
	GameSession.game_id = "farm"
	GameSession.mode = "empire"
	GameSession.date_string = ""
	GameSession.seed_value = 1
	GameSession.difficulty = 1

	var game: Node = (load(FARM_SCENE) as PackedScene).instantiate()
	game.test_skip_empire_return = true
	game.manual_sim = true
	add_child(game)
	await get_tree().process_frame
	check(game.mode == "empire", "farm loads in empire mode")
	check(game.money == 100, "farm wallet uses shared coins")
	check(game.farmhand_pad_label.visible, "FARMHAND pad is available for the incident")
	check(not game.chicken_pad_label.visible, "other pads hidden in repair mode")
	check(not game.coop_pad_label.visible, "coop pad hidden in repair mode")
	check(not game.collector_pad_label.visible, "collector pad hidden in repair mode")
	check(not game.seller_pad_label.visible, "seller pad hidden in repair mode")
	check(game.hint_label.text.contains("FARMHAND"), "hint points to the repair pad")
	game._try_buy_chicken()
	check(game.money == 100 and not game.finished, "hidden pads cannot be bought in repair mode")

	# Start the map away from any locked building.
	var map: Node = (load(MAP_SCENE) as PackedScene).instantiate()
	add_child(map)
	await get_tree().process_frame
	map.set_process(false)
	check(map.nearest_building_id() == "", "map starts away from any building")
	map.queue_free()
	await get_tree().process_frame

	var cost: int = game.farmhand_cost()
	game._move_to(game.pad_farmhand_pos())
	game._interact()
	await get_tree().process_frame
	check(bool(game.workers["farmhand"]["hired"]), "farmhand rehired at the pad")
	check(game.money == 100 - cost, "pad purchase uses shared wallet amount")
	check(game.empire.coins() == 100 - cost, "shared wallet charged the pad cost")
	check(not game.empire.has_incident("farm"), "incident cleared after buying the replacement")
	check(not game.finished, "repair mode does not trigger the win state")
	game.queue_free()
	await get_tree().process_frame
