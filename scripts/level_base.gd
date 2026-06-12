class_name LevelBase
extends Node2D
## Builds a whole level from an ASCII map file (levels/levelN.txt) at runtime:
## tilemaps, parallax background, enemies, boxes, flagpole, Linny, Tom, HUD.
##
## Map legend:
##   #  ground (top edge auto-detected)     X  solid block
##   -  one-way platform                    B  breakable (HANGRY-destructible)
##   a  decor A          e  decor B         ^  hazard (spill / spikes)
##   ?  box: giraffe     L  box: lizard     !  box: HANGRY MODE
##   P  player spawn     F  flagpole+ham    T  Tom (waiting)
##   C  checkpoint       G  boss gate (opens when boss falls)
##   d  drunk bro   b  bouncer   v  virus blob   h  TP hoarder   r  rat
##   g  pigeon      j  jogger    x  taxi spawner U  UES OLD LADY (boss)

const TILE := 16
const T_GROUND_TOP := 0
const T_GROUND_FILL := 1
const T_PLATFORM := 2
const T_BREAKABLE := 3
const T_DECOR_A := 4
const T_DECOR_B := 5
const T_BLOCK := 7

var level_index := 1
var cfg: Dictionary
var kill_y := 500.0
var spawn_point := Vector2(40, 300)

var player: Player
var tom: TomFollower
var tom_waiting: TomFollower
var boss: UesOldLady
var hud: Hud

var _ground: TileMapLayer
var _breakable: TileMapLayer
var _decor: TileMapLayer
var _gates: Array[StaticBody2D] = []
var _width_px := 0
var _height_px := 0
var _ending := false


func _ready() -> void:
	cfg = SceneRouter.LEVELS[level_index - 1]
	_build_background()
	_build_map()
	_spawn_player()
	if boss != null:
		boss.defeated.connect(_open_gates)
	hud = Hud.new()
	hud.bind_player(player)
	add_child(hud)


# --- Construction ---

func _build_background() -> void:
	var pb := ParallaxBackground.new()
	pb.add_child(_parallax_layer(cfg.bg, 0.35))
	if cfg.get("bg_near", "") != "":
		pb.add_child(_parallax_layer(cfg.bg_near, 0.6))
	add_child(pb)


func _parallax_layer(tex_path: String, x_scale: float) -> ParallaxLayer:
	var layer := ParallaxLayer.new()
	layer.motion_scale = Vector2(x_scale, 0.95)
	layer.motion_mirroring = Vector2(640, 0)
	var sp := Sprite2D.new()
	sp.texture = SpriteLib.tex(tex_path)
	sp.centered = false
	layer.add_child(sp)
	return layer


func _make_tileset(layer_bits: int) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, layer_bits)
	ts.set_physics_layer_collision_mask(0, 0)
	var src := TileSetAtlasSource.new()
	src.texture = SpriteLib.tex(cfg.tileset)
	src.texture_region_size = Vector2i(TILE, TILE)
	# The source must be added to the TileSet before tile data can see its
	# physics layers.
	ts.add_source(src, 0)
	for i in 8:
		src.create_tile(Vector2i(i, 0))
	var full := PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
	for i: int in [T_GROUND_TOP, T_GROUND_FILL, T_BREAKABLE, T_BLOCK]:
		var td := src.get_tile_data(Vector2i(i, 0), 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, full)
	var plat := src.get_tile_data(Vector2i(T_PLATFORM, 0), 0)
	plat.add_collision_polygon(0)
	plat.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, -4), Vector2(-8, -4)]))
	plat.set_collision_polygon_one_way(0, 0, true)
	return ts


func _build_map() -> void:
	var text := FileAccess.get_file_as_string(cfg.data)
	var lines: Array[String] = []
	for line in text.split("\n"):
		if line.begins_with(";"):
			continue
		lines.append(line)
	while not lines.is_empty() and lines[-1].strip_edges() == "":
		lines.pop_back()

	_decor = TileMapLayer.new()
	_decor.tile_set = _make_tileset(0)
	add_child(_decor)
	_ground = TileMapLayer.new()
	_ground.tile_set = _make_tileset(1)
	add_child(_ground)
	_breakable = TileMapLayer.new()
	_breakable.tile_set = _make_tileset(16)
	add_child(_breakable)

	var height := lines.size()
	var width := 0
	for y in height:
		width = maxi(width, lines[y].length())
		var line := lines[y]
		for x in line.length():
			var ch := line[x]
			var cell := Vector2i(x, y)
			var center := Vector2(x * TILE + 8, y * TILE + 8)
			var feet := Vector2(x * TILE + 8, (y + 1) * TILE)
			match ch:
				"#":
					var above := lines[y - 1][x] if y > 0 and x < lines[y - 1].length() else " "
					var tile := T_GROUND_FILL if above == "#" or above == "X" else T_GROUND_TOP
					_ground.set_cell(cell, 0, Vector2i(tile, 0))
				"X":
					_ground.set_cell(cell, 0, Vector2i(T_BLOCK, 0))
				"-":
					_ground.set_cell(cell, 0, Vector2i(T_PLATFORM, 0))
				"B":
					_breakable.set_cell(cell, 0, Vector2i(T_BREAKABLE, 0))
				"a":
					_decor.set_cell(cell, 0, Vector2i(T_DECOR_A, 0))
				"e":
					_decor.set_cell(cell, 0, Vector2i(T_DECOR_B, 0))
				"^":
					var hz := Hazard.new()
					hz.custom_tex = cfg.hazard_tex
					hz.tileset_tex = cfg.tileset
					hz.position = center
					add_child(hz)
				"?", "L", "!":
					var box := PowerupBox.new()
					box.contents = {"?": "giraffe", "L": "lizard", "!": "hangry"}[ch]
					box.position = center
					add_child(box)
				"P":
					spawn_point = feet
				"F":
					var pole := Flagpole.new()
					pole.position = feet
					add_child(pole)
				"T":
					tom_waiting = TomFollower.new()
					tom_waiting.mode = TomFollower.Mode.WAIT
					tom_waiting.position = feet
					add_child(tom_waiting)
				"C":
					var cp := Checkpoint.new()
					cp.position = feet
					add_child(cp)
				"G":
					_add_gate(cell)
				"d":
					_add_enemy(DrunkBro.new(), feet)
				"b":
					_add_enemy(Bouncer.new(), feet)
				"v":
					_add_enemy(VirusBlob.new(), center)
				"h":
					_add_enemy(TPHoarder.new(), feet)
				"r":
					_add_enemy(Rat.new(), feet)
				"g":
					_add_enemy(Pigeon.new(), center)
				"j":
					_add_enemy(Jogger.new(), feet)
				"x":
					var spawner := TaxiSpawner.new()
					spawner.position = feet
					add_child(spawner)
				"U":
					boss = UesOldLady.new()
					_add_enemy(boss, feet)

	_width_px = width * TILE
	_height_px = height * TILE
	kill_y = _height_px + 24.0


func _add_enemy(enemy: EnemyBase, pos: Vector2) -> void:
	enemy.position = pos
	add_child(enemy)


func _add_gate(cell: Vector2i) -> void:
	var gate := StaticBody2D.new()
	gate.collision_layer = 1
	gate.collision_mask = 0
	var sp := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = SpriteLib.tex(cfg.tileset)
	at.region = Rect2(T_BLOCK * TILE, 0, TILE, TILE)
	sp.texture = at
	gate.add_child(sp)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(TILE, TILE)
	cs.shape = rect
	gate.add_child(cs)
	gate.position = Vector2(cell.x * TILE + 8, cell.y * TILE + 8)
	add_child(gate)
	_gates.append(gate)


func _open_gates() -> void:
	for gate in _gates:
		var tw := gate.create_tween()
		tw.tween_property(gate, "modulate:a", 0.0, 0.5)
		tw.tween_callback(gate.queue_free)
	_gates.clear()
	GameState.add_score(1000)


func _spawn_player() -> void:
	player = Player.new()
	player.level = self
	if GameState.checkpoint_level == level_index:
		player.position = GameState.checkpoint_pos
	else:
		player.position = spawn_point
	add_child(player)
	player.cam.limit_left = 0
	player.cam.limit_right = maxi(_width_px, 640)
	player.cam.limit_top = _height_px - 400
	player.cam.limit_bottom = _height_px
	player.cam.reset_smoothing()
	player.death_finished.connect(_on_player_died)
	if cfg.tom_follows:
		tom = TomFollower.new()
		tom.mode = TomFollower.Mode.FOLLOW
		tom.target = player
		tom.position = player.position + Vector2(-18, 0)
		add_child(tom)


func _on_player_died() -> void:
	SceneRouter.player_died()


# --- HANGRY MODE terrain destruction ---

## Erases breakable tiles in a 5x5-cell box around `world_pos`, with debris.
func smash_around(world_pos: Vector2) -> void:
	var center := _breakable.local_to_map(_breakable.to_local(world_pos))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var cell := center + Vector2i(dx, dy)
			if _breakable.get_cell_source_id(cell) != -1:
				_breakable.erase_cell(cell)
				GameState.add_score(10)
				_debris(Vector2(cell.x * TILE + 8, cell.y * TILE + 8))


## Erases the single breakable tile under `world_pos` (giraffe kick).
func kick_smash(world_pos: Vector2) -> void:
	var cell := _breakable.local_to_map(_breakable.to_local(world_pos))
	if _breakable.get_cell_source_id(cell) == -1:
		return
	_breakable.erase_cell(cell)
	GameState.add_score(10)
	_debris(Vector2(cell.x * TILE + 8, cell.y * TILE + 8))


func _debris(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 6
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.5
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 120.0
	p.gravity = Vector2(0, 400)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.0
	p.color = Color("94b0c2")
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


# --- Level end: flagpole slide, ham claiming, and (chapter 3) the proposal ---

func start_flag_sequence(pole: Flagpole, p: Player) -> void:
	if _ending:
		return
	_ending = true
	GameState.clear_checkpoint()
	_run_outro(pole, p)


func _run_outro(pole: Flagpole, p: Player) -> void:
	p.state = Player.State.FLAG
	p.velocity = Vector2.ZERO
	p.hangry = false
	p.sprite.modulate = Color.WHITE
	p.global_position.x = pole.global_position.x - 7.0
	p.sprite.flip_h = false
	var base_y := pole.global_position.y
	var grab_height := clampf(base_y - p.global_position.y, 0.0, Flagpole.POLE_HEIGHT)
	GameState.add_score(int(grab_height) * 5)

	var slide_time := maxf(0.4, (base_y - p.global_position.y) / 90.0)
	var tw := create_tween()
	tw.tween_property(p, "global_position:y", base_y, slide_time)
	tw.parallel().tween_property(pole.ham, "position:y", -14.0, slide_time)
	await tw.finished

	# The ham is claimed.
	pole.ham.visible = false
	var ham := Sprite2D.new()
	ham.texture = SpriteLib.tex("res://assets/sprites/ham.png")
	ham.position = Vector2(0, -32)
	p.add_child(ham)
	GameState.add_score(500)
	await get_tree().create_timer(0.35).timeout

	# Walk off toward Tom if he's waiting, otherwise just off a short way.
	p.state = Player.State.CUTSCENE
	p.cutscene_walk = 60.0
	var target_x := p.global_position.x + 48.0
	if tom_waiting != null:
		target_x = tom_waiting.global_position.x - 14.0
	var safety := 300
	while p.global_position.x < target_x and safety > 0:
		safety -= 1
		await get_tree().physics_frame
	p.cutscene_walk = 0.0
	p.velocity.x = 0.0

	if tom_waiting != null:
		if level_index == 3:
			tom_waiting.kneel()
			_burst_hearts(tom_waiting.global_position + Vector2(-7, -20), 7)
			await get_tree().create_timer(2.4).timeout
		else:
			_burst_hearts(p.global_position + Vector2(7, -20), 3)
			await get_tree().create_timer(1.4).timeout
	elif tom != null:
		_burst_hearts(p.global_position + Vector2(-10, -20), 3)
		await get_tree().create_timer(1.2).timeout
	else:
		await get_tree().create_timer(0.6).timeout

	SceneRouter.level_completed()


func _burst_hearts(pos: Vector2, count: int) -> void:
	for i in count:
		var heart := Sprite2D.new()
		heart.texture = SpriteLib.tex("res://assets/sprites/heart.png")
		heart.position = pos + Vector2(randf_range(-10, 10), randf_range(-6, 0))
		add_child(heart)
		var tw := create_tween()
		tw.tween_interval(i * 0.18)
		tw.tween_property(heart, "position:y", heart.position.y - 28.0, 0.9)
		tw.parallel().tween_property(heart, "modulate:a", 0.0, 0.9)
		tw.tween_callback(heart.queue_free)
