class_name Bouncer
extends EnemyBase
## Level 1 heavy. Stands guard; when Linny gets close he crosses his arms,
## then charges. Takes two stomps — the first knocks his sunglasses off.

enum BState { GUARD, TELEGRAPH, CHARGE, COOLDOWN }

var bstate: int = BState.GUARD
var _timer := 0.0
var _charge_dir := -1.0


func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_bouncer.png", 16, 32, {
		"stand": {"frames": [0], "fps": 4.0, "loop": true},
		"charge": {"frames": [1], "fps": 4.0, "loop": true},
		"mad": {"frames": [2], "fps": 4.0, "loop": true},
	})
	sprite.play("stand")
	_set_body_size(14, 30)
	stomps_to_kill = 2
	speed = 0.0


func _behave(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 320.0)
	_timer -= delta
	match bstate:
		BState.GUARD:
			velocity.x = 0.0
			if player != null and absf(player.global_position.x - global_position.x) < 85.0 \
					and absf(player.global_position.y - global_position.y) < 40.0:
				bstate = BState.TELEGRAPH
				_timer = 0.5
				_charge_dir = signf(player.global_position.x - global_position.x)
				if _charge_dir == 0.0:
					_charge_dir = facing
				sprite.play("charge")
		BState.TELEGRAPH:
			velocity.x = 0.0
			if _timer <= 0.0:
				bstate = BState.CHARGE
				_timer = 0.6
		BState.CHARGE:
			velocity.x = _charge_dir * (160.0 if stomps_to_kill < 2 else 125.0)
			if _timer <= 0.0 or is_on_wall():
				bstate = BState.COOLDOWN
				_timer = 0.8
				sprite.play("mad" if stomps_to_kill < 2 else "stand")
		BState.COOLDOWN:
			velocity.x = 0.0
			if _timer <= 0.0:
				bstate = BState.GUARD
	facing = _charge_dir
	sprite.flip_h = facing < 0.0
	move_and_slide()


func _on_stomp_survived() -> void:
	sprite.play("mad")
	bstate = BState.COOLDOWN
	_timer = 1.0
