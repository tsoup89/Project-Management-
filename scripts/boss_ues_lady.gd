class_name UesOldLady
extends EnemyBase
## Level 2 boss: a grumpy Upper East Side old lady who whacks with her
## walker and lobs hand sanitizer. Three stomps to defeat; she speeds up
## with each hit. Stomps only land while she's shuffling — during the
## telegraph and the swing, touching her hurts.

signal defeated

enum BossState { DORMANT, WALK, TELEGRAPH, SWING, THROW, STUNNED, DYING }

const MAX_HP := 3

var bstate: int = BossState.DORMANT
var hp := MAX_HP
var _timer := 0.0
var _throw_cooldown := 0.0
var _hit_cooldown := 0.0


func _setup() -> void:
	sprite.sprite_frames = SpriteLib.make_frames("res://assets/sprites/boss_ues_lady.png", 24, 32, {
		"idle": {"frames": [0], "fps": 4.0, "loop": true},
		"walk": {"frames": [1, 2], "fps": 5.0, "loop": true},
		"telegraph": {"frames": [3], "fps": 4.0, "loop": true},
		"swing": {"frames": [4], "fps": 4.0, "loop": true},
		"stunned": {"frames": [5], "fps": 4.0, "loop": true},
	})
	sprite.play("idle")
	_set_body_size(18, 30)
	stomps_to_kill = MAX_HP


func _phase_mult() -> float:
	return 1.0 + 0.35 * float(MAX_HP - hp)


func _behave(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 320.0)
	_timer -= delta
	_throw_cooldown -= delta
	_hit_cooldown -= delta
	if player == null:
		return
	var dx := player.global_position.x - global_position.x

	match bstate:
		BossState.DORMANT:
			velocity.x = 0.0
			if absf(dx) < 150.0:
				bstate = BossState.WALK
				sprite.play("walk")
		BossState.WALK:
			facing = signf(dx) if dx != 0.0 else facing
			velocity.x = facing * 30.0 * _phase_mult()
			if absf(dx) < 34.0:
				bstate = BossState.TELEGRAPH
				_timer = 0.8 / _phase_mult()
				sprite.play("telegraph")
			elif absf(dx) > 110.0 and _throw_cooldown <= 0.0:
				bstate = BossState.THROW
				_timer = 0.5
				sprite.play("telegraph")
		BossState.TELEGRAPH:
			velocity.x = 0.0
			if _timer <= 0.0:
				bstate = BossState.SWING
				_timer = 0.4
				sprite.play("swing")
		BossState.SWING:
			velocity.x = facing * 20.0
			if _timer <= 0.0:
				bstate = BossState.WALK
				sprite.play("walk")
		BossState.THROW:
			velocity.x = 0.0
			if _timer <= 0.0:
				_throw_bottle()
				_throw_cooldown = 2.5 / _phase_mult()
				bstate = BossState.WALK
				sprite.play("walk")
		BossState.STUNNED:
			velocity.x = 0.0
			if _timer <= 0.0:
				bstate = BossState.WALK
				sprite.play("walk")
		BossState.DYING:
			velocity.x = 0.0

	sprite.flip_h = facing < 0.0
	move_and_slide()


func _throw_bottle() -> void:
	var bottle := SanitizerBottle.new()
	bottle.global_position = global_position + Vector2(facing * 8.0, -24.0)
	var dx := player.global_position.x - global_position.x if player != null else facing * 80.0
	bottle.velocity = Vector2(clampf(dx, -120.0, 120.0), -160.0)
	get_parent().add_child(bottle)


func _resolve_touch(p: Player) -> void:
	if p.state == Player.State.DEAD or p.state == Player.State.FLAG or p.state == Player.State.CUTSCENE:
		return
	if bstate == BossState.DYING:
		return
	if p.hangry:
		# Even HANGRY MODE only staggers the boss — one hit of damage, not a one-shot.
		p.bounce()
		_take_hit(p)
		return
	var stompable := bstate == BossState.WALK or bstate == BossState.DORMANT
	if stompable and p.velocity.y > 10.0 and p.global_position.y < global_position.y - height * 0.5:
		_take_hit(p)
		p.bounce()
	else:
		p.take_damage()


## Kicks and licks stagger her like a stomp — one hit, never a one-shot.
func attacked(_from_pos: Vector2) -> void:
	if bstate == BossState.DYING:
		return
	_take_hit(player)


func _take_hit(_p: Player) -> void:
	if _hit_cooldown > 0.0:
		return
	_hit_cooldown = 0.6
	hp -= 1
	GameState.add_score(500)
	if hp <= 0:
		bstate = BossState.DYING
		sprite.play("stunned")
		_disable_collision()
		dead = true
		defeated.emit()
		var tw := create_tween()
		tw.tween_property(sprite, "rotation_degrees", 90.0, 0.8)
		tw.parallel().tween_property(sprite, "position:y", -4.0, 0.8)
		tw.tween_interval(1.0)
		tw.tween_property(sprite, "modulate:a", 0.0, 0.6)
		tw.tween_callback(queue_free)
	else:
		bstate = BossState.STUNNED
		_timer = 1.6
		sprite.play("stunned")
