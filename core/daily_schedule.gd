class_name DailySchedule
extends RefCounted
## Maps a date to the game that is "today's daily".
## Simple and deterministic: rotate the configured list by day number,
## with optional per-date overrides in data/schedule.json.

const CONFIG_PATH := "res://data/schedule.json"
static var _config: Dictionary = {}


static func _load() -> Dictionary:
	if _config.is_empty():
		var loaded: Dictionary = {}
		if FileAccess.file_exists(CONFIG_PATH):
			var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
			if f != null:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				if parsed is Dictionary:
					loaded = parsed
		if loaded.is_empty():
			loaded = {"rotation": ["farm"], "overrides": {}}
		_config = loaded
	return _config


static func _day_number(date_string: String) -> int:
	return int(floor(Time.get_unix_time_from_datetime_string(date_string + "T00:00:00") / 86400.0))


static func game_for_date(date_string: String) -> String:
	var cfg := _load()
	var overrides: Variant = cfg.get("overrides", {})
	if overrides is Dictionary and (overrides as Dictionary).has(date_string):
		var ov := str((overrides as Dictionary)[date_string])
		if GameRegistry.has_game(ov):
			return ov
	var rotation := _rotation_for(cfg, date_string)
	var valid: Array = []
	for g in rotation:
		if GameRegistry.has_game(str(g)):
			valid.append(str(g))
	if valid.is_empty():
		return DailySeed.DEFAULT_GAME
	var day := _day_number(date_string)
	return str(valid[posmod(day, valid.size())])


## Rotation active on `date_string`. `rotations` is a date-stamped history of
## rotations (each `{from, games}`); the latest segment whose `from` is on or
## before the date wins. Falls back to the single `rotation` list.
static func _rotation_for(cfg: Dictionary, date_string: String) -> Array:
	var segments: Variant = cfg.get("rotations", [])
	if segments is Array and not (segments as Array).is_empty():
		var chosen: Array = []
		var chosen_from := ""
		for seg in segments:
			if not (seg is Dictionary):
				continue
			var from := str((seg as Dictionary).get("from", ""))
			if from <= date_string and from >= chosen_from:
				var games: Variant = (seg as Dictionary).get("games", [])
				if games is Array:
					chosen = games
					chosen_from = from
		if not chosen.is_empty():
			return chosen
	return cfg.get("rotation", ["farm"])


## Latest date strictly before `date_string` on which `game_id` was scheduled.
## Falls back to `date_string` when the schedule never offers the game.
static func previous_occurrence(game_id: String, date_string: String) -> String:
	var day := _day_number(date_string)
	for back in range(1, 367):
		var candidate := Time.get_date_string_from_unix_time((day - back) * 86400)
		if game_for_date(candidate) == game_id:
			return candidate
	return date_string
