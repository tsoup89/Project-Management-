class_name VirusBlob
extends EnemyBase
## Level 2 floater. Hovers in a sine wave and drifts toward Linny.

var _base_y := 0.0
var _t := 0.0


func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_virus.png", 16, 16, {
		"float": {"frames": [0, 1], "fps": 4.0, "loop": true},
	})
	sprite.play("float")
	_set_body_size(13, 13)
	uses_gravity = false
	collision_mask = 0
	_base_y = global_position.y
	_t = randf() * TAU


func _behave(delta: float) -> void:
	_t += delta
	global_position.y = _base_y + sin(_t * 2.2) * 14.0
	if player != null:
		var dx := player.global_position.x - global_position.x
		if absf(dx) < 140.0 and absf(player.global_position.y - global_position.y) < 90.0:
			global_position.x += signf(dx) * 20.0 * delta
			sprite.flip_h = dx < 0.0
