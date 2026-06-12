class_name TomFollower
extends Node2D
## Tom. After level 1 he trails faithfully behind Linny by replaying her
## position history. In WAIT mode he stands at a spot (end of level 1,
## the proposal in level 3) until the script tells him otherwise.

enum Mode { FOLLOW, WAIT, KNEEL }

## How many physics frames behind Linny he trails.
const DELAY_FRAMES := 22

var mode: int = Mode.FOLLOW
var target: Player

var sprite: AnimatedSprite2D
var _last_x := 0.0


func _ready() -> void:
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/tom.png", 16, 24, {
		"idle": {"frames": [0], "fps": 4.0, "loop": true},
		"run": {"frames": [1, 2], "fps": 9.0, "loop": true},
		"jump": {"frames": [3], "fps": 4.0, "loop": true},
		"kneel": {"frames": [4], "fps": 4.0, "loop": true},
		"wave": {"frames": [5, 0], "fps": 3.0, "loop": true},
	})
	sprite.position = Vector2(0, -12)
	add_child(sprite)
	z_index = -1  # just behind Linny
	match mode:
		Mode.WAIT:
			sprite.play("wave")
		Mode.KNEEL:
			sprite.play("kneel")
		_:
			sprite.play("idle")
	_last_x = global_position.x


func _physics_process(_delta: float) -> void:
	if mode != Mode.FOLLOW or target == null or not is_instance_valid(target):
		return
	if target.trail.is_empty():
		return
	var idx := maxi(0, target.trail.size() - 1 - DELAY_FRAMES)
	var goal: Vector2 = target.trail[idx]
	global_position = global_position.lerp(goal, 0.35)
	var dx := global_position.x - _last_x
	if absf(dx) > 0.3:
		sprite.flip_h = dx < 0.0
		sprite.play("run")
	else:
		sprite.play("idle")
	_last_x = global_position.x


func kneel() -> void:
	mode = Mode.KNEEL
	sprite.play("kneel")
