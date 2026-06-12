class_name Pigeon
extends EnemyBase
## Level 3 aerial threat. Perches until Linny passes below, then swoops.

enum PState { PERCH, SWOOP, RETURN }

var pstate: int = PState.PERCH
var _perch_pos := Vector2.ZERO
var _swoop_vel := Vector2.ZERO


func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_pigeon.png", 16, 12, {
		"perch": {"frames": [0], "fps": 4.0, "loop": true},
		"fly": {"frames": [1, 2], "fps": 8.0, "loop": true},
	})
	sprite.play("perch")
	_set_body_size(13, 10)
	uses_gravity = false
	collision_mask = 0
	_perch_pos = global_position


func _behave(delta: float) -> void:
	match pstate:
		PState.PERCH:
			if player != null and player.global_position.y > global_position.y \
					and absf(player.global_position.x - global_position.x) < 70.0 \
					and player.global_position.y - global_position.y < 160.0:
				pstate = PState.SWOOP
				var dx := signf(player.global_position.x - global_position.x)
				_swoop_vel = Vector2((dx if dx != 0.0 else -1.0) * 70.0, 40.0)
				sprite.play("fly")
		PState.SWOOP:
			_swoop_vel.y += 160.0 * delta
			global_position += _swoop_vel * delta
			sprite.flip_h = _swoop_vel.x < 0.0
			if player != null and global_position.y > player.global_position.y + 30.0:
				pstate = PState.RETURN
		PState.RETURN:
			var to_perch := _perch_pos - global_position
			if to_perch.length() < 4.0:
				global_position = _perch_pos
				pstate = PState.PERCH
				sprite.play("perch")
			else:
				global_position += to_perch.normalized() * 90.0 * delta
				sprite.flip_h = to_perch.x < 0.0
