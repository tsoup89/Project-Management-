class_name Player
extends CharacterBody2D
## Linny Jenkins. Origin is at her feet. Built entirely in code:
## sprite, collision, and camera are created in _ready().

signal death_finished

enum State { MOVE, CLIMB, FLAG, DEAD, CUTSCENE }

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
		}),
		GameState.Form.LIZARD: SpriteLib.make_frames("res://assets/sprites/linny_lizard.png", 24, 16, {
			"idle": {"frames": [0], "fps": 4.0, "loop": true},
			"run": {"frames": [1, 2], "fps": 9.0, "loop": true},
			"jump": {"frames": [3], "fps": 4.0, "loop": true},
			"climb": {"frames": [4, 5], "fps": 7.0, "loop": true},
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
		State.DEAD:
			_dead_state(delta)
		State.FLAG:
			pass  # position is driven by the level's flag tween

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
	hangry = true
	hangry_left = HANGRY_TIME
	_apply_sprite_frames()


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
			if not is_on_floor():
				anim = "jump"
			elif absf(velocity.x) > 5.0:
				anim = "run"
		State.CLIMB:
			anim = "climb"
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
