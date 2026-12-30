extends SceneTree
## Headless tests for the shared core: GameRegistry, DailySchedule, DailySeed.

const Registry := preload("res://core/game_registry.gd")
const Schedule := preload("res://core/daily_schedule.gd")
const Daily := preload("res://core/daily_seed.gd")
const TITLES := {"cafeteria": "CAFETERIA TYCOON", "farm": "FARM TYCOON", "pizzeria": "PIZZA TYCOON"}

var _failures := 0
var _checks := 0


func _initialize() -> void:
	print("== registry ==")
	check(Registry.ids() == ["cafeteria", "farm", "pizzeria"], "registry ids")
	for gid in ["cafeteria", "farm", "pizzeria"]:
		check(Registry.has_game(gid), "has_game %s" % gid)
	check(not Registry.has_game("nope"), "has_game false for unknown")
	for gid in Registry.ids():
		check(ResourceLoader.exists(Registry.scene_path(gid)), "scene exists for %s" % gid)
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
	var start := Time.get_unix_time_from_datetime_string("2026-01-01T00:00:00")
	var seen := {}
	var prev := ""
	for i in 30:
		var dt: String = Time.get_date_string_from_unix_time(start + i * 86400)
		var gid := Schedule.game_for_date(dt)
		check(gid in ["farm", "pizzeria", "cafeteria"], "schedule returns a registered game (%s)" % dt)
		check(gid != prev, "schedule alternates games (%s)" % dt)
		seen[gid] = true
		prev = gid
	check(seen.has("farm") and seen.has("pizzeria") and seen.has("cafeteria"), "schedule rotation covers all games")
	# Known date assignments from the rotation ["farm", "pizzeria", "cafeteria"].
	check(Schedule.game_for_date("2026-12-28") == "pizzeria", "2026-12-28 is pizzeria")
	check(Schedule.game_for_date("2026-12-29") == "cafeteria", "2026-12-29 is cafeteria")
	check(Schedule.game_for_date("2026-12-30") == "farm", "2026-12-30 is farm")
	check(Schedule.game_for_date("2026-12-31") == "pizzeria", "2026-12-31 is pizzeria")
	check(Schedule.game_for_date("2027-01-01") == "cafeteria", "2027-01-01 is cafeteria")
	check(Schedule.previous_occurrence("farm", "2027-01-01") == "2026-12-30", "previous farm appearance")

	print("== seeds ==")
	check(Daily.for_date("farm", "2026-12-28") == 1903674646, "farm locked seed unchanged")
	check(Daily.for_date("pizzeria", "2026-12-28") == 367762718, "pizzeria locked seed unchanged")
	check(Daily.for_date("cafeteria", "2026-12-28") == 2132891572, "cafeteria locked seed unchanged")
	for gid in ["farm", "pizzeria", "cafeteria"]:
		for dt in ["2026-12-28", "2026-12-29", "2027-01-01"]:
			check(Daily.for_date(gid, dt) == Daily.for_date(gid, dt), "%s seed stable (%s)" % [gid, dt])

	print("\n%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
