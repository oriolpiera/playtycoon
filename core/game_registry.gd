class_name GameRegistry
extends RefCounted
## Catalogue of playable games: ids, display titles, scenes, practice difficulty,
## and per-game difficulty limits read from data/<game_id>/difficulty.json.

const GAMES := {
	"farm": {
		"title": "FARM TYCOON",
		"scene": "res://games/farm/farm_game.tscn",
		"image": "res://assets/game_cards/farm.png",
		"practice_difficulty": 3,
	},
	"pizzeria": {
		"title": "PIZZA TYCOON",
		"scene": "res://games/pizzeria/pizzeria_game.tscn",
		"image": "res://assets/game_cards/pizzeria.png",
		"practice_difficulty": 3,
	},
	"cafeteria": {
		"title": "CAFETERIA TYCOON",
		"scene": "res://games/cafeteria/cafeteria_game.tscn",
		"image": "res://assets/game_cards/cafeteria.png",
		"practice_difficulty": 3,
	},
	"carpentry": {
		"title": "CARPENTRY TYCOON",
		"scene": "res://games/carpentry/carpentry_game.tscn",
		"image": "res://assets/game_cards/carpentry.png",
		"practice_difficulty": 3,
	},
	"gasstation": {
		"title": "GAS STATION TYCOON",
		"scene": "res://games/gasstation/gasstation_game.tscn",
		"image": "res://assets/game_cards/gasstation.png",
		"practice_difficulty": 3,
	},
	"laundry": {
		"title": "LAUNDRY TYCOON",
		"scene": "res://games/laundry/laundry_game.tscn",
		"image": "res://assets/game_cards/laundry.png",
		"practice_difficulty": 3,
	},
	"hotel": {
		"title": "HOTEL TYCOON",
		"scene": "res://games/hotel/hotel_game.tscn",
		"image": "res://assets/game_cards/hotel.png",
		"practice_difficulty": 3,
	},
	"carwash": {
		"title": "CAR WASH TYCOON",
		"scene": "res://games/carwash/carwash_game.tscn",
		"image": "res://assets/game_cards/carwash.png",
		"practice_difficulty": 3,
	},
	"bakery": {
		"title": "BAKERY TYCOON",
		"scene": "res://games/bakery/bakery_game.tscn",
		"image": "res://assets/game_cards/bakery.png",
		"practice_difficulty": 3,
	},
	"supermarket": {
		"title": "SUPERMARKET TYCOON",
		"scene": "res://games/supermarket/supermarket_game.tscn",
		"image": "res://assets/game_cards/supermarket.png",
		"practice_difficulty": 3,
	},
	"lumber": {
		"title": "LUMBER TYCOON",
		"scene": "res://games/lumber/lumber_game.tscn",
		"image": "res://assets/game_cards/lumber.png",
		"practice_difficulty": 3,
	},
}

static var _configs: Dictionary = {}


static func _config_for(game_id: String) -> Dictionary:
	if _configs.has(game_id):
		return _configs[game_id]
	var path := "res://data/%s/difficulty.json" % game_id
	var cfg: Dictionary = {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				cfg = parsed
	_configs[game_id] = cfg
	return cfg


static func ids() -> Array:
	var out: Array = GAMES.keys()
	out.sort()
	return out


static func has_game(game_id: String) -> bool:
	return GAMES.has(game_id)


static func get_game(game_id: String) -> Dictionary:
	return GAMES.get(game_id, {})


static func scene_path(game_id: String) -> String:
	return str(GAMES.get(game_id, {}).get("scene", ""))


static func image_path(game_id: String) -> String:
	var path := str(GAMES.get(game_id, {}).get("image", ""))
	if path == "" or not ResourceLoader.exists(path):
		return ""
	return path


static func title(game_id: String) -> String:
	return str(GAMES.get(game_id, {}).get("title", game_id))


static func practice_difficulty(game_id: String) -> int:
	return int(GAMES.get(game_id, {}).get("practice_difficulty", 1))


static func max_difficulty(game_id: String) -> int:
	var cfg := _config_for(game_id)
	return maxi(1, int(cfg.get("max_difficulty", 1)))


static func daily_difficulty(game_id: String) -> int:
	var cfg := _config_for(game_id)
	return clampi(int(cfg.get("daily_difficulty", 1)), 1, max_difficulty(game_id))


## level_override == 0 means "use the game's defaults" (daily or practice).
## Any override is clamped to the game's max difficulty.
static func resolve_difficulty(game_id: String, mode: String, level_override: int) -> int:
	var mx := max_difficulty(game_id)
	if level_override > 0:
		return clampi(level_override, 1, mx)
	if mode == "daily":
		return daily_difficulty(game_id)
	return clampi(practice_difficulty(game_id), 1, mx)


## Highest difficulty across all games (for the global selector).
static func global_max_difficulty() -> int:
	var mx := 1
	for gid in ids():
		mx = maxi(mx, max_difficulty(str(gid)))
	return mx
