extends Node
## Local persistence: per-game daily results + streak + practice best.
## Autoload: SaveManager.
## Storage shape (v3):
##   { "version": 3, "games": { "<game_id>": { ...game entry... } }, "empire": { ... } }

const SAVE_PATH := "user://progress.json"
const MAX_RESULTS := 30
const Schedule := preload("res://core/daily_schedule.gd")


var data: Dictionary = {}
## Overridable so tests never touch the real save file.
var save_path := SAVE_PATH


func _ready() -> void:
	load_data()


func _default_data() -> Dictionary:
	return {"version": 3, "games": {}, "empire": {}, "settings": {"difficulty": 0}}


func _default_game() -> Dictionary:
	return {
		"last_played_date": "",
		"current_streak": 0,
		"best_streak": 0,
		"results": {},
		"practice_best_time_ms": 0,
	}


func _entry(game_id: String, create: bool = true) -> Dictionary:
	var games: Dictionary = data["games"]
	if not games.has(game_id):
		if not create:
			return {}
		games[game_id] = _default_game()
	return games[game_id]


func load_data() -> void:
	data = _default_data()
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	var p: Dictionary = parsed
	if p.get("games") is Dictionary:
		# v2+
		data["games"] = p["games"]
		if p.get("empire") is Dictionary:
			data["empire"] = p["empire"]
		if p.get("settings") is Dictionary:
			var st: Dictionary = p["settings"]
			if st.has("difficulty"):
				data["settings"]["difficulty"] = clampi(int(st["difficulty"]), 0, 9)
		return
	if p.get("daily") is Dictionary:
		# migrate v1 (single-game, bolt_sort only)
		var d: Dictionary = p["daily"]
		var entry := _default_game()
		for key in ["last_played_date", "current_streak", "best_streak", "results"]:
			if d.has(key):
				entry[key] = d[key]
		if p.has("practice_best_time_ms"):
			entry["practice_best_time_ms"] = int(p["practice_best_time_ms"])
		data["games"]["bolt_sort"] = entry


func save_data() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))


## 0 = use each game's default difficulty; 1..N = global override.
func get_difficulty_override() -> int:
	return int((data["settings"] as Dictionary).get("difficulty", 0))


func set_difficulty_override(level: int) -> void:
	data["settings"]["difficulty"] = clampi(level, 0, 9)
	save_data()


func _day_number(date_string: String) -> int:
	var unix := Time.get_unix_time_from_datetime_string(date_string + "T00:00:00")
	return int(floor(unix / 86400.0))


func is_daily_done(game_id: String, date_string: String) -> bool:
	var e := _entry(game_id, false)
	if e.is_empty():
		return false
	return (e["results"] as Dictionary).has(date_string)


func get_daily_result(game_id: String, date_string: String) -> Dictionary:
	var e := _entry(game_id, false)
	if e.is_empty():
		return {}
	return (e["results"] as Dictionary).get(date_string, {})


func current_streak(game_id: String, date_string: String) -> int:
	var e := _entry(game_id, false)
	if e.is_empty():
		return 0
	var last: String = str(e["last_played_date"])
	if last == "":
		return 0
	if last == date_string or last == Schedule.previous_occurrence(game_id, date_string):
		return int(e["current_streak"])
	return 0


func best_streak(game_id: String) -> int:
	var e := _entry(game_id, false)
	if e.is_empty():
		return 0
	return int(e["best_streak"])


## Records a daily win. `result` holds arbitrary per-game stats (e.g. time_ms, taps, par).
## Returns { streak, new_streak, new_best }.
func record_daily_win(game_id: String, date_string: String, result: Dictionary) -> Dictionary:
	var e := _entry(game_id)
	var results: Dictionary = e["results"]
	var already := results.has(date_string)
	var new_streak := false
	var new_best := false
	if already:
		var prev: Dictionary = results[date_string]
		if int(result.get("time_ms", 0)) < int(prev.get("time_ms", 0)):
			results[date_string] = result.duplicate()
			save_data()
	else:
		var last: String = str(e["last_played_date"])
		var streak := 1
		if last != "" and last == Schedule.previous_occurrence(game_id, date_string):
			streak = int(e["current_streak"]) + 1
		elif last == date_string:
			streak = int(e["current_streak"])
		e["current_streak"] = streak
		e["last_played_date"] = date_string
		if streak > int(e["best_streak"]):
			e["best_streak"] = streak
			new_best = true
		new_streak = true
		results[date_string] = result.duplicate()
		_prune_results(results)
		save_data()
	return {
		"streak": int(e["current_streak"]),
		"new_streak": new_streak,
		"new_best": new_best,
	}


## Returns true if this run is a new practice best.
func record_practice(game_id: String, time_ms: int) -> bool:
	var e := _entry(game_id)
	var best := int(e["practice_best_time_ms"])
	if best == 0 or time_ms < best:
		e["practice_best_time_ms"] = time_ms
		save_data()
		return true
	return false


func practice_best_time_ms(game_id: String) -> int:
	var e := _entry(game_id, false)
	if e.is_empty():
		return 0
	return int(e["practice_best_time_ms"])


func _prune_results(results: Dictionary) -> void:
	if results.size() <= MAX_RESULTS:
		return
	var dates: Array = results.keys()
	dates.sort()
	while dates.size() > MAX_RESULTS:
		var oldest = dates.pop_front()
		results.erase(oldest)
