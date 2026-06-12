extends Node
## Owns the flow of the game: which level is on screen, title cards,
## interstitial text screens ("SO WHAT ARE WE"), game over, and pause.
## Registered as the "SceneRouter" autoload.

const LEVELS: Array[Dictionary] = [
	{
		"title": "CHAPTER 1\n\nthe day it all changed….",
		"data": "res://levels/level1.txt",
		"tileset": "res://assets/sprites/tileset_bar.png",
		"bg": "res://assets/sprites/bg_bar.png",
		"bg_near": "res://assets/sprites/bg_bar_near.png",
		"tom_follows": false,
		"hazard_tex": "res://assets/sprites/hazard_spill.png",
		"outro": ["SO WHAT ARE WE"],
	},
	{
		"title": "CHAPTER 2\n\nSurviving COVID-19",
		"data": "res://levels/level2.txt",
		"tileset": "res://assets/sprites/tileset_covid.png",
		"bg": "res://assets/sprites/bg_covid.png",
		"bg_near": "res://assets/sprites/bg_covid_near.png",
		"tom_follows": true,
		"hazard_tex": "",
		"outro": [],
	},
	{
		"title": "CHAPTER 3\n\nthe King and (new) Queen of Queens",
		"data": "res://levels/level3.txt",
		"tileset": "res://assets/sprites/tileset_queens.png",
		"bg": "res://assets/sprites/bg_queens.png",
		"bg_near": "res://assets/sprites/bg_queens_near.png",
		"tom_follows": false,
		"hazard_tex": "",
		"outro": ["SHE SAID YES", "THE END\n\n(for now….)"],
	},
]

var current: Node = null
var smoke_started := false
var _pause_layer: CanvasLayer = null
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and current is LevelBase and not _busy:
		_toggle_pause()


func start_level(index: int) -> void:
	if _busy:
		return
	_busy = true
	GameState.current_level = index
	GameState.form = GameState.Form.NONE
	await _show_card(LEVELS[index - 1].title, 2.2, false)
	var level := LevelBase.new()
	level.level_index = index
	_swap(level)
	_busy = false


func goto_menu() -> void:
	_swap(load("res://scenes/main_menu.tscn").instantiate())


## Called by the level once the end sequence (flagpole ham / proposal) finishes.
func level_completed() -> void:
	if _busy:
		return
	_busy = true
	var index := GameState.current_level
	GameState.unlock_level(index + 1)
	for line: String in LEVELS[index - 1].outro:
		await _show_card(line, 0.0, true)
	_busy = false
	if index < LEVELS.size():
		start_level(index + 1)
	else:
		goto_menu()


## Called by the level when Linny dies and her death animation has finished.
func player_died() -> void:
	if _busy:
		return
	_busy = true
	if GameState.lose_life():
		await _show_card("GAME OVER", 0.0, true)
		GameState.reset_run()
		_busy = false
		goto_menu()
	else:
		_busy = false
		start_level(GameState.current_level)


func _swap(node: Node) -> void:
	if current == null:
		current = get_tree().current_scene
	if is_instance_valid(current):
		current.queue_free()
	current = node
	get_tree().root.add_child.call_deferred(node)


## Headless smoke test: boot every level for a few seconds, then quit.
## Run with: godot --headless --path . -- --smoke
func run_smoke() -> void:
	smoke_started = true
	var tree := get_tree()
	for i in range(1, LEVELS.size() + 1):
		print("SMOKE: starting level %d" % i)
		GameState.lives = 99  # the bot is not a skilled player
		await start_level(i)
		printerr("SMOKE: level %d loaded" % i)
		await tree.physics_frame
		await tree.physics_frame
		# Drive Linny right with periodic jumps to exercise movement, stomps,
		# boxes, enemies, and (likely) a death/respawn along the way.
		var start_x := -1.0
		var max_x := 0.0
		Input.action_press("move_right")
		for f in 300:
			if f % 30 == 0:
				Input.action_press("jump")
			elif f % 30 == 12:
				Input.action_release("jump")
			await tree.physics_frame
			var level := current as LevelBase
			if level != null and is_instance_valid(level.player):
				var x := level.player.global_position.x
				if start_x < 0.0:
					start_x = x
				max_x = maxf(max_x, x)
			if f % 60 == 0:
				printerr("SMOKE: l%d f%d x=%.0f" % [i, f, max_x])
		Input.action_release("move_right")
		Input.action_release("jump")
		assert(current is LevelBase, "level %d did not stay loaded" % i)
		assert(max_x > start_x + 80.0,
				"level %d: player didn't advance (start %.0f, max %.0f)" % [i, start_x, max_x])
		print("SMOKE: level %d ok — advanced %d px" % [i, int(max_x - start_x)])
	print("SMOKE OK")
	tree.quit(0)


# --- Interstitial cards (black screen, typewriter text) ---

func _show_card(text: String, auto_seconds: float, wait_for_input: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	var black := ColorRect.new()
	black.color = Color("1a1c2c")
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", Color("f4f4f4"))
	label.text = text
	label.visible_ratio = 0.0
	layer.add_child(label)
	get_tree().root.add_child(layer)

	if GameState.smoke_mode:
		await get_tree().process_frame
		layer.queue_free()
		return

	var tw := create_tween()
	tw.tween_property(label, "visible_ratio", 1.0, 0.04 * text.length())
	await tw.finished

	if wait_for_input:
		var prompt := Label.new()
		prompt.text = "press JUMP"
		prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		prompt.position.y -= 40
		prompt.add_theme_color_override("font_color", Color("566c86"))
		layer.add_child(prompt)
		while true:
			await get_tree().process_frame
			prompt.visible = fmod(Time.get_ticks_msec() / 400.0, 2.0) > 1.0
			if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept"):
				break
	else:
		await get_tree().create_timer(auto_seconds).timeout
	layer.queue_free()


# --- Pause ---

func _toggle_pause() -> void:
	var tree := get_tree()
	tree.paused = not tree.paused
	if tree.paused:
		_pause_layer = CanvasLayer.new()
		_pause_layer.layer = 95
		var dim := ColorRect.new()
		dim.color = Color(0.1, 0.11, 0.17, 0.7)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pause_layer.add_child(dim)
		var label := Label.new()
		label.text = "PAUSED\n\nSTART — resume\nSELECT/Q — quit to menu"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.add_theme_font_size_override("font_size", 20)
		_pause_layer.add_child(label)
		tree.root.add_child(_pause_layer)
	else:
		if is_instance_valid(_pause_layer):
			_pause_layer.queue_free()
		_pause_layer = null


func _process(_delta: float) -> void:
	if get_tree().paused and _pause_layer != null:
		if Input.is_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_BACK):
			get_tree().paused = false
			_pause_layer.queue_free()
			_pause_layer = null
			goto_menu()
