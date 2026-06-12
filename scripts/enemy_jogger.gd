class_name Jogger
extends EnemyBase
## Level 3 park enemy. Fast, hops up small ledges, and doubles back
## toward Linny when she tries to sneak past behind him.

var _retarget := 0.0


func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_jogger.png", 16, 24, {
		"run": {"frames": [0, 1], "fps": 9.0, "loop": true},
	})
	sprite.play("run")
	_set_body_size(12, 22)
	speed = 90.0
	turns_at_ledges = true


func _behave(delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0 and player != null:
		_retarget = 1.2
		var dx := player.global_position.x - global_position.x
		if signf(dx) != facing and absf(dx) < 120.0:
			facing = signf(dx)
	if is_on_floor() and is_on_wall():
		velocity.y = -210.0  # hop the ledge instead of turning
		velocity.x = facing * speed
		move_and_slide()
		return
	super(delta)
