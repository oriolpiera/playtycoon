extends SceneTree
## Headless tests for the shared core: GameRegistry, DailySchedule, DailySeed.

const Registry := preload("res://core/game_registry.gd")
const Schedule := preload("res://core/daily_schedule.gd")
const Daily := preload("res://core/daily_seed.gd")
const TITLES := {
	"bakery": "BAKERY TYCOON",
	"cafeteria": "CAFETERIA TYCOON",
	"carpentry": "CARPENTRY TYCOON",
	"carwash": "CAR WASH TYCOON",
	"farm": "FARM TYCOON",
	"gasstation": "GAS STATION TYCOON",
	"hotel": "HOTEL TYCOON",
	"laundry": "LAUNDRY TYCOON",
	"lumber": "LUMBER TYCOON",
	"pizzeria": "PIZZA TYCOON",
	"supermarket": "SUPERMARKET TYCOON",
}

var _failures := 0
var _checks := 0


func _initialize() -> void:
	print("== registry ==")
	check(Registry.ids() == ["bakery", "cafeteria", "carpentry", "carwash", "farm", "gasstation", "hotel", "laundry", "lumber", "pizzeria", "supermarket"], "registry ids")
	for gid in ["bakery", "cafeteria", "carpentry", "carwash", "farm", "gasstation", "hotel", "laundry", "lumber", "pizzeria", "supermarket"]:
		check(Registry.has_game(gid), "has_game %s" % gid)
	check(not Registry.has_game("nope"), "has_game false for unknown")
	for gid in Registry.ids():
		check(ResourceLoader.exists(Registry.scene_path(gid)), "scene exists for %s" % gid)
		check(Registry.image_path(gid) == "res://assets/game_cards/%s.png" % gid, "card image path for %s" % gid)
		check(Registry.image_path(gid) != "" and ResourceLoader.exists(Registry.image_path(gid)), "card image exists for %s" % gid)
		check(Registry.title(gid) == TITLES[gid], "title for %s" % gid)
		check(Registry.practice_difficulty(gid) == 3, "practice difficulty for %s" % gid)
		check(Registry.max_difficulty(gid) == 6, "max difficulty for %s" % gid)
		check(Registry.daily_difficulty(gid) == 4, "daily difficulty for %s" % gid)
		check(Registry.resolve_difficulty(gid, "daily", 0) == 4, "resolve daily default")
		check(Registry.resolve_difficulty(gid, "practice", 0) == 3, "resolve practice default")
		check(Registry.resolve_difficulty(gid, "daily", 99) == 6, "override clamps to max")
		check(Registry.resolve_difficulty(gid, "practice", 1) == 1, "override level 1")
	check(Registry.global_max_difficulty() == 6, "global max difficulty is 6")

	print("== schedule ==")
	# Rotation history: two games before the 2026-12-30 rollout, three games
	# from 2026-12-30, four games from 2026-12-31, the ten-game cycle from
	# 2027-01-01 (farm, pizzeria, cafeteria, hotel, carwash, bakery,
	# supermarket, carpentry, laundry, gas station) and the eleven-game cycle
	# including lumber from 2027-01-14.
	check(Schedule.game_for_date("2026-12-28") == "pizzeria", "2026-12-28 is pizzeria (two-game rotation)")
	check(Schedule.game_for_date("2026-12-29") == "farm", "2026-12-29 is farm (two-game rotation)")
	check(Schedule.game_for_date("2026-12-30") == "farm", "2026-12-30 is farm (three-game rotation)")
	check(Schedule.game_for_date("2026-12-31") == "cafeteria", "2026-12-31 is cafeteria (four-game rotation)")
	check(Schedule.game_for_date("2027-01-01") == "gasstation", "2027-01-01 is gasstation (ten-game rotation)")
	check(Schedule.game_for_date("2027-01-02") == "farm", "2027-01-02 is farm")
	check(Schedule.game_for_date("2027-01-03") == "pizzeria", "2027-01-03 is pizzeria")
	check(Schedule.game_for_date("2027-01-04") == "cafeteria", "2027-01-04 is cafeteria")
	check(Schedule.game_for_date("2027-01-05") == "hotel", "2027-01-05 is hotel")
	check(Schedule.game_for_date("2027-01-06") == "carwash", "2027-01-06 is carwash")
	check(Schedule.game_for_date("2027-01-07") == "bakery", "2027-01-07 is bakery")
	check(Schedule.game_for_date("2027-01-08") == "supermarket", "2027-01-08 is supermarket")
	check(Schedule.game_for_date("2027-01-09") == "carpentry", "2027-01-09 is carpentry")
	check(Schedule.game_for_date("2027-01-10") == "laundry", "2027-01-10 is laundry")
	check(Schedule.game_for_date("2027-01-11") == "gasstation", "2027-01-11 is gasstation (cycle repeats)")
	check(Schedule.game_for_date("2027-01-12") == "farm", "2027-01-12 is farm")
	check(Schedule.game_for_date("2027-01-13") == "pizzeria", "2027-01-13 is pizzeria (ten-game cycle repeats)")
	check(Schedule.game_for_date("2027-01-14") == "gasstation", "2027-01-14 is gasstation (eleven-game rotation)")
	check(Schedule.game_for_date("2027-01-15") == "lumber", "2027-01-15 is lumber (new game in rotation)")
	check(Schedule.game_for_date("2027-01-16") == "farm", "2027-01-16 is farm")
	# Streak continuity across each rollout boundary.
	check(Schedule.previous_occurrence("farm", "2026-12-30") == "2026-12-29", "farm appearances continue across the 12-30 rollout")
	check(Schedule.previous_occurrence("farm", "2027-01-02") == "2026-12-30", "previous farm appearance spans the 12-31 and 01-01 rollouts")
	check(Schedule.previous_occurrence("farm", "2027-01-12") == "2027-01-02", "farm appearances continue in the ten-game rotation")
	check(Schedule.previous_occurrence("pizzeria", "2026-12-31") == "2026-12-28", "previous pizzeria appearance spans the old rotation")
	check(Schedule.previous_occurrence("pizzeria", "2027-01-03") == "2026-12-28", "pizzeria appearances continue into the ten-game rotation")
	check(Schedule.previous_occurrence("pizzeria", "2027-01-13") == "2027-01-03", "previous pizzeria appearance in the ten-game rotation")
	check(Schedule.previous_occurrence("cafeteria", "2027-01-04") == "2026-12-31", "previous cafeteria appearance spans the 01-01 rollout")
	check(Schedule.previous_occurrence("cafeteria", "2027-01-14") == "2027-01-04", "cafeteria appearances continue in the ten-game rotation")
	check(Schedule.previous_occurrence("hotel", "2027-01-05") == "2027-01-05", "hotel first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("hotel", "2027-01-15") == "2027-01-05", "hotel appearances continue in the ten-game rotation")
	check(Schedule.previous_occurrence("carwash", "2027-01-06") == "2027-01-06", "carwash first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("carwash", "2027-01-16") == "2027-01-06", "carwash appearances continue in the ten-game rotation")
	check(Schedule.previous_occurrence("bakery", "2027-01-07") == "2027-01-07", "bakery first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("bakery", "2027-01-17") == "2027-01-07", "bakery appearances continue in the ten-game rotation")
	check(Schedule.previous_occurrence("supermarket", "2027-01-08") == "2027-01-08", "supermarket first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("supermarket", "2027-01-18") == "2027-01-08", "supermarket appearances continue in the ten-game rotation")
	check(Schedule.previous_occurrence("carpentry", "2027-01-09") == "2027-01-09", "carpentry first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("carpentry", "2027-01-19") == "2027-01-09", "carpentry appearances continue in the ten-game rotation")
	check(Schedule.previous_occurrence("laundry", "2027-01-10") == "2027-01-10", "laundry first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("laundry", "2027-01-20") == "2027-01-10", "laundry appearances continue into the eleven-game rotation")
	check(Schedule.previous_occurrence("lumber", "2027-01-15") == "2027-01-15", "lumber first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("lumber", "2027-01-26") == "2027-01-15", "lumber appearances continue in the eleven-game rotation")
	check(Schedule.previous_occurrence("gasstation", "2027-01-01") == "2027-01-01", "gasstation first appearance has no earlier occurrence")
	check(Schedule.previous_occurrence("gasstation", "2027-01-11") == "2027-01-01", "gasstation appearances continue in the ten-game rotation")

	var old_start := Time.get_unix_time_from_datetime_string("2026-01-01T00:00:00")
	var seen_old := {}
	var prev_old := ""
	for i in 30:
		var dt_old: String = Time.get_date_string_from_unix_time(old_start + i * 86400)
		var gid_old := Schedule.game_for_date(dt_old)
		check(gid_old == "farm" or gid_old == "pizzeria", "old rotation stays farm/pizzeria (%s)" % dt_old)
		check(gid_old != prev_old, "old rotation alternates (%s)" % dt_old)
		seen_old[gid_old] = true
		prev_old = gid_old
	check(seen_old.has("farm") and seen_old.has("pizzeria"), "old rotation covers both original games")

	var four_start := Time.get_unix_time_from_datetime_string("2026-12-31T00:00:00")
	var four_cycle := ["farm", "pizzeria", "cafeteria", "hotel"]
	var dt_four: String = Time.get_date_string_from_unix_time(four_start)
	check(Schedule.game_for_date(dt_four) == four_cycle[2], "four-game segment intact on 2026-12-31")

	var new_start := Time.get_unix_time_from_datetime_string("2027-01-01T00:00:00")
	var cycle := ["farm", "pizzeria", "cafeteria", "hotel", "carwash", "bakery", "supermarket", "carpentry", "laundry", "gasstation"]
	var seen_new := {}
	for i in 12:
		var dt_new: String = Time.get_date_string_from_unix_time(new_start + i * 86400)
		var gid_new := Schedule.game_for_date(dt_new)
		check(gid_new == cycle[(9 + i) % 10], "ten-game rotation cycles all games (%s)" % dt_new)
		seen_new[gid_new] = true
	for g in cycle:
		check(seen_new.has(g), "ten-game rotation covers %s" % g)

	var lumber_start := Time.get_unix_time_from_datetime_string("2027-01-14T00:00:00")
	var cycle11 := ["farm", "pizzeria", "cafeteria", "hotel", "carwash", "bakery", "supermarket", "carpentry", "laundry", "gasstation", "lumber"]
	var seen_11 := {}
	for i in 44:
		var dt_11: String = Time.get_date_string_from_unix_time(lumber_start + i * 86400)
		var gid_11 := Schedule.game_for_date(dt_11)
		check(gid_11 == cycle11[(9 + i) % 11], "eleven-game rotation cycles all games (%s)" % dt_11)
		seen_11[gid_11] = true
	for g in cycle11:
		check(seen_11.has(g), "eleven-game rotation covers %s" % g)

	print("== seeds ==")
	check(Daily.for_date("farm", "2026-12-28") == 1903674646, "farm locked seed unchanged")
	check(Daily.for_date("pizzeria", "2026-12-28") == 367762718, "pizzeria locked seed unchanged")
	check(Daily.for_date("cafeteria", "2026-12-28") == 2132891572, "cafeteria locked seed unchanged")
	check(Daily.for_date("hotel", "2026-12-28") == 1983233772, "hotel locked seed unchanged")
	check(Daily.for_date("carwash", "2026-12-28") == 270473913, "carwash locked seed unchanged")
	check(Daily.for_date("bakery", "2026-12-28") == 266878158, "bakery locked seed unchanged")
	check(Daily.for_date("supermarket", "2026-12-28") == 1081763235, "supermarket locked seed unchanged")
	check(Daily.for_date("carpentry", "2026-12-28") == 1435882696, "carpentry locked seed unchanged")
	check(Daily.for_date("laundry", "2026-12-28") == 2022554255, "laundry locked seed unchanged")
	check(Daily.for_date("lumber", "2026-12-28") == 1994730455, "lumber locked seed unchanged")
	check(Daily.for_date("gasstation", "2026-12-28") == 1250668205, "gasstation locked seed unchanged")
	for gid in Registry.ids():
		for dt in ["2026-12-28", "2026-12-29", "2027-01-01"]:
			check(Daily.for_date(gid, dt) == Daily.for_date(gid, dt), "%s seed stable (%s)" % [gid, dt])

	print("\n%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
