extends Node
## In-memory launch parameters for the next game scene.
## Set by the home screen / overlays, read by the game controller.

var game_id := "farm"
var mode := "daily"        # "daily" | "practice"
var date_string := ""
var seed_value := 0
var difficulty := 0        # 0 -> controller uses its default/daily difficulty
