class_name DailySeed
extends RefCounted
## Deterministic seed derivation for daily games.
## Same (game_id, date) -> same seed on every device and every run.

const DEFAULT_GAME := "farm"


static func for_date(game_id: String, date_string: String) -> int:
	return int((game_id + ":" + date_string).hash() & 0x7fffffff)


static func today_string() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]
