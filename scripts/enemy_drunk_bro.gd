class_name DrunkBro
extends EnemyBase
## Level 1 basic walker. Staggers around the bar at lurching, random speeds.

var _lurch_timer := 0.0


func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_drunkbro.png", 16, 24, {
		"walk": {"frames": [0, 1], "fps": 5.0, "loop": true},
	})
	sprite.play("walk")
	_set_body_size(12, 22)
	speed = 35.0


func _behave(delta: float) -> void:
	_lurch_timer -= delta
	if _lurch_timer <= 0.0:
		_lurch_timer = randf_range(0.8, 1.8)
		speed = randf_range(15.0, 60.0)
	super(delta)
