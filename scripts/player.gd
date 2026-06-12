class_name Player
extends CharacterBody2D
## Linny Jenkins. Origin is at her feet. Built entirely in code:
## sprite, collision, and camera are created in _ready().

signal death_finished

enum State { MOVE, CLIMB, FLAG, DEAD, CUTSCENE, ZIP }

const WALK_SPEED := 90.0
const RUN_SPEED := 140.0
const ACCEL := 900.0
const FRICTION := 1100.0
const GRAVITY := 800.0
const FALL_MAX := 320.0
const JUMP_VELOCITY := -265.0
const GIRAFFE_JUMP_VELOCITY := -310.0
const JUMP_CUT := 0.45
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const STOMP_BOUNCE := -190.0
const CLIMB_SPEED := 70.0
const WALL_JUMP := Vector2(170.0, -250.0)
const HANGRY_TIME := 8.0
const HANGRY_SPEED_MULT := 1.4
const INVULN_TIME := 1.5
const LIZARD_SPEED_MULT := 1.3
const KICK_TIME := 0.25
const KICK_COOLDOWN := 0.4
const TONGUE_RANGE := 80.0
const TONGUE_COOLDOWN := 0.35
const ZIP_SPEED := 360.0

var state: int = State.MOVE
var form: int = GameState.Form.NONE
var hangry := false
var hangry_left := 0.0
var invuln_left := 0.0
var level: LevelBase = null
## Auto-walk speed while in CUTSCENE state (the flagpole walk-off, the proposal).
var cutscene_walk := 0.0

## Recent positions, oldest first — Tom samples this to trail behind Linny.
var trail: Array[Vector2] = []

var sprite: AnimatedSprite2D
var shape: CollisionShape2D
var cam: Camera2D

var _coyote_left := 0.0
var _buffer_left := 0.0
var _wall_normal := Vector2.ZERO
var _attack_cd := 0.0
var _kick_left := 0.0
var _lick_left := 0.0
var _zip_target := Vector2.ZERO
var _zip_normal := Vector2.ZERO
var _zip_time := 0.0
var _death_reported := false
var _form_frames: Dictionary = {}
var _hangry_frames: SpriteFrames


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 16

	_form_frames = {
		GameState.Form.NONE: SpriteLib.make_frames("res://assets/sprites/linny.png", 16, 24, {
			"idle": {"frames": [0], "fps": 4.0, "loop": true},
			"run": {"frames": [1, 2], "fps": 9.0, "loop": true},
			"jump": {"frames": [3], "fps": 4.0, "loop": true},
			"slide": {"frames": [4], "fps": 4.0, "loop": true},
			"hurt": {"frames": [5], "fps": 4.0, "loop": true},
		}),
		GameState.Form.GIRAFFE: SpriteLib.make_frames("res://assets/sprites/linny_giraffe.png", 16, 40, {
			"idle": {"frames": [0], "fps": 4.0, "loop": true},
			"run": {"frames": [1, 2], "fps": 9.0, "loop": true},
			"jump": {"frames": [3], "fps": 4.0, "loop": true},
			"kick": {"frames": [4], "fps": 4.0, "loop": true},
		}),
		GameState.Form.LIZARD: SpriteLib.make_frames("res://assets/sprites/linny_lizard.png", 24, 16, {
			"idle": {"frames": [0], "fps": 4.0, "loop": true},
			"run": {"frames": [1, 2], "fps": 9.0, "loop": true},
			"jump": {"frames": [3], "fps": 4.0, "loop": true},
			"climb": {"frames": [4, 5], "fps": 7.0, "loop": true},
			"lick": {"frames": [6], "fps": 4.0, "loop": true},
		}),
	}
	_hangry_frames = SpriteLib.make_frames("res://assets/sprites/linny_hangry.png", 16, 24, {
		"idle": {"frames": [0], "fps": 4.0, "loop": true},
		"run": {"frames": [1, 2], "fps": 12.0, "loop": true},
		"jump": {"frames": [3], "fps": 4.0, "loop": true},
	})

	sprite = AnimatedSprite2D.new()
	add_child(sprite)

	shape = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	add_child(shape)

	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.position = Vector2(0, -40)
	add_child(cam)

	set_form(GameState.Form.NONE)


func _physics_process(delta: float) -> void:
	match state:
		State.MOVE:
			_move_state(delta)
		State.CLIMB:
			_climb_state(delta)
		State.CUTSCENE:
			_cutscene_state(delta)
		State.ZIP:
			_zip_state(delta)
		State.DEAD:
			_dead_state(delta)
		State.FLAG:
			pass  # position is driven by the level's flag tween

	_attack_cd -= delta
	_lick_left -= delta

	if invuln_left > 0.0:
		invuln_left -= delta
		sprite.visible = fmod(invuln_left, 0.2) < 0.12
		if invuln_left <= 0.0:
			sprite.visible = true

	if hangry:
		_hangry_tick(delta)

	trail.append(global_position)
	if trail.size() > 90:
		trail.pop_front()

	if level != null and state != State.DEAD and global_position.y > level.kill_y:
		die()

	_update_animation()


# --- States ---

func _move_state(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var top := RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED
	if hangry:
		top *= HANGRY_SPEED_MULT
	if form == GameState.Form.LIZARD:
		top *= LIZARD_SPEED_MULT

	if Input.is_action_just_pressed("attack") and _attack_cd <= 0.0:
		match form:
			GameState.Form.GIRAFFE:
				_start_kick()
			GameState.Form.LIZARD:
				_start_tongue()
		if state != State.MOVE:
			return  # the tongue latched a surface; ZIP takes over
	if _kick_left > 0.0:
		_kick_left -= delta
		if _kick_left > 0.0:
			_kick_hit_check()
	if absf(dir) > 0.01:
		velocity.x = move_toward(velocity.x, dir * top, ACCEL * delta)
		sprite.flip_h = dir < 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	if is_on_floor():
		_coyote_left = COYOTE_TIME
	else:
		_coyote_left -= delta
		velocity.y = minf(velocity.y + GRAVITY * delta, FALL_MAX)

	if Input.is_action_just_pressed("jump"):
		_buffer_left = JUMP_BUFFER
	else:
		_buffer_left -= delta

	if _buffer_left > 0.0 and _coyote_left > 0.0:
		velocity.y = GIRAFFE_JUMP_VELOCITY if form == GameState.Form.GIRAFFE else JUMP_VELOCITY
		_buffer_left = 0.0
		_coyote_left = 0.0

	if velocity.y < 0.0 and Input.is_action_just_released("jump"):
		velocity.y *= JUMP_CUT

	move_and_slide()
	_check_ceiling_bumps()

	# Lizard form: grab walls while airborne and pushing into them.
	if form == GameState.Form.LIZARD and not is_on_floor() and is_on_wall():
		var n := get_wall_normal()
		if absf(dir) > 0.01 and signf(dir) == -signf(n.x):
			state = State.CLIMB
			_wall_normal = n
			velocity = Vector2.ZERO


func _climb_state(delta: float) -> void:
	var v := Input.get_axis("move_up", "move_down")
	velocity = Vector2(-_wall_normal.x * 30.0, v * CLIMB_SPEED)
	sprite.flip_h = _wall_normal.x > 0.0

	if Input.is_action_just_pressed("jump"):
		velocity = Vector2(_wall_normal.x * WALL_JUMP.x, WALL_JUMP.y)
		state = State.MOVE
		move_and_slide()
		return

	move_and_slide()
	if is_on_floor() or not is_on_wall():
		state = State.MOVE
	# Dropping the form while climbing (e.g. hit by a projectile) falls back to MOVE.
	if form != GameState.Form.LIZARD:
		state = State.MOVE


func _cutscene_state(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, FALL_MAX)
	if absf(cutscene_walk) > 0.0:
		velocity.x = cutscene_walk
		sprite.flip_h = cutscene_walk < 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	move_and_slide()


## Lizard tongue-zip: reeling in toward the latched surface point.
func _zip_state(delta: float) -> void:
	_zip_time += delta
	var to := _zip_target - global_position
	velocity = to.normalized() * ZIP_SPEED
	move_and_slide()
	if is_on_wall() and absf(_zip_normal.x) > 0.5 and form == GameState.Form.LIZARD:
		state = State.CLIMB
		_wall_normal = get_wall_normal()
		velocity = Vector2.ZERO
		return
	if to.length() < 10.0 or _zip_time > 0.4 or is_on_floor() or is_on_ceiling():
		state = State.MOVE


# --- Form attacks ---

## Giraffe: a long-legged kick. Hitbox in front for KICK_TIME; launches
## enemies and shatters breakable tiles.
func _start_kick() -> void:
	_kick_left = KICK_TIME
	_attack_cd = KICK_COOLDOWN
	velocity.x += (-1.0 if sprite.flip_h else 1.0) * 30.0
	_kick_hit_check()


func _kick_hit_check() -> void:
	var dir := -1.0 if sprite.flip_h else 1.0
	var center := global_position + Vector2(dir * 16.0, -14.0)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 20)
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = rect
	params.transform = Transform2D(0.0, center)
	params.collision_mask = 4
	for hit in get_world_2d().direct_space_state.intersect_shape(params, 8):
		var col: Object = hit.collider
		if col is EnemyBase and not (col as EnemyBase).dead:
			(col as EnemyBase).attacked(global_position)
	if level != null:
		level.kick_smash(center)
		level.kick_smash(center + Vector2(dir * 14.0, 0.0))


## Lizard: shoot the tongue. Enemies get smacked; solid surfaces get
## latched and Linny zips to them (walls flow straight into a climb).
func _start_tongue() -> void:
	_attack_cd = TONGUE_COOLDOWN
	_lick_left = 0.15
	var dir := Vector2(-1.0 if sprite.flip_h else 1.0, 0.0)
	if Input.is_action_pressed("move_up"):
		var h := Input.get_axis("move_left", "move_right")
		dir = Vector2.UP if absf(h) < 0.1 else Vector2(signf(h), -1.0).normalized()
	var from := global_position + Vector2(0, -8)
	var params := PhysicsRayQueryParameters2D.create(from, from + dir * TONGUE_RANGE, 1 | 4 | 16)
	params.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(params)
	_show_tongue(from, hit.position if not hit.is_empty() else from + dir * TONGUE_RANGE)
	if hit.is_empty():
		return
	var col: Object = hit.collider
	if col is EnemyBase:
		if not (col as EnemyBase).dead:
			(col as EnemyBase).attacked(global_position)
		return
	_zip_target = hit.position + hit.normal * 6.0
	_zip_normal = hit.normal
	_zip_time = 0.0
	velocity = Vector2.ZERO
	state = State.ZIP


func _show_tongue(from: Vector2, to: Vector2) -> void:
	var line := Line2D.new()
	line.width = 2.0
	line.default_color = Color("ef7d57")
	line.add_point(from)
	line.add_point(to)
	line.z_index = 20
	get_parent().add_child(line)
	var tw := line.create_tween()
	tw.tween_method(func(t: float) -> void:
		line.set_point_position(1, from.lerp(to, t)), 1.0, 0.0, 0.12)
	tw.tween_callback(line.queue_free)


func _dead_state(delta: float) -> void:
	velocity.y += GRAVITY * delta
	global_position += velocity * delta
	var floor_limit := level.kill_y + 200.0 if level != null else global_position.y
	if global_position.y > floor_limit and not _death_reported:
		_death_reported = true
		death_finished.emit()


# --- Interactions ---

func _check_ceiling_bumps() -> void:
	if not is_on_ceiling():
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.5 and c.get_collider() is PowerupBox:
			(c.get_collider() as PowerupBox).bump()


## Called by an enemy when Linny lands on its head.
func bounce() -> void:
	velocity.y = JUMP_VELOCITY * 0.9 if Input.is_action_pressed("jump") else STOMP_BOUNCE


func take_damage() -> void:
	if hangry or invuln_left > 0.0:
		return
	if state != State.MOVE and state != State.CLIMB:
		return
	if form != GameState.Form.NONE:
		set_form(GameState.Form.NONE)
		invuln_left = INVULN_TIME
	else:
		die()


func die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	hangry = false
	sprite.modulate = Color.WHITE
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2(0, -300)
	z_index = 50


# --- Forms / power-ups ---

func set_form(new_form: int) -> void:
	form = new_form
	GameState.form = new_form
	var rect: RectangleShape2D = shape.shape
	match form:
		GameState.Form.GIRAFFE:
			rect.size = Vector2(10, 34)
			shape.position = Vector2(0, -17)
			sprite.position = Vector2(0, -20)
		GameState.Form.LIZARD:
			rect.size = Vector2(20, 12)
			shape.position = Vector2(0, -6)
			sprite.position = Vector2(0, -8)
		_:
			rect.size = Vector2(10, 22)
			shape.position = Vector2(0, -11)
			sprite.position = Vector2(0, -12)
	_apply_sprite_frames()


func start_hangry() -> void:
	if GameState.smoke_mode or hangry:
		_begin_hangry()
		return
	_charge_up_cinematic()


func _begin_hangry() -> void:
	hangry = true
	hangry_left = HANGRY_TIME
	_apply_sprite_frames()


## DBZ-style power-up: Linny plants her feet, an aura erupts, the camera
## punches in and rumbles, and "I NEED FOOD!!!!" slams onto the screen.
func _charge_up_cinematic() -> void:
	state = State.CUTSCENE
	cutscene_walk = 0.0
	velocity.x = 0.0
	invuln_left = 2.2

	# rising golden aura
	var aura := CPUParticles2D.new()
	aura.amount = 36
	aura.lifetime = 0.5
	aura.preprocess = 0.2
	aura.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	aura.emission_rect_extents = Vector2(9, 4)
	aura.position = Vector2(0, -10)
	aura.direction = Vector2(0, -1)
	aura.spread = 18.0
	aura.gravity = Vector2.ZERO
	aura.initial_velocity_min = 60.0
	aura.initial_velocity_max = 140.0
	aura.scale_amount_min = 1.0
	aura.scale_amount_max = 2.5
	aura.color = Color("ffcd75")
	add_child(aura)

	# camera punch-in, red strobe on Linny
	var zoom_tw := create_tween()
	zoom_tw.tween_property(cam, "zoom", Vector2(1.5, 1.5), 1.0).set_trans(Tween.TRANS_QUAD)
	var flash_tw := create_tween()
	flash_tw.set_loops(5)
	flash_tw.tween_property(sprite, "modulate", Color(1.0, 0.4, 0.4), 0.11)
	flash_tw.tween_property(sprite, "modulate", Color.WHITE, 0.11)

	# the message slams in
	var layer := CanvasLayer.new()
	layer.layer = 80
	var label := Label.new()
	label.text = "I NEED FOOD!!!!"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_color", Color("b13e53"))
	label.add_theme_color_override("font_outline_color", Color("1a1c2c"))
	label.add_theme_constant_override("outline_size", 10)
	label.pivot_offset = Vector2(320, 200)
	label.scale = Vector2(4.0, 4.0)
	label.modulate.a = 0.0
	layer.add_child(label)
	get_tree().root.add_child(layer)
	var txt_tw := create_tween()
	txt_tw.tween_interval(0.25)
	txt_tw.tween_property(label, "modulate:a", 1.0, 0.05)
	txt_tw.parallel().tween_property(label, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# rumble while she charges
	for i in 14:
		cam.offset = Vector2(randf_range(-3, 3), randf_range(-3, 3))
		await get_tree().create_timer(0.08).timeout
		if not is_inside_tree():
			layer.queue_free()
			return
	cam.offset = Vector2.ZERO
	aura.emitting = false
	get_tree().create_timer(0.6).timeout.connect(aura.queue_free)

	# detonation burst, zoom back out, GO
	var burst := CPUParticles2D.new()
	burst.amount = 26
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.lifetime = 0.4
	burst.position = Vector2(0, -10)
	burst.spread = 180.0
	burst.gravity = Vector2.ZERO
	burst.initial_velocity_min = 120.0
	burst.initial_velocity_max = 220.0
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 3.0
	burst.color = Color("b13e53")
	add_child(burst)
	burst.emitting = true
	get_tree().create_timer(1.0).timeout.connect(burst.queue_free)
	var back_tw := create_tween()
	back_tw.tween_property(cam, "zoom", Vector2.ONE, 0.25)
	var out_tw := create_tween()
	out_tw.tween_property(label, "scale", Vector2(1.5, 1.5), 0.18)
	out_tw.parallel().tween_property(label, "modulate:a", 0.0, 0.18)
	out_tw.tween_callback(layer.queue_free)
	# don't resurrect her if something went wrong mid-cutscene
	if state == State.CUTSCENE:
		_begin_hangry()
		state = State.MOVE


func _hangry_tick(delta: float) -> void:
	hangry_left -= delta
	sprite.modulate = Color(1.0, 0.55 + 0.45 * absf(sin(hangry_left * 12.0)), 0.55)
	cam.position = Vector2(randf_range(-2, 2), -40 + randf_range(-2, 2))
	if level != null:
		level.smash_around(global_position)
	if hangry_left <= 0.0:
		hangry = false
		sprite.modulate = Color.WHITE
		cam.position = Vector2(0, -40)
		invuln_left = 0.5
		_apply_sprite_frames()


func _apply_sprite_frames() -> void:
	if hangry and form == GameState.Form.NONE:
		sprite.sprite_frames = _hangry_frames
	else:
		sprite.sprite_frames = _form_frames[form]
	sprite.play("idle")


# --- Animation ---

func _update_animation() -> void:
	var anim := "idle"
	match state:
		State.MOVE, State.CUTSCENE:
			if _kick_left > 0.0:
				anim = "kick"
			elif _lick_left > 0.0:
				anim = "lick"
			elif not is_on_floor():
				anim = "jump"
			elif absf(velocity.x) > 5.0:
				anim = "run"
		State.CLIMB:
			anim = "climb"
		State.ZIP:
			anim = "lick"
		State.FLAG:
			anim = "slide"
		State.DEAD:
			anim = "hurt"
	if not sprite.sprite_frames.has_animation(anim):
		anim = "idle"
	if sprite.animation != StringName(anim):
		sprite.play(anim)
	elif not sprite.is_playing():
		sprite.play(anim)
