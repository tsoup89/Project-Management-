class_name Rat
extends EnemyBase
## Level 2 pest. Tiny, fast, hard to stomp — easier to jump over.

func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_rat.png", 12, 8, {
		"run": {"frames": [0, 1], "fps": 10.0, "loop": true},
	})
	sprite.play("run")
	_set_body_size(10, 7)
	speed = 100.0
	turns_at_ledges = false
