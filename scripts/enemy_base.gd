class_name EnemyBase
extends CharacterBody2D
## Base for all stompable enemies. Origin at the feet.
## Subclasses override _setup() (sprite/shape config) and optionally _behave().

const GRAVITY := 800.0

var speed := 40.0
var stomps_to_kill := 1
var uses_gravity := true
var turns_at_ledges := true
var facing := -1.0
var dead := false
## Body height in pixels — used for the stomp check (feet above mid-body).
var height := 24.0

var sprite: AnimatedSprite2D
var shape: CollisionShape2D
var touch: Area2D
var player: Player


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 16
	sprite = AnimatedSprite2D.new()
	add_child(sprite)
	shape = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	add_child(shape)
	touch = Area2D.new()
	touch.collision_layer = 0
	touch.collision_mask = 2
	var ts := CollisionShape2D.new()
	ts.shape = RectangleShape2D.new()
	touch.add_child(ts)
	add_child(touch)
	_setup()
	_fit_touch_area()


## Virtual: load SpriteFrames, set speed/size. Must call _set_body_size().
func _setup() -> void:
	pass


func _set_body_size(w: float, h: float) -> void:
	height = h
	(shape.shape as RectangleShape2D).size = Vector2(w, h)
	shape.position = Vector2(0, -h / 2.0)
	sprite.position = Vector2(0, -h / 2.0)


func _fit_touch_area() -> void:
	var ts: CollisionShape2D = touch.get_child(0)
	var body: RectangleShape2D = shape.shape
	(ts.shape as RectangleShape2D).size = body.size + Vector2(4, 4)
	ts.position = shape.position


func _physics_process(delta: float) -> void:
	if dead:
		return
	if global_position.y > 1200.0:
		queue_free()  # fell into a pit
		return
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
	_behave(delta)
	for body in touch.get_overlapping_bodies():
		if body is Player:
			_resolve_touch(body)
			break


## Default behavior: patrol, turning at walls and ledges.
func _behave(delta: float) -> void:
	if uses_gravity and not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 320.0)
	velocity.x = facing * speed
	move_and_slide()
	if is_on_wall():
		facing *= -1.0
	elif turns_at_ledges and is_on_floor() and not _floor_ahead():
		facing *= -1.0
	sprite.flip_h = facing < 0.0


func _floor_ahead() -> bool:
	var from := global_position + Vector2(facing * 8.0, -2.0)
	var params := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 12), 1 | 16)
	return not get_world_2d().direct_space_state.intersect_ray(params).is_empty()


func _resolve_touch(p: Player) -> void:
	if p.state == Player.State.DEAD or p.state == Player.State.FLAG or p.state == Player.State.CUTSCENE:
		return
	if p.hangry:
		hangry_killed()
		return
	if p.velocity.y > 10.0 and p.global_position.y < global_position.y - height * 0.5:
		stomped(p)
	else:
		p.take_damage()


func stomped(p: Player) -> void:
	stomps_to_kill -= 1
	p.bounce()
	GameState.add_score(100)
	if stomps_to_kill <= 0:
		squish_and_die()
	else:
		_on_stomp_survived()


## Virtual: reaction when stomped but not yet dead (e.g. bouncer loses sunglasses).
func _on_stomp_survived() -> void:
	pass


func squish_and_die() -> void:
	if dead:
		return
	dead = true
	_disable_collision()
	sprite.scale.y = 0.4
	sprite.position.y = -3
	var tw := create_tween()
	tw.tween_interval(0.45)
	tw.tween_callback(queue_free)


## Hit by a form attack (giraffe kick / lizard tongue). Default: launched
## flying. The boss overrides this to take normal boss damage instead.
func attacked(from_pos: Vector2) -> void:
	if dead:
		return
	dead = true
	GameState.add_score(150)
	_disable_collision()
	var dir := signf(global_position.x - from_pos.x)
	if dir == 0.0:
		dir = 1.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "global_position",
			global_position + Vector2(dir * 44.0, -34.0), 0.4)
	tw.tween_property(sprite, "rotation", dir * TAU, 0.4)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(queue_free)


## Instant kill while Linny is in HANGRY MODE: pop, fade, gone.
func hangry_killed() -> void:
	if dead:
		return
	dead = true
	GameState.add_score(200)
	_disable_collision()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2(1.6, 1.6), 0.25)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)


func _disable_collision() -> void:
	collision_layer = 0
	collision_mask = 0
	touch.set_deferred("monitoring", false)
	velocity = Vector2.ZERO
