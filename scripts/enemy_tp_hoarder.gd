class_name TPHoarder
extends EnemyBase
## Level 2 walker. Sprints a shopping cart stacked with toilet paper.

func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_tp_hoarder.png", 24, 24, {
		"walk": {"frames": [0, 1], "fps": 7.0, "loop": true},
	})
	sprite.play("walk")
	_set_body_size(20, 22)
	speed = 70.0
