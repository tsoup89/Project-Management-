class_name Pickup
extends CharacterBody2D
## A power-up that rises out of its box. Giraffe and lizard pickups wander
## like mushrooms; the HANGRY drumstick vibrates in place, radiating menace.

const GRAVITY := 800.0

var kind := "giraffe"

var _rising := 0.5
var _dir := 1.0
var _origin_x := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 16
	var sp := Sprite2D.new()
	sp.texture = SpriteLib.tex("res://assets/sprites/pickup_%s.png" % kind)
	add_child(sp)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 12)
	cs.shape = rect
	add_child(cs)
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var acs := CollisionShape2D.new()
	var arect := RectangleShape2D.new()
	arect.size = Vector2(14, 14)
	acs.shape = arect
	area.add_child(acs)
	add_child(area)
	area.body_entered.connect(_on_body)
	_origin_x = global_position.x
	z_index = -1  # behind the box while rising


func _physics_process(delta: float) -> void:
	if _rising > 0.0:
		_rising -= delta
		global_position.y -= 28.0 * delta
		if _rising <= 0.0:
			z_index = 0
		return
	if kind == "hangry":
		global_position.x = _origin_x + (1.0 if randf() > 0.5 else -1.0)
		return
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 320.0)
	velocity.x = _dir * 30.0
	move_and_slide()
	if is_on_wall():
		_dir *= -1.0


func _on_body(body: Node2D) -> void:
	if not body is Player:
		return
	var p := body as Player
	GameState.add_score(100)
	match kind:
		"giraffe":
			p.set_form(GameState.Form.GIRAFFE)
		"lizard":
			p.set_form(GameState.Form.LIZARD)
		"hangry":
			p.start_hangry()
	queue_free()
