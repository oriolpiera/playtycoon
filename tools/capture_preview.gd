extends Node
## Dev tool: render the game board to a PNG for visual QA.
## Usage: godot --path . tools/capture_preview.tscn -- --date 2026-12-28 --out /tmp/opencode/preview.png

const Daily := preload("res://core/daily_seed.gd")


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := "/tmp/opencode/bolt_preview.png"
	var date_string := Daily.today_string()
	var seed_value := -1
	var difficulty := 3
	var show_home := false
	var show_empire := false
	var show_win := false
	var show_menu := false
	var game_id := "farm"
	var i := 0
	while i < args.size():
		var a: String = args[i]
		if a == "--menu":
			show_menu = true
			i += 1
		elif a == "--game" and i + 1 < args.size():
			game_id = args[i + 1]
			i += 2
		elif a == "--home":
			show_home = true
			i += 1
		elif a == "--empire":
			show_empire = true
			i += 1
		elif a == "--win":
			show_win = true
			i += 1
		elif a == "--out" and i + 1 < args.size():
			out_path = args[i + 1]
			i += 2
		elif a == "--date" and i + 1 < args.size():
			date_string = args[i + 1]
			i += 2
		elif a == "--seed" and i + 1 < args.size():
			seed_value = int(args[i + 1])
			i += 2
		elif a == "--difficulty" and i + 1 < args.size():
			difficulty = int(args[i + 1])
			i += 2
		else:
			i += 1

	SaveManager.save_path = "user://preview_progress.json"
	GameSession.game_id = game_id
	GameSession.mode = "daily"
	GameSession.date_string = date_string
	if seed_value >= 0:
		GameSession.mode = "practice"
		GameSession.seed_value = seed_value
		GameSession.difficulty = difficulty
	var scene_path := "res://scenes/home.tscn" if show_home else str(GameRegistry.scene_path(game_id))
	if show_empire:
		scene_path = "res://scenes/empire_map.tscn"
	var game: Node = load(scene_path).instantiate()
	add_child(game)
	await get_tree().create_timer(0.5).timeout
	if show_menu:
		for c in game.get_children():
			var s = c.get_script()
			if s != null and str(s.resource_path).ends_with("hamburger_menu.gd"):
				c.call("open_drawer")
				break
		await get_tree().create_timer(0.35).timeout
	if show_win:
		if game.has_method("_finish"):
			game.call("_finish")
		elif game.has_method("_win"):
			game.set("taps", 12)
			game.call("_win")
		await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(out_path)
	print("saved %s err=%d" % [out_path, err])
	get_tree().quit()
