class_name Taxi
extends EnemyBase
## Level 3 bridge hazard. Barrels across the road and cannot be killed by
## stomping — landing on the roof just bounces Linny off.

var travel := 0.0


func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/enemy_taxi.png", 32, 16, {
		"drive": {"frames": [0, 1], "fps": 12.0, "loop": true},
	})
	sprite.play("drive")
	_set_body_size(28, 14)
	speed = 160.0
	turns_at_ledges = false


func _behave(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 320.0)
	velocity.x = facing * speed
	move_and_slide()
	sprite.flip_h = facing < 0.0
	travel += speed * delta
	if travel > 800.0 or is_on_wall():
		queue_free()


func _resolve_touch(p: Player) -> void:
	if p.state == Player.State.DEAD or p.state == Player.State.FLAG or p.state == Player.State.CUTSCENE:
		return
	if p.hangry:
		hangry_killed()
		return
	if p.velocity.y > 10.0 and p.global_position.y < global_position.y - height * 0.5:
		p.bounce()  # boing off the roof — the cab drives on
	else:
		p.take_damage()
